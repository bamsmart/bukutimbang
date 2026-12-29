// Supabase Edge Function: terima-undangan (UC-05-T4)
//
// Handles single-use, 7-day member/worker invitation preview (GET) and
// confirmation (POST). Never stores or queries raw tokens — always hashes the
// presented token with SHA-256 and matches `undangan.token_hash`.
//
// Status responses:
// - 200 { status: "valid" | "accepted", ... }
// - 400 { status: "invalid", error: ... }
// - 401 { status: "unauthorized", error: ... }
// - 404 { status: "not_found", error: ... }
// - 409 { status: "used", error: ... }        (K3: cannot be reused)
// - 410 { status: "expired", error: ... }     (past 7-day expiry)

import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const CORS_HEADERS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, content-type",
  "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
  "Content-Type": "application/json",
};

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
        error: "Undangan ini sudah dipakai. Minta pengepul mengirim ulang.",
      },
      409,
    );
  }

  // 7-day expiry enforcement.
  if (new Date(invite.kedaluwarsa_pada) <= now) {
    return jsonResponse(
      {
        status: "expired",
        error: "Undangan sudah kedaluwarsa. Minta pengepul mengirim ulang.",
      },
      410,
    );
  }

  // GET: return invitation preview without modifying state.
  if (req.method === "GET") {
    let targetName = "";
    let businessName = "";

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
    }

    return jsonResponse(
      {
        status: "valid",
        jenis: invite.jenis,
        target_name: targetName,
        business_name: businessName,
        kedaluwarsa_pada: invite.kedaluwarsa_pada,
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

  // K2: Link authenticated user to `anggota` and mark status `aktif`.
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
    const { error: tenancyError } = await adminClient
      .from("garapan")
      .update({
        penggarap_akun_id: user.id,
        status: "aktif",
      })
      .eq("id", invite.target_id);

    if (tenancyError) {
      return jsonResponse({ status: "error", error: tenancyError.message }, 500);
    }
  }

  return jsonResponse(
    {
      status: "accepted",
      jenis: invite.jenis,
      target_id: invite.target_id,
      accepted_at: nowIso,
    },
    200,
  );
});
