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

  const authorization = request.headers.get('Authorization') ?? '';
  const token = authorization.replace(/^Bearer\s+/i, '');
  if (!token || token === authorization) return jsonResponse(401, { error: 'Sign in is required.' });

  const supabaseUrl = Deno.env.get('SUPABASE_URL');
  const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
  if (!supabaseUrl || !serviceRoleKey) {
    return jsonResponse(500, { error: 'Account setup is unavailable.' });
  }

  let body: Record<string, unknown>;
  try {
    body = await request.json();
  } catch {
    return jsonResponse(400, { error: 'Invalid request.' });
  }

  const phone = typeof body.phone === 'string'
    ? `+${body.phone.trim().replace(/\D/g, '')}`.replace(/^\+\+/, '+')
    : '';
  const pin = typeof body.pin === 'string' ? body.pin : '';

  if (!/^\+\d{10,15}$/.test(phone)) {
    return jsonResponse(400, { error: 'Use an international phone number.' });
  }
  if (!/^\d{4}$/.test(pin)) return jsonResponse(400, { error: 'Choose a 4-digit PIN.' });

  const admin = createClient(supabaseUrl, serviceRoleKey, {
    auth: { autoRefreshToken: false, persistSession: false },
  });

  const { data: userData, error: userError } = await admin.auth.getUser(token);
  const user = userData.user;
  if (userError || !user) {
    return jsonResponse(401, { error: 'Sign in is required.' });
  }

  // 1. Update the Auth user with the phone number.
  // If the phone number is already tied to another auth user, this will fail with a 422.
  const { error: phoneUpdateError } = await admin.auth.admin.updateUserById(user.id, {
    phone,
    phone_confirm: true,
  });

  if (phoneUpdateError) {
    console.error('Could not confirm Google setup phone:', phoneUpdateError.code);
    if (phoneUpdateError.status === 422) {
      return jsonResponse(409, { error: 'This phone number is already registered. Use another number or sign in.' });
    }
    return jsonResponse(500, { error: 'Could not save your account. Please try again.' });
  }

  const metadata = user.user_metadata ?? {};
  const name = String(metadata.full_name ?? metadata.name ?? '').trim() || 'Marketplace user';
  const pinHash = await hashPin(pin);

  // 2. Upsert the public profile.
  // We rely on the unique index on the 'phone' column in 'public.users' to catch duplicates.
  const { error: profileError } = await admin
    .from('users')
    .upsert(
      { user_id: user.id, phone, name, pin: pinHash },
      { onConflict: 'user_id' },
    );

  if (profileError?.code === '23505') {
    // This happens if another user already has this phone number in public.users
    return jsonResponse(409, { error: 'This phone number is already registered. Use another number or sign in.' });
  }
  if (profileError) {
    console.error('Unable to save Google profile:', profileError.code);
    return jsonResponse(500, { error: 'Could not save your account. Please try again.' });
  }

  return jsonResponse(200, { ok: true });
});