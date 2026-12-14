import { createClient } from '@supabase/supabase-js';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

function jsonResponse(status: number, body: Record<string, unknown>): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, 'Content-Type': 'application/json' },
  });
}

Deno.serve(async (request: Request) => {
  if (request.method === 'OPTIONS') return new Response('ok', { headers: corsHeaders });
  if (request.method !== 'POST') return jsonResponse(405, { error: 'Method not allowed.' });

  const authorization = request.headers.get('Authorization') ?? '';
  const token = authorization.replace(/^Bearer\s+/i, '');
  if (!token || token === authorization) return jsonResponse(401, { error: 'Sign in is required.' });

  const supabaseUrl = Deno.env.get('SUPABASE_URL');
  const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
  if (!supabaseUrl || !serviceRoleKey) {
    return jsonResponse(500, { error: 'Account management is unavailable.' });
  }

  let body: Record<string, unknown>;
  try {
    body = await request.json();
  } catch {
    return jsonResponse(400, { error: 'Invalid request.' });
  }

  const action = body.action;
  if (action !== 'disable' && action !== 'delete') {
    return jsonResponse(400, { error: 'Choose disable or delete.' });
  }

  const admin = createClient(supabaseUrl, serviceRoleKey, {
    auth: { autoRefreshToken: false, persistSession: false },
  });
  const { data: userData, error: userError } = await admin.auth.getUser(token);
  const user = userData.user;
  if (userError || !user) return jsonResponse(401, { error: 'Sign in is required.' });

  if (action === 'disable') {
    const { error: disableProfileError } = await admin
      .from('users')
      .update({ account_status: 'disabled' })
      .eq('user_id', user.id);
    if (disableProfileError) {
      return jsonResponse(500, { error: 'The account could not be disabled.' });
    }

    const { error: banError } = await admin.auth.admin.updateUserById(user.id, {
      ban_duration: '876000h',
    });
    if (banError) {
      return jsonResponse(500, { error: 'The account could not be disabled.' });
    }
    return jsonResponse(200, { ok: true });
  }

  const { error: profileError } = await admin
    .from('users')
    .update({ account_status: 'deleted' })
    .eq('user_id', user.id);
  if (profileError) {
    return jsonResponse(500, { error: 'The account could not be deleted.' });
  }

  const { error: deleteError } = await admin.auth.admin.deleteUser(user.id);
  if (deleteError) {
    return jsonResponse(500, { error: 'The account could not be deleted.' });
  }

  return jsonResponse(200, { ok: true });
});
