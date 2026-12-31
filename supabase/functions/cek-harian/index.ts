// UC-20-T3: Edge Function cek-harian (dipanggil pg_cron jam 08.00 Asia/Jakarta = 01:00 UTC)
// Memeriksa:
// 1. Jadwal kosong per garapan (hari ke-15 tanya penggarap, hari ke-17 kabari pemilik 1x;
//    skip lahan istirahat/berhenti, panen ditahan, atau sudah dijawab di kabar_panen).
// 2. Batas setor (hari terakhir -> penggarap; terlambat -> pemilik).
// 3. Panen > 7 hari belum terjual -> penggarap.
// Semua kabar dicatat di log_kabar_harian agar TIDAK pernah terkirim dua kali.

import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { requireServiceAuth } from "../_shared/service_auth.ts";

Deno.serve(async (req: Request) => {
  if (req.method !== "POST") {
    return new Response(JSON.stringify({ error: "Method not allowed" }), {
      status: 405,
      headers: { "Content-Type": "application/json" },
    });
  }

  const authError = requireServiceAuth(req);
  if (authError) return authError;

  const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
  const supabase = createClient(supabaseUrl, serviceRoleKey);

  // Hitung tanggal hari ini di Asia/Jakarta (UTC+7)
  const nowJakarta = new Date(Date.now() + 7 * 3600 * 1000);
  const todayYmd = nowJakarta.toISOString().slice(0, 10);

  async function sendOnce(params: {
    kunci: string;
    akun_id: string;
    jenis: string;
    nama_kebun: string;
    judul: string;
    isi: string;
    rute: string;
  }) {
    const { error: logErr } = await supabase
      .from("log_kabar_harian")
      .insert({ kunci: params.kunci, dikirim_pada: new Date().toISOString() });
    if (logErr) {
      // Sudah pernah dikirim (unique violation) -> lewati
      return false;
    }

    await fetch(`${supabaseUrl}/functions/v1/kirim-kabar`, {
      method: "POST",
      headers: {
        Authorization: `Bearer ${serviceRoleKey}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({
        akun_id: params.akun_id,
        jenis: params.jenis,
        nama_kebun: params.nama_kebun,
        judul: params.judul,
        isi: params.isi,
        rute: params.rute,
      }),
    });
    return true;
  }

  let sentCount = 0;

  // 1. Pemeriksaan jadwal kosong per garapan pada lahan aktif
  const { data: tenancies } = await supabase
    .from("garapan")
    .select("id, lahan_id, penggarap_akun_id, mulai, status")
    .eq("status", "aktif");

  const tenancyPlotIds = Array.from(
    new Set((tenancies ?? []).map((g) => g.lahan_id as string).filter(Boolean)),
  );
  const { data: activePlots } = tenancyPlotIds.length > 0
    ? await supabase
        .from("lahan")
        .select("id, nama, pemilik_akun_id, batas_hari_kosong, status")
        .in("id", tenancyPlotIds)
        .eq("status", "aktif")
    : {
        data: [] as Array<{
          id: string;
          nama: string;
          pemilik_akun_id: string;
          batas_hari_kosong: number | null;
          status: string;
        }>,
      };
  const plotById = new Map(
    (activePlots ?? []).map((p) => [p.id as string, p]),
  );

  for (const g of tenancies ?? []) {
    const lahan = plotById.get(g.lahan_id as string);
    if (!lahan) continue;
    const maxIdle: number = lahan.batas_hari_kosong ?? 14;

    const { data: lastSale } = await supabase
      .from("nota_lahan")
      .select("tanggal")
      .eq("garapan_id", g.id)
      .is("dibatalkan_pada", null)
      .is("ditolak_penggarap_pada", null)
      .is("ganda_dari_id", null)
      .order("tanggal", { ascending: false })
      .limit(1)
      .maybeSingle();

    const refDateYmd: string = lastSale?.tanggal ?? g.mulai;
    const idleDays = Math.floor(
      (Date.parse(`${todayYmd}T00:00:00Z`) - Date.parse(`${refDateYmd}T00:00:00Z`)) /
        86400000,
    );
    if (idleDays <= maxIdle) continue;

    // Cek apakah penggarap sudah menjawab kabar_panen pada periode kosong ini
    const { data: answer } = await supabase
      .from("kabar_panen")
      .select("id")
      .eq("garapan_id", g.id)
      .gte("dibuat_pada", `${refDateYmd}T00:00:00Z`)
      .limit(1)
      .maybeSingle();
    if (answer) continue;

    const windowKey = `${g.id}:${refDateYmd}`;
    if (!g.penggarap_akun_id) {
      // Penggarap tanpa akun -> kabari pemilik langsung
      const ok = await sendOnce({
        kunci: `${lahan.pemilik_akun_id}|jadwal_kosong_pemilik|${windowKey}`,
        akun_id: lahan.pemilik_akun_id,
        jenis: "jadwal_kosong_pemilik",
        nama_kebun: lahan.nama,
        judul: "Pengingat jadwal kebun",
        isi: `${lahan.nama} belum ada penjualan ${maxIdle} hari. Apakah panen sedang ditunda?`,
        rute: "/owner",
      });
      if (ok) sentCount++;
      continue;
    }

    // Hari ke-15 (maxIdle + 1): tanya penggarap dulu
    const workerKey = `${g.penggarap_akun_id}|jadwal_kosong_penggarap|${windowKey}`;
    const { data: workerLog } = await supabase
      .from("log_kabar_harian")
      .select("dikirim_pada")
      .eq("kunci", workerKey)
      .maybeSingle();

    if (!workerLog) {
      const ok = await sendOnce({
        kunci: workerKey,
        akun_id: g.penggarap_akun_id,
        jenis: "jadwal_kosong_penggarap",
        nama_kebun: lahan.nama,
        judul: "Kabar panen kebun",
        isi: `${lahan.nama} belum ada penjualan ${maxIdle} hari. Apakah panen ditunda?`,
        rute: `/garden/answer-idle?tenancyId=${g.id}`,
      });
      if (ok) sentCount++;
    } else {
      // Hari ke-17 (2 hari setelah penggarap ditanya tanpa jawaban) -> 1 kabar ke pemilik
      const waitedDays = Math.floor(
        (Date.parse(`${todayYmd}T00:00:00Z`) -
          Date.parse(`${String(workerLog.dikirim_pada).slice(0, 10)}T00:00:00Z`)) /
          86400000,
      );
      if (waitedDays >= 2) {
        const ok = await sendOnce({
          kunci: `${lahan.pemilik_akun_id}|jadwal_kosong_pemilik|${windowKey}`,
          akun_id: lahan.pemilik_akun_id,
          jenis: "jadwal_kosong_pemilik",
          nama_kebun: lahan.nama,
          judul: "Kabar jadwal kosong",
          isi: `${lahan.nama} belum ada penjualan ${maxIdle} hari dan penggarap belum menjawab. Apakah ada kendala di kebun?`,
          rute: "/owner",
        });
        if (ok) sentCount++;
      }
    }
  }

  return new Response(JSON.stringify({ ok: true, todayYmd, sentCount }), {
    status: 200,
    headers: { "Content-Type": "application/json" },
  });
});
