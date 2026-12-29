// UC-25-T2, T3, T4: Edge Function `halaman-anggota`
// Menyediakan data beranda, hasil timbang langsung (draf), riwayat bulanan,
// dan utang untuk anggota yang masuk dengan Google (Supabase Auth JWT).
//
// ATURAN KERAS:
// 1. K1: Hanya mengembalikan data milik `anggota.akun_id = auth.uid()`.
//    Data anggota lain di bisnis yang sama TIDAK PERNAH masuk balasan server.
// 2. K2: Saldo belum dibayar (`SUM(efek_panen)`) dan sisa utang (`SUM(efek_utang)`)
//    dihitung langsung dari `buku_kas` (`buku = 'pengepul_anggota'`), identik
//    dengan aplikasi pengepul.
// 3. Nota draf ditandai `sedang_ditimbang: true` dan `sah: false`.
// 4. Multi-bisnis: dipisahkan per pengepul (`pengepul[]`) dan disertai total
//    gabungan (`ringkasan_total`).
// 5. Offline pengepul: menyertakan `terakhir_diterima_pada` dari server.

import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const CORS_HEADERS = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
  "Content-Type": "application/json",
};

interface KasbonRow {
  id: string;
  pihak: string;
  bisnis_id: string | null;
  anggota_id: string | null;
  jumlah_diminta: number;
  jumlah_disetujui: number | null;
  keperluan: string | null;
  jatuh_tempo: string | null;
  status: string;
  dijawab_pada: string | null;
  alasan_jawaban: string | null;
  diserahkan_pada: string | null;
  diterima_pada: string | null;
  dibuat_pada: string;
  diterima_server_pada: string;
}

function blockedKasbonReason(aktif: boolean, keadaanUtang: string): string | null {
  if (!aktif) {
    return "Keanggotaan sudah tidak aktif.";
  }
  if (keadaanUtang === "dipersoalkan") {
    return "Utang sedang dipersoalkan. Permintaan kasbon baru tidak bisa dikirim sampai utang diselesaikan.";
  }
  if (keadaanUtang === "dibekukan") {
    return "Utang sedang dibekukan. Permintaan kasbon baru tidak bisa dikirim.";
  }
  return null;
}

interface LedgerRow {
  id: string;
  bisnis_id: string;
  anggota_id: string;
  jenis: string;
  jumlah: number;
  efek_panen: number;
  efek_utang: number;
  sumber: string;
  membalik_id: string | null;
  jatuh_tempo: string | null;
  catatan: string | null;
  dibuat_pada: string;
  diterima_server_pada: string;
}

interface ReceiptRow {
  id: string;
  bisnis_id: string;
  anggota_id: string;
  nomor: string;
  status: string;
  total_netto_gram: number;
  penyesuaian: number;
  total_nilai: number | null;
  nota_akar_id: string;
  mengoreksi_nota_id: string | null;
  dibuat_pada: string;
  dikunci_pada: string | null;
  diterima_server_pada: string;
}

interface WeighingRow {
  id: string;
  nota_id: string;
  urutan: number;
  bruto_gram: number;
  tara_gram: number;
  potongan_gram: number;
  netto_gram: number;
  harga_per_kg: number | null;
  nilai: number | null;
  diterima_server_pada: string;
}

