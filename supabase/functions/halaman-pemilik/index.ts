// UC-31-T2: Edge Function `halaman-pemilik`
// Provides iPhone / mobile Safari web access for plot owners (`pemilik_lahan`)
// using the EXACT same integer formulas as the Android app (R8, R9, R10, R11,
// R12, R15) — zero floating-point money/weight math, zero weighing features,
// and strict plot-owner isolation (never exposes collector `nota`, `timbangan`,
// or collector-member `buku_kas`).
// Endpoints (all require Bearer JWT of an authenticated plot owner):
// - GET ?year=2026&month=2026-12
//     Returns owner home summary (plots, achievement %, separate rubber/palm kg,
//     annual R9 net income, R10 cash in hand, pending remittances, signed photo URLs).
// - POST { action: "konfirmasi_setoran", setoran_id: string }
//     Confirms a worker remittance (`setoran.status = 'diterima'`) and appends
//     immutable `buku_kas` rows (`setoran_diterima` and optional `bayar_pinjaman`).

import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, content-type",
  "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
  "Content-Type": "application/json; charset=utf-8",
};

function jsonResponse(body: Record<string, unknown>, status: number): Response {
  return new Response(JSON.stringify(body), { status, headers: corsHeaders });
}

// Exact half-up integer division matching `lib/core/money/money.dart#roundHalfUp`.
export function roundHalfUp(numerator: number, denominator: number): number {
  if (denominator <= 0) {
    throw new Error("denominator must be positive");
  }
  const n = Math.trunc(numerator);
  const d = Math.trunc(denominator);
  if (n >= 0) {
    return Math.trunc((2 * n + d) / (2 * d));
  }
  return -Math.trunc((2 * -n + d) / (2 * d));
}

// Exact R8 owner expense portion matching `ownerPortionRupiahR8`.
export function ownerPortionRupiahR8(
  amountRupiah: number,
  ownerPortionBp: number,
): number {
  return roundHalfUp(amountRupiah * ownerPortionBp, 10000);
}

// Exact R9 net income matching `calculateOwnerNetIncomeR9` (`HitungBersih`).
export function calculateOwnerNetIncomeR9(
  ownerIncomeRupiah: number,
  expenses: Array<{
    jumlah: number;
    porsi_pemilik_bp: number;
    golongan: string;
    disetujui_pada: string | null;
  }>,
) {
  let operationalExpense = 0;
  let investmentExpense = 0;
  for (const e of expenses) {
    if (!e.disetujui_pada) continue;
    const ownerPortion = ownerPortionRupiahR8(e.jumlah, e.porsi_pemilik_bp);
    if (e.golongan === "investasi") {
      investmentExpense += ownerPortion;
    } else {
      operationalExpense += ownerPortion;
    }
  }
  return {
    pemasukan_pemilik: ownerIncomeRupiah,
    pengeluaran_operasional: operationalExpense,
    penghasilan_bersih: ownerIncomeRupiah - operationalExpense,
    investasi: investmentExpense,
  };
}

