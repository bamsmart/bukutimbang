// Supabase Edge Function: hapus-akun (UC-03-T2)
//
// Rules:
// 1. Only the authenticated account owner (verified from JWT) may call this.
// 2. Clears personal data in `akun` (`nama`, `nomor_wa`, `kontak_pemulihan`)
//    and marks `dihapus_pada`.
// 3. Clears `nomor_wa` and `akun_id` on `anggota` linked to this user so
//    collectors' receipts (`nota`, `timbangan`, `buku_kas`) remain intact
//    without exposing the deleted user's phone number (K2).
// 4. Revokes all devices in `perangkat` and closes the Supabase Auth user.

import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

Deno.serve(async (req: Request) => {
  if (req.method !== "POST") {
    return new Response(JSON.stringify({ error: "Method not allowed" }), {
      status: 405,
      headers: { "Content-Type": "application/json" },
    });
  }

  const authHeader = req.headers.get("Authorization");
  if (!authHeader || !authHeader.startsWith("Bearer ")) {
    return new Response(JSON.stringify({ error: "Unauthorized" }), {
      status: 401,
      headers: { "Content-Type": "application/json" },
    });
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
  const supabaseAnonKey = Deno.env.get("SUPABASE_ANON_KEY") ?? "";
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";

  // Verify caller identity using the caller's JWT (never trust body accountId).
  const userClient = createClient(supabaseUrl, supabaseAnonKey, {
    global: { headers: { Authorization: authHeader } },
  });
  const {
    data: { user },
    error: authError,
  } = await userClient.auth.getUser();

  if (authError || !user) {
    return new Response(JSON.stringify({ error: "Invalid token" }), {
      status: 401,
      headers: { "Content-Type": "application/json" },
    });
  }

  const adminClient = createClient(supabaseUrl, serviceRoleKey);
  const nowIso = new Date().toISOString();

  // 1. Anonymize `akun` without deleting the row (preserves FK/audit integrity).
  const { error: akunError } = await adminClient
    .from("akun")
    .update({
      nama: "Akun dihapus",
      nomor_wa: null,
      kontak_pemulihan: null,
      dihapus_pada: nowIso,
    })
    .eq("id", user.id);

  if (akunError) {
    return new Response(JSON.stringify({ error: akunError.message }), {
      status: 500,
      headers: { "Content-Type": "application/json" },
    });
  }

  // 2. Remove phone number and account link from `anggota`; `nota` stays intact.
  const { error: anggotaError } = await adminClient
    .from("anggota")
    .update({
      nomor_wa: null,
      akun_id: null,
    })
    .eq("akun_id", user.id);

  if (anggotaError) {
    return new Response(JSON.stringify({ error: anggotaError.message }), {
      status: 500,
      headers: { "Content-Type": "application/json" },
    });
  }

  // 3. Revoke all devices owned by this account.
  await adminClient
    .from("perangkat")
    .update({ dikeluarkan_pada: nowIso })
    .eq("akun_id", user.id)
    .is("dikeluarkan_pada", null);

  // 4. Close Supabase Auth access for this user.
  const { error: deleteAuthError } = await adminClient.auth.admin.deleteUser(
    user.id,
  );
  if (deleteAuthError) {
    return new Response(JSON.stringify({ error: deleteAuthError.message }), {
      status: 500,
      headers: { "Content-Type": "application/json" },
    });
  }

  return new Response(JSON.stringify({ status: "deleted", deleted_at: nowIso }), {
    status: 200,
    headers: { "Content-Type": "application/json" },
  });
});