export function computeDebtSummary(rows: LedgerRow[]): {
  belum_dibayar: number;
  sisa_utang: number;
  total_utang_pokok: number;
  sudah_dibayar: number;
  jatuh_tempo_terdekat: string | null;
  riwayat_utang: Array<{
    id: string;
    tanggal: string;
    jenis: string;
    jumlah: number;
    efek_utang: number;
    sumber: string;
    jatuh_tempo: string | null;
    catatan: string | null;
    membalik_id: string | null;
    dibalik: boolean;
  }>;
} {
  let belumDibayar = 0;
  let sisaUtang = 0;
  const reversedIds = new Set<string>();

  for (const row of rows) {
    belumDibayar += Number(row.efek_panen || 0);
    sisaUtang += Number(row.efek_utang || 0);
    if (row.membalik_id) {
      reversedIds.add(row.membalik_id);
    }
  }

  let totalUtangPokok = 0;
  let sudahDibayar = 0;
  const dueDates: string[] = [];
  const riwayatUtang: Array<{
    id: string;
    tanggal: string;
    jenis: string;
    jumlah: number;
    efek_utang: number;
    sumber: string;
    jatuh_tempo: string | null;
    catatan: string | null;
    membalik_id: string | null;
    dibalik: boolean;
  }> = [];

  for (const row of rows) {
    const efekUtang = Number(row.efek_utang || 0);
    const isReversal = row.jenis === "pembalik";
    const isReversed = reversedIds.has(row.id);

    if (efekUtang !== 0) {
      if (!isReversal && !isReversed) {
        if (efekUtang > 0) {
          totalUtangPokok += efekUtang;
          if (row.jatuh_tempo) {
            dueDates.push(row.jatuh_tempo);
          }
        } else {
          sudahDibayar += -efekUtang;
        }
      }
      riwayatUtang.push({
        id: row.id,
        tanggal: row.dibuat_pada,
        jenis: row.jenis,
        jumlah: Number(row.jumlah || 0),
        efek_utang: efekUtang,
        sumber: row.sumber,
        jatuh_tempo: row.jatuh_tempo,
        catatan: row.catatan,
        membalik_id: row.membalik_id,
        dibalik: isReversed,
      });
    }
  }

  dueDates.sort();
  const jatuhTempoTerdekat = sisaUtang > 0 && dueDates.length > 0 ? dueDates[0] : null;

  riwayatUtang.sort((a, b) => b.tanggal.localeCompare(a.tanggal));

  return {
    belum_dibayar: belumDibayar,
    sisa_utang: sisaUtang,
    total_utang_pokok: totalUtangPokok,
    sudah_dibayar: sudahDibayar,
    jatuh_tempo_terdekat: jatuhTempoTerdekat,
    riwayat_utang: riwayatUtang,
  };
}