// Exact R11/R12 achievement % matching `calculateAchievementPercent`.
export function calculateAchievementPercent(
  actualGram: number,
  fairGram: number,
): number | null {
  if (fairGram <= 0) return null;
  return roundHalfUp(actualGram * 100, fairGram);
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response(null, { status: 204, headers: corsHeaders });
  }

  const authHeader = req.headers.get("Authorization") ?? "";
  const token = authHeader.replace(/^Bearer\s+/i, "").trim();
  if (!token) {
    return jsonResponse(
      { error: "unauthorized", message: "Masuk dengan akun pemilik terlebih dahulu." },
      401,
    );
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
  const admin = createClient(supabaseUrl, serviceKey);

  const {
    data: { user },
    error: authErr,
  } = await admin.auth.getUser(token);
  if (authErr || !user) {
    return jsonResponse(
      { error: "unauthorized", message: "Sesi masuk tidak valid atau berakhir." },
      401,
    );
  }

  const ownerId = user.id;

  // Fetch strictly the plots owned by this account.
  const { data: plots, error: plotsErr } = await admin
    .from("lahan")
    .select("id, nama, komoditas, luas_m2, status, sudah_menghasilkan")
    .eq("pemilik_akun_id", ownerId);

  if (plotsErr) {
    return jsonResponse({ error: "db_error", message: plotsErr.message }, 500);
  }

  const plotIds = (plots ?? []).map((p) => p.id as string);

  if (req.method === "POST") {
    const body = await req.json().catch(() => null);
    if (!body || body.action !== "konfirmasi_setoran") {
      return jsonResponse({ error: "invalid_action" }, 400);
    }
    const setoranId =
      typeof body.setoran_id === "string" ? body.setoran_id.trim() : "";
    if (!setoranId) {
      return jsonResponse({ error: "missing_setoran_id" }, 400);
    }

    const { data: remit, error: remitErr } = await admin
      .from("setoran")
      .select("id, lahan_id, garapan_id, jumlah, untuk_pinjaman, status")
      .eq("id", setoranId)
      .maybeSingle();

    if (remitErr || !remit || !plotIds.includes(remit.lahan_id as string)) {
      return jsonResponse(
        { error: "forbidden", message: "Setoran tidak ditemukan pada kebun Anda." },
        403,
      );
    }
    if (remit.status !== "dikirim") {
      return jsonResponse(
        { error: "already_processed", message: "Setoran ini sudah diproses." },
        409,
      );
    }

    const nowIso = new Date().toISOString();
    const { data: updatedRemit, error: updErr } = await admin
      .from("setoran")
      .update({ status: "diterima", dikonfirmasi_pada: nowIso })
      .eq("id", setoranId)
      .eq("status", "dikirim")
      .select("id")
      .maybeSingle();

    if (updErr) {
      return jsonResponse({ error: "db_error", message: updErr.message }, 500);
    }
    if (!updatedRemit) {
      return jsonResponse(
        { error: "already_processed", message: "Setoran ini sudah diproses." },
        409,
      );
    }

    const total = Math.trunc(remit.jumlah as number);
    const forLoan = Math.trunc((remit.untuk_pinjaman as number) ?? 0);
    const forOwnerShare = total - forLoan;

    if (forOwnerShare > 0) {
      await admin.from("buku_kas").insert({
        id: crypto.randomUUID(),
        dibuat_pada: nowIso,
        dibuat_oleh: ownerId,
        kode_hp: "WEB0",
        buku: "penggarap_pemilik",
        lahan_id: remit.lahan_id,
        garapan_id: remit.garapan_id,
        jenis: "setoran_diterima",
        jumlah: forOwnerShare,
        efek_panen: 0,
        efek_utang: 0,
        efek_bagian: -forOwnerShare,
        efek_ganti: 0,
        efek_pinjam: 0,
        sumber: "transfer",
        setoran_id: setoranId,
      });
    }
    if (forLoan > 0) {
      await admin.from("buku_kas").insert({
        id: crypto.randomUUID(),
        dibuat_pada: nowIso,
        dibuat_oleh: ownerId,
        kode_hp: "WEB0",
        buku: "penggarap_pemilik",
        lahan_id: remit.lahan_id,
        garapan_id: remit.garapan_id,
        jenis: "bayar_pinjaman",
        jumlah: forLoan,
        efek_panen: 0,
        efek_utang: 0,
        efek_bagian: 0,
        efek_ganti: 0,
        efek_pinjam: -forLoan,
        sumber: "transfer",
        setoran_id: setoranId,
      });
    }

    return jsonResponse(
      { status: "confirmed", setoran_id: setoranId, dikonfirmasi_pada: nowIso },
      200,
    );
  }

  if (req.method !== "GET") {
    return jsonResponse({ error: "method_not_allowed" }, 405);
  }

  const url = new URL(req.url);
  const now = new Date();
  const year = Number(url.searchParams.get("year")) || now.getUTCFullYear();
  const monthYm =
    url.searchParams.get("month") ??
    `${year}-${String(now.getUTCMonth() + 1).padStart(2, "0")}`;

  if (plotIds.length === 0) {
    return jsonResponse(
      {
        year,
        month: monthYm,
        plots: [],
        totals: {
          pemasukan_pemilik: 0,
          pengeluaran_operasional: 0,
          penghasilan_bersih: 0,
          sudah_di_tangan: 0,
          investasi: 0,
          total_karet_gram: 0,
          total_sawit_gram: 0,
        },
        pending_remittances: [],
      },
      200,
    );
  }

  const yearStart = `${year}-01-01`;
  const yearEnd = `${year}-12-31`;

  const [{ data: receipts }, { data: expenses }, { data: benchmarks }, { data: remittances }, { data: ledger }] =
    await Promise.all([
      admin
        .from("nota_lahan")
        .select(
          "id, lahan_id, tanggal, nama_pengepul, netto_gram, nilai, bagian_pemilik, label_sumber, foto_path, dibatalkan_pada, ditolak_penggarap_pada",
        )
        .in("lahan_id", plotIds)
        .gte("tanggal", yearStart)
        .lte("tanggal", yearEnd)
        .is("dibatalkan_pada", null)
        .is("ditolak_penggarap_pada", null)
        .is("ganda_dari_id", null),
      admin
        .from("biaya_kebun")
        .select(
          "id, lahan_id, jenis, jumlah, porsi_pemilik_bp, dibayar_oleh, tanggal_bayar, golongan, disetujui_pada",
        )
        .in("lahan_id", plotIds)
        .gte("tanggal_bayar", yearStart)
        .lte("tanggal_bayar", yearEnd),
      admin
        .from("patokan_hasil")
        .select("lahan_id, bulan, wajar_gram")
        .in("lahan_id", plotIds)
        .eq("bulan", monthYm),
      admin
        .from("setoran")
        .select("id, lahan_id, garapan_id, jumlah, untuk_pinjaman, cara, status, bukti_path, dibuat_pada")
        .in("lahan_id", plotIds)
        .eq("status", "dikirim")
        .order("dibuat_pada", { ascending: false }),
      admin
        .from("buku_kas")
        .select("id, lahan_id, jenis, jumlah, membalik_id, dibuat_pada")
        .in("lahan_id", plotIds)
        .eq("buku", "penggarap_pemilik")
        .gte("dibuat_pada", `${year}-01-01T00:00:00Z`)
        .lte("dibuat_pada", `${year}-12-31T23:59:59Z`),
    ]);

  let totalIncome = 0;
  let totalRubberGram = 0;
  let totalPalmGram = 0;
  const plotMap = new Map<string, Record<string, unknown>>();
  for (const p of plots ?? []) {
    plotMap.set(p.id as string, p as Record<string, unknown>);
  }

  const plotMonthGram = new Map<string, number>();
  const receiptItems = [];
  for (const r of receipts ?? []) {
    const share = (r.bagian_pemilik as number | null) ?? 0;
    const gram = (r.netto_gram as number | null) ?? 0;
    if (r.nilai !== null) {
      totalIncome += share;
    }
    const plot = plotMap.get(r.lahan_id as string);
    if (plot?.komoditas === "sawit") {
      totalPalmGram += gram;
    } else {
      totalRubberGram += gram;
    }
    if (String(r.tanggal).startsWith(monthYm)) {
      plotMonthGram.set(
        r.lahan_id as string,
        (plotMonthGram.get(r.lahan_id as string) ?? 0) + gram,
      );
    }
    let fotoUrl: string | null = null;
    if (r.foto_path) {
      const { data: signed } = await admin.storage
        .from("foto-bukti")
        .createSignedUrl(r.foto_path as string, 3600);
      fotoUrl = signed?.signedUrl ?? null;
    }
    receiptItems.push({
      id: r.id,
      lahan_id: r.lahan_id,
      tanggal: r.tanggal,
      nama_pengepul: r.nama_pengepul,
      netto_gram: gram,
      bagian_pemilik: r.nilai !== null ? share : null,
      label_sumber: r.label_sumber,
      foto_url: fotoUrl,
    });
  }

  const r9 = calculateOwnerNetIncomeR9(
    totalIncome,
    (expenses ?? []) as Array<{
      jumlah: number;
      porsi_pemilik_bp: number;
      golongan: string;
      disetujui_pada: string | null;
    }>,
  );

  // R10 Cash in hand: confirmed share remittances - owner-paid operational expenses - reimbursements paid
  // Respect `pembalik` reversal rows so reversed remittances/reimbursements never overstate R10.
  const ledgerById = new Map<string, Record<string, unknown>>();
  for (const row of ledger ?? []) {
    ledgerById.set(row.id as string, row as Record<string, unknown>);
  }
  let confirmedShareRemits = 0;
  let reimbursementsPaid = 0;
  for (const row of ledger ?? []) {
    if (row.jenis === "setoran_diterima") {
      confirmedShareRemits += Math.trunc(row.jumlah as number);
    } else if (row.jenis === "bayar_penggantian") {
      reimbursementsPaid += Math.trunc(row.jumlah as number);
    } else if (row.jenis === "pembalik" && row.membalik_id) {
      const orig = ledgerById.get(row.membalik_id as string);
      if (orig?.jenis === "setoran_diterima") {
        confirmedShareRemits -= Math.trunc(row.jumlah as number);
      } else if (orig?.jenis === "bayar_penggantian") {
        reimbursementsPaid -= Math.trunc(row.jumlah as number);
      }
    }
  }
  let ownerPaidOpExpenses = 0;
  for (const e of expenses ?? []) {
    if (
      e.disetujui_pada &&
      e.golongan !== "investasi" &&
      e.dibayar_oleh === "pemilik"
    ) {
      ownerPaidOpExpenses += Math.trunc(e.jumlah as number);
    }
  }
  const cashInHand =
    confirmedShareRemits - ownerPaidOpExpenses - reimbursementsPaid;

  const benchMap = new Map<string, number>();
  for (const b of benchmarks ?? []) {
    if (b.wajar_gram) {
      benchMap.set(b.lahan_id as string, Math.trunc(b.wajar_gram as number));
    }
  }

  const plotSummaries = (plots ?? []).map((p) => {
    const id = p.id as string;
    const actualGram = plotMonthGram.get(id) ?? 0;
    const fairGram = benchMap.get(id) ?? 0;
    return {
      id,
      nama: p.nama,
      komoditas: p.komoditas,
      status: p.status,
      realita_bulan_gram: actualGram,
      wajar_bulan_gram: fairGram,
      capaian_persen: calculateAchievementPercent(actualGram, fairGram),
    };
  });

  const pendingRemitItems = [];
  for (const s of remittances ?? []) {
    let buktiUrl: string | null = null;
    if (s.bukti_path) {
      const { data: signed } = await admin.storage
        .from("foto-bukti")
        .createSignedUrl(s.bukti_path as string, 3600);
      buktiUrl = signed?.signedUrl ?? null;
    }
    pendingRemitItems.push({
      id: s.id,
      lahan_id: s.lahan_id,
      jumlah: s.jumlah,
      untuk_pinjaman: s.untuk_pinjaman ?? 0,
      cara: s.cara,
      bukti_url: buktiUrl,
      dibuat_pada: s.dibuat_pada,
    });
  }

  return jsonResponse(
    {
      year,
      month: monthYm,
      plots: plotSummaries,
      totals: {
        ...r9,
        sudah_di_tangan: cashInHand,
        total_karet_gram: totalRubberGram,
        total_sawit_gram: totalPalmGram,
      },
      receipts: receiptItems,
      pending_remittances: pendingRemitItems,
    },
    200,
  );
});
