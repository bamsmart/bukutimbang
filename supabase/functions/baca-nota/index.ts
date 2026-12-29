// UC-09-T5 & UC-09-T8: Edge Function `baca-nota` (JSON API for `web_nota/nota.html`).
// Privacy: NEVER exposes debt, payments, or phone numbers.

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

  const url = new URL(req.url);
  const rawToken = (url.searchParams.get("token") ?? url.searchParams.get("t") ?? "").trim();
  if (!rawToken || rawToken.length < 8) {
    return new Response(
      JSON.stringify({ status: "invalid", message: "Tautan tidak berlaku." }),
      { status: 400, headers: corsHeaders },
    );
  }

  const supabase = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
  );

  const tokenHash = await sha256Hex(rawToken);
  const { data: link, error: linkErr } = await supabase
    .from("tautan_nota")
    .select("id, bisnis_id, nota_id, kedaluwarsa_pada, dimatikan_pada")
    .eq("token_hash", tokenHash)
    .maybeSingle();

  if (linkErr || !link) {
    return new Response(
      JSON.stringify({
        status: "not_synced",
        message: "Nota belum terkirim, coba lagi nanti.",
      }),
      { status: 404, headers: corsHeaders },
    );
  }

  if (link.dimatikan_pada) {
    return new Response(
      JSON.stringify({ status: "revoked", message: "Tautan tidak berlaku." }),
      { status: 410, headers: corsHeaders },
    );
  }

  if (link.kedaluwarsa_pada < new Date().toISOString()) {
    return new Response(
      JSON.stringify({ status: "expired", message: "Tautan tidak berlaku." }),
      { status: 410, headers: corsHeaders },
    );
  }

  // Follow correction chain to latest non-draft replacement receipt.
  let activeNotaId: string = link.nota_id;
  let isReplaced = false;

  const notaCols =
    "id, bisnis_id, anggota_id, nomor, status, total_netto_gram, penyesuaian, keterangan_penyesuaian, total_nilai, pengantar, dikunci_pada";

  const { data: initialNota } = await supabase
    .from("nota")
    .select(notaCols)
    .eq("id", activeNotaId)
    .maybeSingle();

  if (!initialNota) {
    return new Response(
      JSON.stringify({
        status: "not_synced",
        message: "Nota belum terkirim, coba lagi nanti.",
      }),
      { status: 404, headers: corsHeaders },
    );
  }

  let activeNota = initialNota;
  for (let hop = 0; hop < 10; hop++) {
    const { data: replacement } = await supabase
      .from("nota")
      .select(notaCols)
      .eq("mengoreksi_nota_id", activeNota.id)
      .in("status", ["terkunci", "harga_menyusul"])
      .order("dibuat_pada", { ascending: false })
      .limit(1)
      .maybeSingle();
    if (!replacement) break;
    activeNota = replacement;
    isReplaced = true;
  }

  const [{ data: bisnisRow }, { data: anggotaRow }, { data: rawTimbangan }, { data: tanggapan }] =
    await Promise.all([
      supabase.from("bisnis").select("nama").eq("id", activeNota.bisnis_id).maybeSingle(),
      supabase.from("anggota").select("nama").eq("id", activeNota.anggota_id).maybeSingle(),
      supabase
        .from("timbangan")
        .select("id, urutan, kualitas_id, bruto_gram, tara_gram, jumlah_karung, potongan_gram, netto_gram, harga_per_kg, nilai")
        .eq("nota_id", activeNota.id)
        .order("urutan", { ascending: true }),
      supabase
        .from("tanggapan_nota")
        .select("tanggapan, pesan, balasan, dibalas_pada, dibuat_pada")
        .eq("nota_id", activeNota.id)
        .order("dibuat_pada", { ascending: false })
        .limit(1)
        .maybeSingle(),
    ]);

  const timbanganIds = (rawTimbangan ?? []).map((t) => t.id as string);
  const kualitasIds = Array.from(
    new Set((rawTimbangan ?? []).map((t) => t.kualitas_id as string).filter(Boolean)),
  );

  const [{ data: kualitasRows }, { data: potonganRows }] = await Promise.all([
    kualitasIds.length > 0
      ? supabase.from("kualitas").select("id, nama").in("id", kualitasIds)
      : Promise.resolve({ data: [] as Array<{ id: string; nama: string }> }),
    timbanganIds.length > 0
      ? supabase
          .from("potongan_timbangan")
          .select("timbangan_id, nama, cara, nilai, hasil_gram")
          .in("timbangan_id", timbanganIds)
      : Promise.resolve({
          data: [] as Array<{
            timbangan_id: string;
            nama: string;
            cara: string;
            nilai: number;
            hasil_gram: number;
          }>,
        }),
  ]);

  const kualitasById = new Map<string, string>(
    (kualitasRows ?? []).map((k) => [k.id as string, (k.nama as string) ?? ""]),
  );
  const potonganByTimbangan = new Map<
    string,
    Array<{ nama: string; cara: string; nilai: number; hasil_gram: number }>
  >();
  for (const p of potonganRows ?? []) {
    const list = potonganByTimbangan.get(p.timbangan_id as string) ?? [];
    list.push({
      nama: p.nama as string,
      cara: p.cara as string,
      nilai: p.nilai as number,
      hasil_gram: p.hasil_gram as number,
    });
    potonganByTimbangan.set(p.timbangan_id as string, list);
  }

  const timbangan = (rawTimbangan ?? []).map((t) => ({
    urutan: t.urutan,
    bruto_gram: t.bruto_gram,
    tara_gram: t.tara_gram,
    jumlah_karung: t.jumlah_karung,
    potongan_gram: t.potongan_gram,
    netto_gram: t.netto_gram,
    harga_per_kg: t.harga_per_kg,
    nilai: t.nilai,
    kualitas: { nama: kualitasById.get(t.kualitas_id as string) ?? "" },
    potongan: potonganByTimbangan.get(t.id as string) ?? [],
  }));

  return new Response(
    JSON.stringify({
      status: isReplaced ? "replaced" : "valid",
      message: isReplaced ? "Nota ini sudah diganti." : null,
      nota: {
        id: activeNota.id,
        nomor: activeNota.nomor,
        status: activeNota.status,
        nama_bisnis: bisnisRow?.nama ?? "",
        nama_anggota: anggotaRow?.nama ?? "",
        pengantar: activeNota.pengantar ?? null,
        total_netto_gram: activeNota.total_netto_gram,
        penyesuaian: activeNota.penyesuaian,
        keterangan_penyesuaian: activeNota.keterangan_penyesuaian,
        total_nilai: activeNota.total_nilai,
        dikunci_pada: activeNota.dikunci_pada,
      },
      timbangan,
      tanggapan: tanggapan ?? null,
    }),
    { status: 200, headers: corsHeaders },
  );
});
