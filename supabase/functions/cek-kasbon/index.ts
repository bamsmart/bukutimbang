// UC-33-T6 & UC-34-T3: Daily kasbon age check Edge Function.
//
// - Day 2 (>= 2 days, < 7 days unanswered `diajukan`): sends a reminder to
//   the lender (plot owner or collector). Lock-screen notification body NEVER
//   contains any Rupiah amount!
// - Day 7 (>= 7 days unanswered `diajukan`): transitions status to `kedaluwarsa`
//   without touching `buku_kas` (balance unchanged, K8), and notifies borrower
//   that the request closed and can be submitted again.

import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { requireServiceAuth } from "../_shared/service_auth.ts";

const REMINDER_DAYS = 2;
const EXPIRE_DAYS = 7;

Deno.serve(async (req) => {
  if (req.method !== "POST") {
    return new Response(JSON.stringify({ error: "Method not allowed" }), {
      status: 405,
      headers: { "Content-Type": "application/json" },
    });
  }

  const authError = requireServiceAuth(req);
  if (authError) return authError;

  const supabase = createClient(
    Deno.env.get("SUPABASE_URL") ?? "",
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "",
  );

  const now = new Date();
  const { data: pending, error } = await supabase
    .from("kasbon")
    .select("id, pihak, lahan_id, garapan_id, bisnis_id, anggota_id, dibuat_pada, dibuat_oleh")
    .eq("status", "diajukan");

  if (error) {
    return new Response(JSON.stringify({ error: error.message }), {
      status: 500,
      headers: { "Content-Type": "application/json" },
    });
  }

  let reminded = 0;
  let expired = 0;

  for (const row of pending ?? []) {
    const created = new Date(row.dibuat_pada);
    const ageDays = Math.floor(
      (now.getTime() - created.getTime()) / (24 * 60 * 60 * 1000),
    );

    if (ageDays >= EXPIRE_DAYS) {
      await supabase
        .from("kasbon")
        .update({
          status: "kedaluwarsa",
          alasan_jawaban: "Tidak dijawab dalam 7 hari",
        })
        .eq("id", row.id)
        .eq("status", "diajukan");

      // Notify borrower (no money amount on lock screen!)
      await supabase.from("pemberitahuan").insert({
        id: crypto.randomUUID(),
        dibuat_pada: now.toISOString(),
        dibuat_oleh: row.dibuat_oleh,
        kode_hp: "server",
        akun_id: row.dibuat_oleh,
        jenis: "kasbon_kedaluwarsa",
        judul: "Permintaan kasbon ditutup",
        isi: "Permintaan kasbon tidak dijawab dalam 7 hari dan ditutup otomatis. Anda boleh mengajukan lagi.",
        rute: row.pihak === "pemilik_lahan" ? `/garden/kasbon/${row.garapan_id}` : "/anggota",
      });
      expired++;
    } else if (ageDays >= REMINDER_DAYS) {
      let lenderAccountId: string | null = null;
      if (row.pihak === "pemilik_lahan" && row.lahan_id) {
        const { data: plot } = await supabase
          .from("lahan")
          .select("pemilik_akun_id")
          .eq("id", row.lahan_id)
          .maybeSingle();
        lenderAccountId = plot?.pemilik_akun_id ?? null;
      } else if (row.pihak === "pengepul" && row.bisnis_id) {
        const { data: biz } = await supabase
          .from("bisnis")
          .select("pemilik_akun_id")
          .eq("id", row.bisnis_id)
          .maybeSingle();
        lenderAccountId = biz?.pemilik_akun_id ?? null;
      }

      if (lenderAccountId) {
        const dedupKey = `kasbon_pengingat_2_hari:${row.id}`;
        const { data: existingLog } = await supabase
          .from("log_kabar_harian")
          .select("kunci")
          .eq("kunci", dedupKey)
          .maybeSingle();
        if (existingLog) continue;

        const { error: logErr } = await supabase
          .from("log_kabar_harian")
          .insert({
            kunci: dedupKey,
            dikirim_pada: now.toISOString(),
          });
        if (logErr) continue;

        // Lock-screen safe reminder: NEVER contains Rupiah amount!
        await supabase.from("pemberitahuan").insert({
          id: crypto.randomUUID(),
          dibuat_pada: now.toISOString(),
          dibuat_oleh: lenderAccountId,
          kode_hp: "server",
          akun_id: lenderAccountId,
          jenis: "pengingat_kasbon_2_hari",
          judul: "Ada permintaan kasbon menunggu jawaban",
          isi: "Permintaan kasbon belum dijawab selama 2 hari. Ketuk untuk membuka aplikasi.",
          rute: row.pihak === "pemilik_lahan"
            ? `/garden/kasbon/${row.garapan_id}`
            : `/collector/kasbon/${row.bisnis_id}`,
        });
        reminded++;
      }
    }
  }

  return new Response(JSON.stringify({ ok: true, reminded, expired }), {
    status: 200,
    headers: { "Content-Type": "application/json" },
  });
});
