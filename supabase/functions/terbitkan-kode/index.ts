// UC-16-T1: Edge Function `terbitkan-kode`
// Issues an Ed25519-signed plot QR payload for an active `kode_lahan`.
// The private signing key (`QR_SIGNING_PRIVATE_KEY_HEX`, 32-byte Ed25519 seed)
// lives ONLY in Supabase Edge Function secrets — never in the Flutter app.

import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

const QR_PREFIX = 'BTQR1';

function hexToBytes(hex: string): Uint8Array {
  const clean = hex.trim();
  if (clean.length === 0 || clean.length % 2 !== 0) {
    throw new Error('Invalid hex key length');
  }
  const bytes = new Uint8Array(clean.length / 2);
  for (let i = 0; i < bytes.length; i++) {
    bytes[i] = parseInt(clean.slice(i * 2, i * 2 + 2), 16);
  }
  return bytes;
}

function toBase64Url(bytes: Uint8Array): string {
  let binary = '';
  for (let i = 0; i < bytes.length; i++) {
    binary += String.fromCharCode(bytes[i]);
  }
  return btoa(binary).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

// Wraps a raw 32-byte Ed25519 seed in RFC 8410 PKCS#8 DER for WebCrypto importKey.
function wrapEd25519Pkcs8(seed32: Uint8Array): Uint8Array {
  if (seed32.length !== 32) {
    throw new Error('Ed25519 seed must be 32 bytes');
  }
  const pkcs8Header = new Uint8Array([
    0x30, 0x2e, 0x02, 0x01, 0x00, 0x30, 0x05, 0x06,
    0x03, 0x2b, 0x65, 0x70, 0x04, 0x22, 0x04, 0x20,
  ]);
  const der = new Uint8Array(pkcs8Header.length + 32);
  der.set(pkcs8Header, 0);
  der.set(seed32, pkcs8Header.length);
  return der;
}

async function signPayload(
  canonicalPayload: Record<string, unknown>,
  privateSeedHex: string,
): Promise<string> {
  const payloadJson = JSON.stringify(canonicalPayload);
  const payloadB64 = toBase64Url(new TextEncoder().encode(payloadJson));
  const signingInput = new TextEncoder().encode(`${QR_PREFIX}.${payloadB64}`);

  const seed = hexToBytes(privateSeedHex);
  const key = await crypto.subtle.importKey(
    'pkcs8',
    wrapEd25519Pkcs8(seed),
    { name: 'Ed25519' },
    false,
    ['sign'],
  );

  const signature = new Uint8Array(
    await crypto.subtle.sign('Ed25519', key, signingInput),
  );
  const sigB64 = toBase64Url(signature);
  return `${QR_PREFIX}.${payloadB64}.${sigB64}`;
}

Deno.serve(async (req: Request) => {
  if (req.method !== 'POST') {
    return new Response(JSON.stringify({ error: 'method_not_allowed' }), {
      status: 405,
      headers: { 'Content-Type': 'application/json' },
    });
  }

  const supabaseUrl = Deno.env.get('SUPABASE_URL') ?? '';
  const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '';
  const privateSeedHex = Deno.env.get('QR_SIGNING_PRIVATE_KEY_HEX') ?? '';
  if (!supabaseUrl || !serviceRoleKey || !privateSeedHex) {
    return new Response(JSON.stringify({ error: 'server_not_configured' }), {
      status: 500,
      headers: { 'Content-Type': 'application/json' },
    });
  }

  const authHeader = req.headers.get('Authorization') ?? '';
  const jwt = authHeader.replace(/^Bearer\s+/i, '').trim();
  if (!jwt) {
    return new Response(JSON.stringify({ error: 'unauthorized' }), {
      status: 401,
      headers: { 'Content-Type': 'application/json' },
    });
  }

  const admin = createClient(supabaseUrl, serviceRoleKey);
  const { data: userData, error: authErr } = await admin.auth.getUser(jwt);
  if (authErr || !userData?.user) {
    return new Response(JSON.stringify({ error: 'unauthorized' }), {
      status: 401,
      headers: { 'Content-Type': 'application/json' },
    });
  }
  const callerId = userData.user.id;

  let body: { garapan_id?: string };
  try {
    body = await req.json();
  } catch {
    return new Response(JSON.stringify({ error: 'invalid_json' }), {
      status: 400,
      headers: { 'Content-Type': 'application/json' },
    });
  }

  const garapanId = body.garapan_id?.trim();
  if (!garapanId) {
    return new Response(JSON.stringify({ error: 'garapan_id_required' }), {
      status: 400,
      headers: { 'Content-Type': 'application/json' },
    });
  }

  const { data: garapan, error: gErr } = await admin
    .from('garapan')
    .select('id, lahan_id, penggarap_akun_id, status')
    .eq('id', garapanId)
    .maybeSingle();

  if (gErr || !garapan || garapan.status !== 'aktif') {
    return new Response(JSON.stringify({ error: 'garapan_inactive' }), {
      status: 404,
      headers: { 'Content-Type': 'application/json' },
    });
  }

  const { data: lahan, error: lErr } = await admin
    .from('lahan')
    .select('id, pemilik_akun_id, nama, komoditas, status')
    .eq('id', garapan.lahan_id)
    .maybeSingle();

  if (lErr || !lahan || lahan.status !== 'aktif') {
    return new Response(JSON.stringify({ error: 'lahan_inactive' }), {
      status: 404,
      headers: { 'Content-Type': 'application/json' },
    });
  }

  // Only the plot owner or active worker can request the signed QR for this tenancy.
  if (
    callerId !== lahan.pemilik_akun_id &&
    callerId !== garapan.penggarap_akun_id
  ) {
    return new Response(JSON.stringify({ error: 'forbidden' }), {
      status: 403,
      headers: { 'Content-Type': 'application/json' },
    });
  }

  const { data: kodeRow } = await admin
    .from('kode_lahan')
    .select('id, kode')
    .eq('garapan_id', garapanId)
    .eq('aktif', 1)
    .is('dimatikan_pada', null)
    .order('dibuat_pada', { ascending: false })
    .limit(1)
    .maybeSingle();

  if (!kodeRow) {
    return new Response(JSON.stringify({ error: 'kode_not_found' }), {
      status: 404,
      headers: { 'Content-Type': 'application/json' },
    });
  }

  const today = new Date().toISOString().slice(0, 10);
  const { data: ruleRow } = await admin
    .from('aturan_bagi')
    .select('bagian_pemilik_bp')
    .eq('garapan_id', garapanId)
    .not('disetujui_pemilik_pada', 'is', null)
    .not('disetujui_penggarap_pada', 'is', null)
    .lte('berlaku_dari', today)
    .order('berlaku_dari', { ascending: false })
    .order('dibuat_pada', { ascending: false })
    .limit(1)
    .maybeSingle();

  if (!ruleRow) {
    return new Response(JSON.stringify({ error: 'share_rule_not_approved' }), {
      status: 409,
      headers: { 'Content-Type': 'application/json' },
    });
  }

  const issuedAt = new Date().toISOString();
  const payload: Record<string, unknown> = {
    v: 1,
    kode: kodeRow.kode,
    lahan_id: lahan.id,
    garapan_id: garapan.id,
    nama_lahan: lahan.nama,
    komoditas: lahan.komoditas,
    bagian_pemilik_bp: ruleRow.bagian_pemilik_bp,
    pemilik_akun_id: lahan.pemilik_akun_id,
    ...(garapan.penggarap_akun_id
      ? { penggarap_akun_id: garapan.penggarap_akun_id }
      : {}),
    diterbitkan_pada: issuedAt,
  };

  const qrString = await signPayload(payload, privateSeedHex);

  return new Response(
    JSON.stringify({
      qr: qrString,
      kode: kodeRow.kode,
      diterbitkan_pada: issuedAt,
    }),
    {
      status: 200,
      headers: { 'Content-Type': 'application/json' },
    },
  );
});
