// UC-25-T4: Edge Function `kabar-bayar-anggota`
// Dipanggil setelah pengepul mencatat pembayaran nota atau cicilan utang
// (`bayar_tunai`, `potong_utang`, `cicilan_tunai`, `bayar_pemilik`) di `buku_kas`.
// Menghitung sisa utang terbaru (`SUM(efek_utang)`) dan belum dibayar (`SUM(efek_panen)`)
// langsung dari `buku_kas` (identik dengan aplikasi pengepul), lalu menulis
// `pemberitahuan` untuk akun anggota dan mengirim push kabar bila tersedia.

import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { requireServiceAuth } from "../_shared/service_auth.ts";

const PAYMENT_TYPES = new Set([
  "bayar_tunai",
  "potong_utang",
  "cicilan_tunai",
  "bayar_pemilik",
]);

function formatRupiah(amount: number): string {
  const sign = amount < 0 ? "-" : "";
  const formatted = Math.abs(Math.trunc(amount))
    .toString()
    .replace(/\B(?=(\d{3})+(?!\d))/g, ".");
  return `${sign}Rp${formatted}`;
}

export function buildMemberPaymentNotification(input: {
  businessName: string;
  paymentType: string;
  paymentAmount: number;
  remainingDebt: number;
  unpaidHarvest: number;
}): { title: string; body: string; pushTitle: string; pushBody: string } {
  const jenisLabel =
    input.paymentType === "cicilan_tunai"
      ? "Cicilan utang dicatat"
      : input.paymentType === "potong_utang"
      ? "Pembayaran potong utang dicatat"
      : "Pembayaran nota dicatat";

  const debtText =
    input.remainingDebt > 0
      ? `Sisa utang terbaru: ${formatRupiah(input.remainingDebt)}`
      : "Utang sudah lunas (Rp0)";

  return {
    title: `${input.businessName}: ${jenisLabel}`,
    body: `${jenisLabel} ${formatRupiah(input.paymentAmount)}. ${debtText}.`,
    // Push notification keeps lock screen concise while app/web notification
    // shows exact remaining debt.
    pushTitle: `${input.businessName}: ${jenisLabel}`,
    pushBody:
      input.remainingDebt > 0
        ? "Pembayaran telah dicatat. Buka halaman anggota untuk melihat sisa utang terbaru."
        : "Pembayaran telah dicatat dan utang Anda dinyatakan lunas.",
  };
}

Deno.serve(async (req: Request) => {
  if (req.method !== "POST") {
    return new Response(JSON.stringify({ error: "Method not allowed" }), {
      status: 405,
      headers: { "Content-Type": "application/json" },
    });
  }

  const authError = requireServiceAuth(req);
  if (authError) return authError;

  try {
    const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
    const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
    const fcmServerKey = Deno.env.get("FCM_SERVER_KEY") ?? "";
    const supabase = createClient(supabaseUrl, serviceRoleKey);

    const payload = await req.json();
    const record = payload.record ?? payload;
    const {
      buku,
      bisnis_id,
      anggota_id,
      jenis,
      jumlah,
      dibuat_oleh,
    } = record;

    if (buku && buku !== "pengepul_anggota") {
      return new Response(JSON.stringify({ skipped: true, reason: "bukan buku pengepul_anggota" }), {
        status: 200,
        headers: { "Content-Type": "application/json" },
      });
    }

    if (!bisnis_id || !anggota_id || !jenis || !PAYMENT_TYPES.has(jenis)) {
      return new Response(
        JSON.stringify({ skipped: true, reason: "jenis bukan pembayaran anggota" }),
        { status: 200, headers: { "Content-Type": "application/json" } },
      );
    }

    const [{ data: member }, { data: business }, { data: ledgerRows }] = await Promise.all([
      supabase
        .from("anggota")
        .select("id, nama, akun_id")
        .eq("id", anggota_id)
        .eq("bisnis_id", bisnis_id)
        .maybeSingle(),
      supabase.from("bisnis").select("id, nama").eq("id", bisnis_id).maybeSingle(),
      supabase
        .from("buku_kas")
        .select("efek_panen, efek_utang")
        .eq("buku", "pengepul_anggota")
        .eq("bisnis_id", bisnis_id)
        .eq("anggota_id", anggota_id),
    ]);

    if (!member || !member.akun_id) {
      return new Response(
        JSON.stringify({ skipped: true, reason: "anggota belum terhubung ke akun" }),
        { status: 200, headers: { "Content-Type": "application/json" } },
      );
    }

    let unpaidHarvest = 0;
    let remainingDebt = 0;
    for (const row of ledgerRows ?? []) {
      unpaidHarvest += Number(row.efek_panen || 0);
      remainingDebt += Number(row.efek_utang || 0);
    }

    const message = buildMemberPaymentNotification({
      businessName: business?.nama ?? "Pengepul",
      paymentType: jenis,
      paymentAmount: Number(jumlah || 0),
      remainingDebt,
      unpaidHarvest,
    });

    const { data: inserted, error: insertError } = await supabase
      .from("pemberitahuan")
      .insert({
        id: crypto.randomUUID(),
        dibuat_pada: new Date().toISOString(),
        dibuat_oleh: dibuat_oleh ?? member.akun_id,
        kode_hp: "server",
        akun_id: member.akun_id,
        jenis: "bayar_anggota",
        judul: message.title,
        isi: message.body,
        rute: `/anggota?bisnis_id=${bisnis_id}#utang`,
      })
      .select("id")
      .single();

    if (insertError) {
      return new Response(JSON.stringify({ error: insertError.message }), {
        status: 500,
        headers: { "Content-Type": "application/json" },
      });
    }

    let sentPushCount = 0;
    if (fcmServerKey) {
      const { data: devices } = await supabase
        .from("perangkat")
        .select("token_kabar")
        .eq("akun_id", member.akun_id)
        .is("dikeluarkan_pada", null)
        .not("token_kabar", "is", null);

      for (const dev of devices ?? []) {
        if (!dev.token_kabar) continue;
        await fetch("https://fcm.googleapis.com/fcm/send", {
          method: "POST",
          headers: {
            "Content-Type": "application/json",
            Authorization: `key=${fcmServerKey}`,
          },
          body: JSON.stringify({
            to: dev.token_kabar,
            notification: {
              title: message.pushTitle,
              body: message.pushBody,
            },
            data: {
              rute: `/anggota?bisnis_id=${bisnis_id}#utang`,
              jenis: "bayar_anggota",
            },
          }),
        });
        sentPushCount += 1;
      }
    }

    return new Response(
      JSON.stringify({
        ok: true,
        pemberitahuan_id: inserted?.id ?? null,
        sisa_utang: remainingDebt,
        belum_dibayar: unpaidHarvest,
        sent_push_count: sentPushCount,
      }),
      { status: 200, headers: { "Content-Type": "application/json" } },
    );
  } catch (err) {
    return new Response(JSON.stringify({ error: String(err) }), {
      status: 500,
      headers: { "Content-Type": "application/json" },
    });
  }
});
