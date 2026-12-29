// UC-29-T2: Edge Function `pembenaran-nota-luar`
// Lets an external (non-app) collector verify a paper receipt (`nota_luar` /
// `nota_lahan`) via a single-use, 7-day link sent by the plot owner over WA.
//
// Status responses:
// - GET ?token=...
//   - 200 { status: "valid", ... }
//   - 400 { status: "invalid", ... }
//   - 404 { status: "not_found", ... }
//   - 409 { status: "used", ... }     (single-use already consumed)
//   - 410 { status: "expired" | "revoked", ... } (past 7-day validity or disabled)
// - POST { token, jawaban: "benar" | "salah", koreksi_netto_gram?, koreksi_harga_per_kg?, koreksi_total?, catatan? }
//   - 200 { status: "confirmed" | "disputed", label_sumber: ... }
//   - 409 { status: "used", ... }     (atomic single-use rejection)

import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "content-type",
  "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
  "Content-Type": "application/json; charset=utf-8",
};

function jsonResponse(body: Record<string, unknown>, status: number): Response {
  return new Response(JSON.stringify(body), { status, headers: corsHeaders });
}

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
  if (req.method !== "GET" && req.method !== "POST") {
    return jsonResponse({ status: "invalid", error: "method_not_allowed" }, 405);
  }

  const supabase = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
  );

  let rawToken = "";
  let body: Record<string, unknown> | null = null;
  if (req.method === "GET") {
    rawToken = new URL(req.url).searchParams.get("token")?.trim() ?? "";
  } else {
    body = await req.json().catch(() => null);
    rawToken = typeof body?.token === "string" ? body.token.trim() : "";
  }

  if (!rawToken) {
    return jsonResponse(
      { status: "invalid", message: "Token pembenaran wajib diisi." },
      400,
    );
  }

  const tokenHash = await sha256Hex(rawToken);
  const nowIso = new Date().toISOString();

  const { data: link, error: linkErr } = await supabase
    .from("tautan_pembenaran")
    .select(
      "id, lahan_id, nota_lahan_id, nomor_wa_pengepul, kedaluwarsa_pada, dipakai_pada, dimatikan_pada",
    )
    .eq("token_hash", tokenHash)
    .maybeSingle();

  if (linkErr) {
    return jsonResponse({ status: "error", message: linkErr.message }, 500);
  }
  if (!link) {
    return jsonResponse(
      { status: "not_found", message: "Tautan pembenaran tidak ditemukan." },
      404,
    );
  }
  if (link.dimatikan_pada !== null) {
    return jsonResponse(
      { status: "revoked", message: "Tautan pembenaran sudah dimatikan." },
      410,
    );
  }
  if (link.dipakai_pada !== null) {
    return jsonResponse(
      { status: "used", message: "Tautan pembenaran ini sudah pernah dipakai." },
      409,
    );
  }
  if (link.kedaluwarsa_pada <= nowIso) {
    return jsonResponse(
      { status: "expired", message: "Tautan pembenaran sudah kedaluwarsa (lewat 7 hari)." },
      410,
    );
  }

  const { data: plotReceipt, error: receiptErr } = await supabase
    .from("nota_lahan")
    .select(
      "id, lahan_id, garapan_id, tanggal, nama_pengepul, bruto_gram, potongan_gram, netto_gram, harga_per_kg, penyesuaian, keterangan_penyesuaian, nilai, label_sumber, foto_path",
    )
    .eq("id", link.nota_lahan_id)
    .maybeSingle();

  if (receiptErr || !plotReceipt) {
    return jsonResponse(
      { status: "not_found", message: "Data nota tidak ditemukan." },
      404,
    );
  }

  if (req.method === "GET") {
    let fotoUrl: string | null = null;
    if (plotReceipt.foto_path) {
      const { data: signed } = await supabase.storage
        .from("foto-bukti")
        .createSignedUrl(plotReceipt.foto_path, 3600);
      fotoUrl = signed?.signedUrl ?? null;
    }

    return jsonResponse(
      {
        status: "valid",
        nomor_wa_pengepul: link.nomor_wa_pengepul,
        kedaluwarsa_pada: link.kedaluwarsa_pada,
        nota_lahan: {
          tanggal: plotReceipt.tanggal,
          nama_pengepul: plotReceipt.nama_pengepul,
          bruto_gram: plotReceipt.bruto_gram,
          potongan_gram: plotReceipt.potongan_gram,
          netto_gram: plotReceipt.netto_gram,
          harga_per_kg: plotReceipt.harga_per_kg,
          penyesuaian: plotReceipt.penyesuaian,
          keterangan_penyesuaian: plotReceipt.keterangan_penyesuaian,
          nilai: plotReceipt.nilai,
          foto_url: fotoUrl,
        },
      },
      200,
    );
  }

  // POST: process Benar (`benar`) or Salah (`salah`).
  const jawaban = typeof body?.jawaban === "string" ? body.jawaban.trim() : "";
  if (jawaban !== "benar" && jawaban !== "salah") {
    return jsonResponse(
      { status: "invalid", message: "Jawaban harus 'benar' atau 'salah'." },
      400,
    );
  }

  const koreksiNetto =
    typeof body?.koreksi_netto_gram === "number"
      ? Math.trunc(body.koreksi_netto_gram)
      : null;
  const koreksiHarga =
    typeof body?.koreksi_harga_per_kg === "number"
      ? Math.trunc(body.koreksi_harga_per_kg)
      : null;
  const koreksiTotal =
    typeof body?.koreksi_total === "number"
      ? Math.trunc(body.koreksi_total)
      : null;
  const catatan = typeof body?.catatan === "string" ? body.catatan.trim() : "";

  if (
    jawaban === "salah" &&
    koreksiNetto === null &&
    koreksiHarga === null &&
    koreksiTotal === null &&
    catatan.length === 0
  ) {
    return jsonResponse(
      {
        status: "invalid",
        message: "Isi angka yang benar atau keterangan kesalahan terlebih dahulu.",
      },
      400,
    );
  }

  // Atomic single-use claim: rejects concurrent or second submission with 409.
  const { data: claimed, error: claimErr } = await supabase
    .from("tautan_pembenaran")
    .update({
      dipakai_pada: nowIso,
      jawaban,
      koreksi_netto_gram: koreksiNetto,
      koreksi_harga_per_kg: koreksiHarga,
      koreksi_total: koreksiTotal,
      catatan: catatan || null,
    })
    .eq("id", link.id)
    .is("dipakai_pada", null)
    .is("dimatikan_pada", null)
    .gt("kedaluwarsa_pada", nowIso)
    .select("id");

  if (claimErr) {
    return jsonResponse({ status: "error", message: claimErr.message }, 500);
  }
  if (!claimed || claimed.length === 0) {
    return jsonResponse(
      { status: "used", message: "Tautan ini sudah pernah dipakai atau kedaluwarsa." },
      409,
    );
  }

  if (jawaban === "benar") {
    // K1: Label changes to `dibenarkan_pengepul`.
    const { error: updateErr } = await supabase
      .from("nota_lahan")
      .update({ label_sumber: "dibenarkan_pengepul" })
      .eq("id", plotReceipt.id);
    if (updateErr) {
      return jsonResponse({ status: "error", message: updateErr.message }, 500);
    }

    return jsonResponse(
      {
        status: "confirmed",
        label_sumber: "dibenarkan_pengepul",
      },
      200,
    );
  }

  // Jawaban `salah`: keep `dicatat_sendiri` and insert `pemeriksaan` flag.
  const parts: string[] = ["Pengepul luar menyatakan angka nota berbeda."];
  if (koreksiNetto !== null) parts.push(`Netto benar: ${koreksiNetto} gram.`);
  if (koreksiHarga !== null) parts.push(`Harga benar: Rp${koreksiHarga}/kg.`);
  if (koreksiTotal !== null) parts.push(`Total benar: Rp${koreksiTotal}.`);
  if (catatan) parts.push(`Catatan: ${catatan}`);

  const { error: inspectErr } = await supabase.from("pemeriksaan").insert({
    id: crypto.randomUUID(),
    dibuat_pada: nowIso,
    dibuat_oleh: link.lahan_id,
    kode_hp: "SRVR",
    lahan_id: plotReceipt.lahan_id,
    garapan_id: plotReceipt.garapan_id,
    nota_lahan_id: plotReceipt.id,
    kabar_panen_id: null,
    jenis: "sanggahan_pengepul_luar",
    pesan: parts.join(" "),
  });

  if (inspectErr) {
    return jsonResponse({ status: "error", message: inspectErr.message }, 500);
  }

  return jsonResponse(
    {
      status: "disputed",
      label_sumber: "dicatat_sendiri",
    },
    200,
  );
});
