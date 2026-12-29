// UC-09-T5: Edge Function `tanggapi-nota` (member confirms `cocok` or disputes `disanggah`).

import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "content-type",
  "Content-Type": "application/json; charset=utf-8",
};

async function sha256Hex(raw: string): Promise<string> {
  const bytes = new TextEncoder().encode(raw);
  const digest = await crypto.subtle.digest("SHA-256", bytes);
  return Array.from(new Uint8Array(digest))
    .map((b) => b.toString(16).padStart(2, "0"))
    .join("");
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response(null, { status: 204, headers: corsHeaders });
  }
  if (req.method !== "POST") {
    return new Response(JSON.stringify({ error: "method_not_allowed" }), {
      status: 405,
      headers: corsHeaders,
    });
  }

  const body = await req.json().catch(() => null);
  const rawToken = typeof body?.token === "string" ? body.token.trim() : "";
  const tanggapan = typeof body?.tanggapan === "string" ? body.tanggapan : "";
  const pesan = typeof body?.pesan === "string" ? body.pesan.trim() : "";

  if (!rawToken || (tanggapan !== "cocok" && tanggapan !== "disanggah")) {
    return new Response(
      JSON.stringify({ error: "masukan_tidak_valid" }),
      { status: 400, headers: corsHeaders },
    );
  }
  if (tanggapan === "disanggah" && pesan.length === 0) {
    return new Response(
      JSON.stringify({
        error: "alasan_wajib",
        message: "Isi alasan sanggahan terlebih dahulu.",
      }),
      { status: 400, headers: corsHeaders },
    );
  }

  const supabase = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
  );

  const tokenHash = await sha256Hex(rawToken);
  const { data: link } = await supabase
    .from("tautan_nota")
    .select("bisnis_id, nota_id, kedaluwarsa_pada, dimatikan_pada")
    .eq("token_hash", tokenHash)
    .maybeSingle();

  const nowIso = new Date().toISOString();
  if (!link) {
    return new Response(
      JSON.stringify({
        status: "not_synced",
        message: "Nota belum terkirim, coba lagi nanti.",
      }),
      { status: 404, headers: corsHeaders },
    );
  }
  if (link.dimatikan_pada || link.kedaluwarsa_pada < nowIso) {
    return new Response(
      JSON.stringify({
        status: "expired",
        message: "Tautan tidak berlaku.",
      }),
      { status: 410, headers: corsHeaders },
    );
  }

  let targetNotaId: string = link.nota_id;
  for (let hop = 0; hop < 10; hop++) {
    const { data: replacement } = await supabase
      .from("nota")
      .select("id")
      .eq("mengoreksi_nota_id", targetNotaId)
      .in("status", ["terkunci", "harga_menyusul"])
      .order("dibuat_pada", { ascending: false })
      .limit(1)
      .maybeSingle();
    if (!replacement) break;
    targetNotaId = replacement.id;
  }

  const { error } = await supabase.from("tanggapan_nota").insert({
    id: crypto.randomUUID(),
    dibuat_pada: nowIso,
    dibuat_oleh: "00000000-0000-0000-0000-000000000000",
    kode_hp: "WEB1",
    bisnis_id: link.bisnis_id,
    nota_id: targetNotaId,
    tanggapan,
    pesan: tanggapan === "disanggah" ? pesan : null,
  });

  if (error) {
    return new Response(JSON.stringify({ error: "gagal_menyimpan" }), {
      status: 500,
      headers: corsHeaders,
    });
  }

  return new Response(
    JSON.stringify({ ok: true, tanggapan }),
    { status: 200, headers: corsHeaders },
  );
});
