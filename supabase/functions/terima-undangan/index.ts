// Supabase Edge Function: terima-undangan (UC-05-T4, UC-15-T4, UC-15-T7)
//
// Handles single-use, 7-day member (`anggota`) and worker (`penggarap`)
// invitation preview (GET) and confirmation (POST). Never stores or queries
// raw tokens — always hashes the presented token with SHA-256 and matches
// `undangan.token_hash`.
//
// Status responses:
// - 200 { status: "valid" | "accepted", ... }
// - 400 { status: "invalid", error: ... }
// - 401 { status: "unauthorized", error: ... }
// - 403 { status: "wrong_recipient", error: ... } (UC-15-T4: invite for another user)
// - 404 { status: "not_found", error: ... }
// - 409 { status: "used", error: ... }            (K3: cannot be reused)
// - 410 { status: "expired", error: ... }         (past 7-day expiry)

import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const CORS_HEADERS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, content-type",
  "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
  "Content-Type": "application/json",
};

const PLOT_CODE_ALPHABET = "23456789ABCDEFGHJKLMNPQRSTUVWXYZ";

function jsonResponse(body: Record<string, unknown>, status: number): Response {
  return new Response(JSON.stringify(body), { status, headers: CORS_HEADERS });
}

async function sha256Hex(input: string): Promise<string> {
  const bytes = new TextEncoder().encode(input);
  const digest = await crypto.subtle.digest("SHA-256", bytes);
  return Array.from(new Uint8Array(digest))
    .map((b) => b.toString(16).padStart(2, "0"))
    .join("");
}

