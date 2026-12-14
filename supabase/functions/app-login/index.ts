import { createClient } from '@supabase/supabase-js';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};
const encoder = new TextEncoder();
const base64Pattern = /^(?:[A-Za-z0-9+/]{4})*(?:[A-Za-z0-9+/]{2}==|[A-Za-z0-9+/]{3}=)?$/;

function jsonResponse(status: number, body: Record<string, unknown>): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, 'Content-Type': 'application/json' },
  });
}

function decodeBase64(value: string): Uint8Array<ArrayBuffer> {
  const decoded = Uint8Array.from(atob(value), (character) => character.charCodeAt(0));
  return decoded.slice();
}

async function verifyPin(pin: string, stored: string): Promise<boolean> {
  const [scheme, iterationText, saltText, hashText] = stored.split('$');
  if (
    scheme !== 'pbkdf2' ||
    !/^\d+$/.test(iterationText ?? '') ||
    !saltText ||
    !hashText ||
    !base64Pattern.test(saltText) ||
    !base64Pattern.test(hashText)
  ) {
    return false;
  }
  const storedIterations = Number(iterationText);
  if (storedIterations < 100_000 || storedIterations > 1_000_000) return false;
  const salt = decodeBase64(saltText);
  const expected = decodeBase64(hashText);
  if (salt.length !== 16 || expected.length !== 32) return false;
  const key = await crypto.subtle.importKey('raw', encoder.encode(pin), 'PBKDF2', false, ['deriveBits']);
  const derived = new Uint8Array(await crypto.subtle.deriveBits(
    { name: 'PBKDF2', salt, iterations: storedIterations, hash: 'SHA-256' },
    key,
    256,
  ));
  if (derived.length !== expected.length) return false;
  let difference = 0;
  for (let index = 0; index < derived.length; index += 1) {
    difference |= derived[index] ^ expected[index];
  }
  return difference === 0;
}

function normalizePhone(value: string): string {
  const trimmed = value.trim();
  const digits = trimmed.replace(/\D/g, '');
  return trimmed.startsWith('+') ? `+${digits}` : `+${digits}`;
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
  const rawPhone = typeof body.phone === 'string' ? body.phone : '';
  const phone = normalizePhone(rawPhone);
  const pin = typeof body.pin === 'string' ? body.pin : '';
  if (!/^\+\d{10,15}$/.test(phone) || !/^\d{4}$/.test(pin)) {
    return jsonResponse(400, { error: 'Enter a valid phone number and 4-digit PIN.' });
  }

  const supabaseUrl = Deno.env.get('SUPABASE_URL');
  const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY');
  const publishableKey = Deno.env.get('SUPABASE_ANON_KEY');
  if (!supabaseUrl || !serviceRoleKey || !publishableKey) {
    return jsonResponse(500, { error: 'Login is unavailable.' });
  }

  const admin = createClient(supabaseUrl, serviceRoleKey, {
    auth: { autoRefreshToken: false, persistSession: false },
  });
  const { data: allowed, error: rateError } = await admin.rpc('consume_pin_login_attempt', {
    p_phone: phone,
  });
  if (rateError) {
    console.error('PIN login rate limit unavailable:', rateError.code);
    return jsonResponse(500, { error: 'Login is unavailable.' });
  }
  if (!allowed) return jsonResponse(429, { error: 'Too many attempts. Try again in 15 minutes.' });

  const { data: profiles, error: profileError } = await admin
    .from('users')
    .select('user_id, phone, pin')
    .not('phone', 'is', null);
  if (profileError) {
    console.error('PIN login profile lookup failed:', profileError.code);
    return jsonResponse(500, { error: 'Login is unavailable.' });
  }
  const profile = (profiles ?? []).find((candidate) =>
    normalizePhone(String(candidate.phone ?? '').trim()) === phone
  );
  if (!profile || typeof profile.pin !== 'string' || !profile.user_id) {
    return jsonResponse(404, { error: 'No account found. Please register first.' });
  }

  const storedPin = profile.pin;
  if (!await verifyPin(pin, storedPin)) {
    return jsonResponse(401, { error: 'Invalid phone number or PIN.' });
  }

  const { data: generated, error: generateError } = await admin.auth.admin.generateLink({
    type: 'sms',
    phone,
  } as unknown as Parameters<typeof admin.auth.admin.generateLink>[0]);
  const tokenHash = generated?.properties?.hashed_token;
  if (generateError || !tokenHash) {
    console.error('Could not generate PIN login session:', generateError?.message);
    return jsonResponse(500, { error: 'Could not start a secure session.' });
  }

  const publicClient = createClient(supabaseUrl, publishableKey, {
    auth: { autoRefreshToken: false, persistSession: false },
  });
  const { data: verified, error: verifyError } = await publicClient.auth.verifyOtp({
    token_hash: tokenHash,
    type: 'sms',
  } as Parameters<typeof publicClient.auth.verifyOtp>[0]);
  if (verifyError || !verified.session) {
    console.error('Could not exchange PIN login session:', verifyError?.message);
    return jsonResponse(500, { error: 'Could not start a secure session.' });
  }

  await admin.rpc('reset_pin_login_attempt', { p_phone: phone });

  return jsonResponse(200, {
    access_token: verified.session.access_token,
    refresh_token: verified.session.refresh_token,
  });
});
