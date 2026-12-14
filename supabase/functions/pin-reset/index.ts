import { createClient } from '@supabase/supabase-js';
import { hashPin } from '../_shared/pin.ts';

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

  let body: Record<string, unknown>;
  try {
    body = await request.json();
  } catch {
    return jsonResponse(400, { error: 'Invalid request.' });
  }

  const email = typeof body.email === 'string' ? body.email.trim().toLowerCase() : '';
  const code = typeof body.code === 'string' ? body.code : '';
  const pin = typeof body.pin === 'string' ? body.pin : '';
  if (
    !/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(email) ||
    !/^\d{6}$/.test(code) ||
    !/^\d{4}$/.test(pin)
  ) {
    return jsonResponse(400, { error: 'Enter a valid email, 6-digit code, and 4-digit PIN.' });
  }

  const supabaseUrl = Deno.env.get('SUPABASE_URL');
  const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
  const publishableKey = Deno.env.get('SUPABASE_ANON_KEY');
  if (!supabaseUrl || !serviceRoleKey || !publishableKey) {
    return jsonResponse(500, { error: 'PIN reset is unavailable.' });
  }

  const publicClient = createClient(supabaseUrl, publishableKey, {
    auth: { autoRefreshToken: false, persistSession: false },
  });
  const { data: verified, error: verifyError } = await publicClient.auth.verifyOtp({
    email,
    token: code,
    type: 'email',
  });
  const user = verified.user;
  if (
    verifyError ||
    !user ||
    user.email?.trim().toLowerCase() !== email ||
    !user.email_confirmed_at
  ) {
    return jsonResponse(401, { error: 'The verification code is invalid or expired.' });
  }

  const admin = createClient(supabaseUrl, serviceRoleKey, {
    auth: { autoRefreshToken: false, persistSession: false },
  });
  const { data: profile, error: profileError } = await admin
    .from('users')
    .select('user_id')
    .eq('user_id', user.id)
    .maybeSingle();
  if (profileError) {
    console.error('PIN reset profile lookup failed:', profileError.code);
    return jsonResponse(500, { error: 'PIN reset is unavailable.' });
  }
  if (!profile) {
    return jsonResponse(404, { error: 'No matching account was found.' });
  }

  const { data: updatedProfile, error: updateError } = await admin
    .from('users')
    .update({ pin: await hashPin(pin) })
    .eq('user_id', user.id)
    .select('user_id')
    .maybeSingle();
  if (updateError || !updatedProfile) {
    console.error('PIN reset update failed:', updateError?.code ?? 'profile_not_updated');
    return jsonResponse(500, { error: 'PIN reset is unavailable.' });
  }

  return jsonResponse(200, { ok: true });
});