function generateRandomPlotCode(length = 8): string {
  const bytes = new Uint8Array(length);
  crypto.getRandomValues(bytes);
  let out = "";
  for (let i = 0; i < length; i++) {
    out += PLOT_CODE_ALPHABET[bytes[i] % PLOT_CODE_ALPHABET.length];
  }
  return out;
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response(null, { status: 204, headers: CORS_HEADERS });
  }

  if (req.method !== "GET" && req.method !== "POST") {
    return jsonResponse({ status: "invalid", error: "Method not allowed" }, 405);
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL") ?? "";
  const supabaseAnonKey = Deno.env.get("SUPABASE_ANON_KEY") ?? "";
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
  const adminClient = createClient(supabaseUrl, serviceRoleKey);

  // Extract raw token from query (GET) or JSON body (POST).
  let rawToken = "";
  if (req.method === "GET") {
    rawToken = new URL(req.url).searchParams.get("token")?.trim() ?? "";
  } else {
    try {
      const payload = (await req.json()) as { token?: string };
      rawToken = payload.token?.trim() ?? "";
    } catch {
      return jsonResponse({ status: "invalid", error: "Body JSON tidak valid" }, 400);
    }
  }

  if (!rawToken) {
    return jsonResponse({ status: "invalid", error: "Token undangan wajib diisi" }, 400);
  }

  const tokenHash = await sha256Hex(rawToken);
  const now = new Date();
  const nowIso = now.toISOString();

  const { data: invite, error: lookupError } = await adminClient
    .from("undangan")
    .select("id, jenis, target_id, kedaluwarsa_pada, diterima_pada")
    .eq("token_hash", tokenHash)
    .maybeSingle();

  if (lookupError) {
    return jsonResponse({ status: "error", error: lookupError.message }, 500);
  }

  if (!invite) {
    return jsonResponse(
      { status: "not_found", error: "Undangan tidak ditemukan." },
      404,
    );
  }

  // K3: Single-use enforcement — already accepted invitations cannot be reused.
  if (invite.diterima_pada !== null) {
    return jsonResponse(
      {
        status: "used",
        error: "Undangan ini sudah dipakai. Minta pengirim mengirim ulang.",
      },
      409,
    );
  }

  // 7-day expiry enforcement.
  if (new Date(invite.kedaluwarsa_pada) <= now) {
    return jsonResponse(
      {
        status: "expired",
        error: "Undangan sudah kedaluwarsa. Minta pengirim mengirim ulang.",
      },
      410,
    );
  }

  // GET: return invitation preview without modifying state.
  if (req.method === "GET") {
    let targetName = "";
    let businessName = "";
    let plotPreview: Record<string, unknown> | null = null;

    if (invite.jenis === "anggota") {
      const { data: member } = await adminClient
        .from("anggota")
        .select("nama, bisnis_id")
        .eq("id", invite.target_id)
        .maybeSingle();
      if (member) {
        targetName = member.nama ?? "";
        const { data: biz } = await adminClient
          .from("bisnis")
          .select("nama")
          .eq("id", member.bisnis_id)
          .maybeSingle();
        businessName = biz?.nama ?? "";
      }
    } else if (invite.jenis === "penggarap") {
      const { data: tenancy } = await adminClient
        .from("garapan")
        .select("id, lahan_id, nama_penggarap, cara_upah, cara_bayar")
        .eq("id", invite.target_id)
        .maybeSingle();
      if (tenancy) {
        targetName = tenancy.nama_penggarap ?? "";
        const { data: plot } = await adminClient
          .from("lahan")
          .select("nama, komoditas, luas_m2, batas_hari_kosong, batas_hari_setor")
          .eq("id", tenancy.lahan_id)
          .maybeSingle();
        const { data: shareRule } = await adminClient
          .from("aturan_bagi")
          .select("bagian_pemilik_bp, berlaku_dari")
          .eq("garapan_id", tenancy.id)
          .order("dibuat_pada", { ascending: false })
          .limit(1)
          .maybeSingle();

        businessName = plot?.nama ?? "";
        plotPreview = {
          lahan_id: tenancy.lahan_id,
          garapan_id: tenancy.id,
          nama_lahan: plot?.nama ?? "",
          komoditas: plot?.komoditas ?? "",
          luas_m2: plot?.luas_m2 ?? 0,
          batas_hari_kosong: plot?.batas_hari_kosong ?? 14,
          batas_hari_setor: plot?.batas_hari_setor ?? 3,
          cara_upah: tenancy.cara_upah,
          cara_bayar: tenancy.cara_bayar,
          bagian_pemilik_bp: shareRule?.bagian_pemilik_bp ?? null,
        };
      }
    } else if (invite.jenis === "petugas") {
      const { data: biz } = await adminClient
        .from("bisnis")
        .select("nama")
        .eq("id", invite.target_id)
        .maybeSingle();
      businessName = biz?.nama ?? "";
      targetName = "Petugas timbang";
    }

    return jsonResponse(
      {
        status: "valid",
        jenis: invite.jenis,
        target_name: targetName,
        business_name: businessName,
        kedaluwarsa_pada: invite.kedaluwarsa_pada,
        ...(plotPreview ? { penggarap: plotPreview } : {}),
      },
      200,
    );
  }

  // POST: authenticate the confirming user via JWT.
  const authHeader = req.headers.get("Authorization");
  if (!authHeader || !authHeader.startsWith("Bearer ")) {
    return jsonResponse(
      { status: "unauthorized", error: "Silakan masuk terlebih dahulu." },
      401,
    );
  }

  const userClient = createClient(supabaseUrl, supabaseAnonKey, {
    global: { headers: { Authorization: authHeader } },
  });
  const {
    data: { user },
    error: authError,
  } = await userClient.auth.getUser();

  if (authError || !user) {
    return jsonResponse(
      { status: "unauthorized", error: "Sesi masuk tidak valid." },
      401,
    );
  }

  // UC-15-T4: Before claiming the invitation, reject if the target is already
  // bound to a DIFFERENT account (invitation meant for someone else).
  if (invite.jenis === "anggota") {
    const { data: member } = await adminClient
      .from("anggota")
      .select("akun_id")
      .eq("id", invite.target_id)
      .maybeSingle();
    if (member?.akun_id && member.akun_id !== user.id) {
      return jsonResponse(
        {
          status: "wrong_recipient",
          error: "Undangan ini sudah terhubung dengan akun lain.",
        },
        403,
      );
    }
  } else if (invite.jenis === "penggarap") {
    const { data: tenancy } = await adminClient
      .from("garapan")
      .select("id, lahan_id, penggarap_akun_id, status")
      .eq("id", invite.target_id)
      .maybeSingle();
    if (!tenancy || !["menunggu", "aktif"].includes(tenancy.status)) {
      return jsonResponse(
        { status: "not_found", error: "Garapan tidak ditemukan." },
        404,
      );
    }
    if (tenancy.penggarap_akun_id && tenancy.penggarap_akun_id !== user.id) {
      return jsonResponse(
        {
          status: "wrong_recipient",
          error:
            "Undangan ini ditujukan untuk penggarap lain. Minta pemilik melepaskan akun terlebih dahulu.",
        },
        403,
      );
    }
  }

  // Atomic conditional update: only succeed if `diterima_pada IS NULL` so
  // concurrent acceptance attempts cannot both succeed (K3).
  const { data: claimedRows, error: claimError } = await adminClient
    .from("undangan")
    .update({ diterima_pada: nowIso })
    .eq("id", invite.id)
    .is("diterima_pada", null)
    .gt("kedaluwarsa_pada", nowIso)
    .select("id");

  if (claimError) {
    return jsonResponse({ status: "error", error: claimError.message }, 500);
  }

  if (!claimedRows || claimedRows.length === 0) {
    return jsonResponse(
      {
        status: "used",
        error: "Undangan sudah dipakai atau kedaluwarsa.",
      },
      409,
    );
  }

  let issuedPlotCode: string | null = null;

  if (invite.jenis === "anggota") {
    const { error: memberError } = await adminClient
      .from("anggota")
      .update({
        akun_id: user.id,
        status_undangan: "aktif",
      })
      .eq("id", invite.target_id);

    if (memberError) {
      return jsonResponse({ status: "error", error: memberError.message }, 500);
    }
  } else if (invite.jenis === "penggarap") {
    // UC-15-T4 & K5: Link ONLY this specific `garapan` row (`eq("id", target_id)`)
    // so any other active `garapan` belonging to this worker stays untouched.
    const { data: updatedTenancy, error: tenancyError } = await adminClient
      .from("garapan")
      .update({
        penggarap_akun_id: user.id,
        status: "aktif",
      })
      .eq("id", invite.target_id)
      // Undangan lama tidak boleh menghidupkan garapan yang sudah berhenti.
      .in("status", ["menunggu", "aktif"])
      .select("id, lahan_id")
      .maybeSingle();

    if (tenancyError || !updatedTenancy) {
      return jsonResponse(
        { status: "error", error: tenancyError?.message ?? "Gagal mengaktifkan garapan" },
        500,
      );
    }

    // Stamp worker agreement on pending `aturan_bagi` for this tenancy.
    await adminClient
      .from("aturan_bagi")
      .update({
        disetujui_penggarap_pada: nowIso,
        cara_setuju_penggarap: "aplikasi",
      })
      .eq("garapan_id", updatedTenancy.id)
      .is("disetujui_penggarap_pada", null);

    // Issue random `kode_lahan` if none is active yet (`UC-15-T5`, K2).
    const { data: existingCode } = await adminClient
      .from("kode_lahan")
      .select("kode")
      .eq("garapan_id", updatedTenancy.id)
      .eq("aktif", 1)
      .maybeSingle();

    if (existingCode?.kode) {
      issuedPlotCode = existingCode.kode;
    } else {
      const codeValue = generateRandomPlotCode(8);
      const { error: codeErr } = await adminClient.from("kode_lahan").insert({
        id: crypto.randomUUID(),
        dibuat_pada: nowIso,
        dibuat_oleh: user.id,
        kode_hp: "SRVR",
        lahan_id: updatedTenancy.lahan_id,
        garapan_id: updatedTenancy.id,
        kode: codeValue,
        aktif: 1,
        dimatikan_pada: null,
      });
      if (codeErr) {
        return jsonResponse({ status: "error", error: codeErr.message }, 500);
      }
      issuedPlotCode = codeValue;
    }
  } else if (invite.jenis === "petugas") {
    // UC-26-T2: Grant `petugas` role on target business if not already active.
    const { data: existingRole } = await adminClient
      .from("peran_pengguna")
      .select("id")
      .eq("bisnis_id", invite.target_id)
      .eq("akun_id", user.id)
      .eq("peran", "petugas")
      .maybeSingle();

    if (!existingRole) {
      const { error: staffErr } = await adminClient
        .from("peran_pengguna")
        .insert({
          id: crypto.randomUUID(),
          dibuat_pada: nowIso,
          dibuat_oleh: user.id,
          kode_hp: "SRVR",
          bisnis_id: invite.target_id,
          akun_id: user.id,
          peran: "petugas",
        });
      if (staffErr) {
        return jsonResponse({ status: "error", error: staffErr.message }, 500);
      }
    }
  }

  return jsonResponse(
    {
      status: "accepted",
      jenis: invite.jenis,
      target_id: invite.target_id,
      accepted_at: nowIso,
      ...(issuedPlotCode ? { kode_lahan: issuedPlotCode } : {}),
    },
    200,
  );
});