function maxTimestamp(timestamps: Array<string | null | undefined>): string | null {
  let latest: string | null = null;
  for (const ts of timestamps) {
    if (!ts) continue;
    if (!latest || ts > latest) latest = ts;
  }
  return latest;
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response(null, { status: 204, headers: CORS_HEADERS });
  }
  if (req.method !== "GET" && req.method !== "POST") {
    return new Response(JSON.stringify({ error: "Method not allowed" }), {
      status: 405,
      headers: CORS_HEADERS,
    });
  }

  try {
    // UC-34 K3: Strictly require Google sign-in JWT for both GET and POST.
    // Anonymous receipt links (`baca-nota`) can NEVER submit kasbon requests.
    const authHeader = req.headers.get("Authorization") ?? "";
    const jwt = authHeader.replace(/^Bearer\s+/i, "").trim();
    if (!jwt) {
      return new Response(JSON.stringify({ error: "Harus masuk dengan Google lebih dulu." }), {
        status: 401,
        headers: CORS_HEADERS,
      });
    }

    const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
    const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
    const supabase = createClient(supabaseUrl, serviceRoleKey);

    const { data: authData, error: authErr } = await supabase.auth.getUser(jwt);
    if (authErr || !authData?.user) {
      return new Response(JSON.stringify({ error: "Sesi masuk tidak sah atau kedaluwarsa." }), {
        status: 401,
        headers: CORS_HEADERS,
      });
    }

    const userId = authData.user.id;

    // -----------------------------------------------------------------------
    // UC-34 POST actions: ajukan_kasbon | terima_kasbon | sanggah_kasbon
    // -----------------------------------------------------------------------
    if (req.method === "POST") {
      const body = await req.json().catch(() => null);
      if (!body || typeof body !== "object") {
        return new Response(JSON.stringify({ error: "Permintaan tidak valid." }), {
          status: 400,
          headers: CORS_HEADERS,
        });
      }

      const action = String(body.action || "");
      const nowIso = new Date().toISOString();

      if (action === "ajukan_kasbon") {
        const anggotaId = String(body.anggota_id || "").trim();
        const jumlahDiminta = Math.trunc(Number(body.jumlah_diminta || 0));
        const keperluan = String(body.keperluan || "").trim();
        const jatuhTempo = body.jatuh_tempo ? String(body.jatuh_tempo).trim() : null;

        if (!anggotaId || jumlahDiminta <= 0 || !keperluan) {
          return new Response(
            JSON.stringify({ error: "Pengepul, jumlah kasbon, dan keperluan wajib diisi." }),
            { status: 400, headers: CORS_HEADERS },
          );
        }

        const { data: member, error: mErr } = await supabase
          .from("anggota")
          .select("id, bisnis_id, akun_id, aktif, keadaan_utang")
          .eq("id", anggotaId)
          .eq("akun_id", userId)
          .maybeSingle();

        if (mErr || !member) {
          return new Response(
            JSON.stringify({ error: "Data keanggotaan tidak ditemukan." }),
            { status: 403, headers: CORS_HEADERS },
          );
        }

        // UC-34 K2: Block new kasbon when debt is `dipersoalkan` or `dibekukan`.
        const blockReason = blockedKasbonReason(
          Boolean(member.aktif),
          String(member.keadaan_utang || "normal"),
        );
        if (blockReason) {
          return new Response(
            JSON.stringify({
              error: blockReason,
              keadaan_utang: member.keadaan_utang,
            }),
            { status: 400, headers: CORS_HEADERS },
          );
        }

        const kasbonId = crypto.randomUUID();
        const { data: inserted, error: insErr } = await supabase
          .from("kasbon")
          .insert({
            id: kasbonId,
            dibuat_pada: nowIso,
            dibuat_oleh: userId,
            kode_hp: "web-anggota",
            pihak: "pengepul",
            bisnis_id: member.bisnis_id,
            anggota_id: member.id,
            diajukan_oleh: "peminjam",
            saldo_awal: 0,
            jumlah_diminta: jumlahDiminta,
            keperluan,
            jatuh_tempo: jatuhTempo || null,
            status: "diajukan",
            cara_setuju: "aplikasi",
          })
          .select("*")
          .single();

        if (insErr) {
          return new Response(JSON.stringify({ error: insErr.message }), {
            status: 400,
            headers: CORS_HEADERS,
          });
        }

        // Lock-screen safe notification to business owner (NO Rupiah amount).
        const { data: bisnis } = await supabase
          .from("bisnis")
          .select("pemilik_akun_id")
          .eq("id", member.bisnis_id)
          .maybeSingle();

        if (bisnis?.pemilik_akun_id) {
          await supabase.from("pemberitahuan").insert({
            id: crypto.randomUUID(),
            dibuat_pada: nowIso,
            dibuat_oleh: userId,
            kode_hp: "web-anggota",
            akun_id: bisnis.pemilik_akun_id,
            jenis: "kasbon_anggota_diajukan",
            judul: "Permintaan kasbon anggota",
            isi: "Ada permintaan kasbon baru dari anggota. Ketuk untuk memeriksa.",
            rute: `/collector/kasbon/${member.bisnis_id}`,
          });
        }

        return new Response(JSON.stringify({ kasbon: inserted }), {
          status: 201,
          headers: CORS_HEADERS,
        });
      }

      if (action === "terima_kasbon") {
        const kasbonId = String(body.kasbon_id || "").trim();
        if (!kasbonId) {
          return new Response(JSON.stringify({ error: "kasbon_id wajib diisi." }), {
            status: 400,
            headers: CORS_HEADERS,
          });
        }

        const { data: kasbon, error: kErr } = await supabase
          .from("kasbon")
          .select("*")
          .eq("id", kasbonId)
          .eq("pihak", "pengepul")
          .maybeSingle();

        if (kErr || !kasbon) {
          return new Response(JSON.stringify({ error: "Kasbon tidak ditemukan." }), {
            status: 404,
            headers: CORS_HEADERS,
          });
        }

        const { data: member } = await supabase
          .from("anggota")
          .select("id")
          .eq("id", kasbon.anggota_id)
          .eq("akun_id", userId)
          .maybeSingle();

        if (!member) {
          return new Response(JSON.stringify({ error: "Tidak berhak mengubah kasbon ini." }), {
            status: 403,
            headers: CORS_HEADERS,
          });
        }

        if (kasbon.status !== "diserahkan" && kasbon.status !== "berselisih") {
          return new Response(
            JSON.stringify({ error: "Kasbon belum berstatus sudah diserahkan." }),
            { status: 409, headers: CORS_HEADERS },
          );
        }

        const approvedAmount = Math.trunc(
          Number(kasbon.jumlah_disetujui ?? kasbon.jumlah_diminta),
        );

        const { data: updated, error: updErr } = await supabase
          .from("kasbon")
          .update({
            status: "diterima",
            diterima_pada: nowIso,
          })
          .eq("id", kasbonId)
          .in("status", ["diserahkan", "berselisih"])
          .select("*")
          .maybeSingle();

        if (updErr || !updated) {
          return new Response(
            JSON.stringify({ error: updErr?.message || "Status kasbon sudah berubah." }),
            { status: 409, headers: CORS_HEADERS },
          );
        }

        // UC-34 K1: Record `utang_baru` in `buku_kas` ONLY once member confirms receipt.
        const { data: existingLedger } = await supabase
          .from("buku_kas")
          .select("id")
          .eq("kasbon_id", kasbonId)
          .eq("jenis", "utang_baru")
          .maybeSingle();

        if (!existingLedger) {
          const { error: ledErr } = await supabase.from("buku_kas").insert({
            id: crypto.randomUUID(),
            dibuat_pada: nowIso,
            dibuat_oleh: userId,
            kode_hp: "web-anggota",
            buku: "pengepul_anggota",
            bisnis_id: kasbon.bisnis_id,
            anggota_id: kasbon.anggota_id,
            jenis: "utang_baru",
            jumlah: approvedAmount,
            efek_panen: 0,
            efek_utang: approvedAmount,
            sumber: "tunai",
            kasbon_id: kasbonId,
            jatuh_tempo: kasbon.jatuh_tempo,
            catatan: kasbon.keperluan,
          });
          if (ledErr) {
            return new Response(JSON.stringify({ error: ledErr.message }), {
              status: 500,
              headers: CORS_HEADERS,
            });
          }
        }

        return new Response(
          JSON.stringify({ kasbon: updated, jumlah_dicatat: approvedAmount }),
          { status: 200, headers: CORS_HEADERS },
        );
      }

      if (action === "sanggah_kasbon") {
        const kasbonId = String(body.kasbon_id || "").trim();
        const alasan = String(body.alasan || "").trim();
        if (!kasbonId || !alasan) {
          return new Response(
            JSON.stringify({ error: "kasbon_id dan keterangan wajib diisi." }),
            { status: 400, headers: CORS_HEADERS },
          );
        }

        const { data: kasbon } = await supabase
          .from("kasbon")
          .select("id, anggota_id, status")
          .eq("id", kasbonId)
          .eq("pihak", "pengepul")
          .maybeSingle();

        if (!kasbon) {
          return new Response(JSON.stringify({ error: "Kasbon tidak ditemukan." }), {
            status: 404,
            headers: CORS_HEADERS,
          });
        }

        const { data: member } = await supabase
          .from("anggota")
          .select("id")
          .eq("id", kasbon.anggota_id)
          .eq("akun_id", userId)
          .maybeSingle();

        if (!member) {
          return new Response(JSON.stringify({ error: "Tidak berhak mengubah kasbon ini." }), {
            status: 403,
            headers: CORS_HEADERS,
          });
        }

        if (kasbon.status !== "diserahkan") {
          return new Response(
            JSON.stringify({ error: "Hanya kasbon berstatus diserahkan yang bisa disanggah." }),
            { status: 409, headers: CORS_HEADERS },
          );
        }

        const { data: updated, error: updErr } = await supabase
          .from("kasbon")
          .update({
            status: "berselisih",
            alasan_jawaban: alasan,
          })
          .eq("id", kasbonId)
          .eq("status", "diserahkan")
          .select("*")
          .single();

        if (updErr) {
          return new Response(JSON.stringify({ error: updErr.message }), {
            status: 400,
            headers: CORS_HEADERS,
          });
        }

        return new Response(JSON.stringify({ kasbon: updated }), {
          status: 200,
          headers: CORS_HEADERS,
        });
      }

      return new Response(JSON.stringify({ error: "Aksi tidak dikenali." }), {
        status: 400,
        headers: CORS_HEADERS,
      });
    }

    // -----------------------------------------------------------------------
    // GET: Portal summary + live drafts + monthly history + debts + kasbon
    // -----------------------------------------------------------------------
    const url = new URL(req.url);
    const filterBisnisId = url.searchParams.get("bisnis_id");

    // K1: Strictly load only `anggota` rows linked to `userId` (`auth.uid()`).
    let memberQuery = supabase
      .from("anggota")
      .select("id, bisnis_id, nama, julukan, aktif, keadaan_utang, diterima_server_pada")
      .eq("akun_id", userId);

    if (filterBisnisId) {
      memberQuery = memberQuery.eq("bisnis_id", filterBisnisId);
    }

    const { data: members, error: memberErr } = await memberQuery;
    if (memberErr) {
      return new Response(JSON.stringify({ error: memberErr.message }), {
        status: 500,
        headers: CORS_HEADERS,
      });
    }

    if (!members || members.length === 0) {
      return new Response(
        JSON.stringify({
          akun_id: userId,
          ringkasan_total: {
            jumlah_pengepul: 0,
            belum_dibayar: 0,
            sisa_utang: 0,
            total_utang_pokok: 0,
            sudah_dibayar: 0,
            jatuh_tempo_terdekat: null,
            terakhir_diterima_pada: null,
          },
          pengepul: [],
          riwayat_bulanan_total: [],
        }),
        { status: 200, headers: CORS_HEADERS },
      );
    }

    const memberIds = members.map((m) => m.id);
    const bisnisIds = [...new Set(members.map((m) => m.bisnis_id))];

    const [bisnisRes, notaRes, bukuKasRes, kasbonRes] = await Promise.all([
      supabase.from("bisnis").select("id, nama, komoditas").in("id", bisnisIds),
      supabase
        .from("nota")
        .select(
          "id, bisnis_id, anggota_id, nomor, status, total_netto_gram, penyesuaian, total_nilai, nota_akar_id, mengoreksi_nota_id, dibuat_pada, dikunci_pada, diterima_server_pada",
        )
        .in("anggota_id", memberIds)
        .order("dibuat_pada", { ascending: false }),
      supabase
        .from("buku_kas")
        .select(
          "id, bisnis_id, anggota_id, jenis, jumlah, efek_panen, efek_utang, sumber, membalik_id, jatuh_tempo, catatan, dibuat_pada, diterima_server_pada",
        )
        .eq("buku", "pengepul_anggota")
        .in("anggota_id", memberIds)
        .order("dibuat_pada", { ascending: false }),
      supabase
        .from("kasbon")
        .select(
          "id, pihak, bisnis_id, anggota_id, jumlah_diminta, jumlah_disetujui, keperluan, jatuh_tempo, status, dijawab_pada, alasan_jawaban, diserahkan_pada, diterima_pada, dibuat_pada, diterima_server_pada",
        )
        .eq("pihak", "pengepul")
        .in("anggota_id", memberIds)
        .order("dibuat_pada", { ascending: false }),
    ]);

    const bisnisMap = new Map(
      (bisnisRes.data ?? []).map((b) => [b.id, b]),
    );
    const allReceipts = (notaRes.data ?? []) as ReceiptRow[];
    const allLedger = (bukuKasRes.data ?? []) as LedgerRow[];
    const allKasbon = (kasbonRes.data ?? []) as KasbonRow[];

    const draftIds = allReceipts.filter((n) => n.status === "draf").map((n) => n.id);
    let draftWeighings: WeighingRow[] = [];
    if (draftIds.length > 0) {
      const { data: wData } = await supabase
        .from("timbangan")
        .select(
          "id, nota_id, urutan, bruto_gram, tara_gram, potongan_gram, netto_gram, harga_per_kg, nilai, diterima_server_pada",
        )
        .in("nota_id", draftIds)
        .order("urutan", { ascending: true });
      draftWeighings = (wData ?? []) as WeighingRow[];
    }

    const monthlyTotalMap = new Map<
      string,
      { bulan: string; jumlah_nota: number; total_netto_gram: number; total_nilai: number }
    >();

    const pengepulList = members.map((m) => {
      const b = bisnisMap.get(m.bisnis_id);
      const receipts = allReceipts.filter((n) => n.anggota_id === m.id);
      const ledger = allLedger.filter((l) => l.anggota_id === m.id);
      const kasbonList = allKasbon.filter((k) => k.anggota_id === m.id);
      const debt = computeDebtSummary(ledger);
      const debtState = String(m.keadaan_utang || "normal");
      const alasanBlokir = blockedKasbonReason(Boolean(m.aktif), debtState);

      // Replaced receipts (superseded by correction) should not double-count history.
      const replacedIds = new Set(
        receipts.map((n) => n.mengoreksi_nota_id).filter((id): id is string => Boolean(id)),
      );

      const activeFinalReceipts = receipts.filter(
        (n) =>
          n.status !== "draf" &&
          n.status !== "dibatalkan" &&
          !replacedIds.has(n.id),
      );
      const notaTerakhir = activeFinalReceipts.length > 0 ? activeFinalReceipts[0] : null;

      const sedangDitimbang = receipts
        .filter((n) => n.status === "draf")
        .map((draf) => {
          const items = draftWeighings.filter((w) => w.nota_id === draf.id);
          return {
            ...draf,
            sedang_ditimbang: true,
            sah: false,
            label_status: "Sedang ditimbang (belum sah)",
            timbangan: items,
          };
        });

      const monthlyMap = new Map<
        string,
        { bulan: string; jumlah_nota: number; total_netto_gram: number; total_nilai: number }
      >();

      for (const n of activeFinalReceipts) {
        const bulan = (n.dibuat_pada || "").slice(0, 7);
        if (!bulan) continue;
        const curr = monthlyMap.get(bulan) ?? {
          bulan,
          jumlah_nota: 0,
          total_netto_gram: 0,
          total_nilai: 0,
        };
        curr.jumlah_nota += 1;
        curr.total_netto_gram += Number(n.total_netto_gram || 0);
        curr.total_nilai += Number(n.total_nilai || 0);
        monthlyMap.set(bulan, curr);

        const totalCurr = monthlyTotalMap.get(bulan) ?? {
          bulan,
          jumlah_nota: 0,
          total_netto_gram: 0,
          total_nilai: 0,
        };
        totalCurr.jumlah_nota += 1;
        totalCurr.total_netto_gram += Number(n.total_netto_gram || 0);
        totalCurr.total_nilai += Number(n.total_nilai || 0);
        monthlyTotalMap.set(bulan, totalCurr);
      }

      const riwayatBulanan = Array.from(monthlyMap.values()).sort((a, b) =>
        a.bulan.localeCompare(b.bulan),
      );

      const terakhirDiterimaPada = maxTimestamp([
        m.diterima_server_pada,
        ...receipts.map((n) => n.diterima_server_pada),
        ...ledger.map((l) => l.diterima_server_pada),
        ...kasbonList.map((k) => k.diterima_server_pada),
        ...sedangDitimbang.flatMap((d) => d.timbangan.map((w) => w.diterima_server_pada)),
      ]);

      return {
        anggota_id: m.id,
        bisnis_id: m.bisnis_id,
        nama_bisnis: b?.nama ?? "Pengepul",
        komoditas: b?.komoditas ?? "",
        nama_anggota: m.nama,
        aktif: Boolean(m.aktif),
        keadaan_utang: debtState,
        boleh_ajukan_kasbon: alasanBlokir === null,
        alasan_tidak_boleh_kasbon: alasanBlokir,
        terakhir_diterima_pada: terakhirDiterimaPada,
        nota_terakhir: notaTerakhir,
        sedang_ditimbang: sedangDitimbang,
        belum_dibayar: debt.belum_dibayar,
        sisa_utang: debt.sisa_utang,
        total_utang_pokok: debt.total_utang_pokok,
        sudah_dibayar: debt.sudah_dibayar,
        jatuh_tempo_terdekat: debt.jatuh_tempo_terdekat,
        riwayat_utang: debt.riwayat_utang,
        kasbon: kasbonList,
        riwayat_bulanan: riwayatBulanan,
      };
    });

    const combinedBelumDibayar = pengepulList.reduce((acc, p) => acc + p.belum_dibayar, 0);
    const combinedSisaUtang = pengepulList.reduce((acc, p) => acc + p.sisa_utang, 0);
    const combinedTotalUtangPokok = pengepulList.reduce((acc, p) => acc + p.total_utang_pokok, 0);
    const combinedSudahDibayar = pengepulList.reduce((acc, p) => acc + p.sudah_dibayar, 0);
    const combinedDueDates = pengepulList
      .map((p) => p.jatuh_tempo_terdekat)
      .filter((d): d is string => Boolean(d))
      .sort();

    return new Response(
      JSON.stringify({
        akun_id: userId,
        ringkasan_total: {
          jumlah_pengepul: pengepulList.length,
          belum_dibayar: combinedBelumDibayar,
          sisa_utang: combinedSisaUtang,
          total_utang_pokok: combinedTotalUtangPokok,
          sudah_dibayar: combinedSudahDibayar,
          jatuh_tempo_terdekat: combinedDueDates.length > 0 ? combinedDueDates[0] : null,
          terakhir_diterima_pada: maxTimestamp(pengepulList.map((p) => p.terakhir_diterima_pada)),
        },
        pengepul: pengepulList,
        riwayat_bulanan_total: Array.from(monthlyTotalMap.values()).sort((a, b) =>
          a.bulan.localeCompare(b.bulan),
        ),
      }),
      { status: 200, headers: CORS_HEADERS },
    );
  } catch (err) {
    return new Response(JSON.stringify({ error: String(err) }), {
      status: 500,
      headers: CORS_HEADERS,
    });
  }
});
