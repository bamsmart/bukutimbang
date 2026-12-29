// UC-21-T5: Daily cron Edge Function that sends:
// 1) Owner pre-approval notifications 14 days before scheduled care tasks
//    (strictly 1 notification per scheduled occurrence, deduped via log_kabar_harian).
// 2) Overdue prompts to workers when a scheduled task passes 7 days without update.
// Skips closed (`berhenti` / `pindah_pemilik`) plots and inactive schedules on
// resting (`istirahat`) plots. Never includes money amounts in push text.

import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';
import { requireServiceAuth } from '../_shared/service_auth.ts';

const OWNER_APPROVAL_LEAD_DAYS = 14;
const OVERDUE_GRACE_DAYS = 7;

function formatYmdUtc(d: Date): string {
  return d.toISOString().slice(0, 10);
}

function addDaysYmd(ymd: string, delta: number): string {
  const [y, m, d] = ymd.split('-').map(Number);
  const dt = new Date(Date.UTC(y, m - 1, d + delta));
  return formatYmdUtc(dt);
}

Deno.serve(async (req: Request) => {
  if (req.method !== 'POST') {
    return new Response(JSON.stringify({ error: 'Method not allowed' }), {
      status: 405,
      headers: { 'Content-Type': 'application/json' },
    });
  }

  const authError = requireServiceAuth(req);
  if (authError) return authError;

  const supabaseUrl = Deno.env.get('SUPABASE_URL')!;
  const serviceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!;
  const supabase = createClient(supabaseUrl, serviceKey);

  const allowTestOverrides = Deno.env.get('ALLOW_TEST_OVERRIDES') === '1';
  const body = await req.json().catch(() => ({}));
  const todayYmd: string =
    allowTestOverrides && typeof body.today_ymd === 'string'
      ? body.today_ymd
      : formatYmdUtc(new Date());
  const approvalTargetYmd = addDaysYmd(todayYmd, OWNER_APPROVAL_LEAD_DAYS);
  const overdueCutoffYmd = addDaysYmd(todayYmd, -OVERDUE_GRACE_DAYS);

  const sentOwnerApprovals: string[] = [];
  const sentOverdueWorker: string[] = [];

  // 1. Pre-approval notification 14 days before jadwal_kebun.tanggal_berikutnya
  const { data: schedules } = await supabase
    .from('jadwal_kebun')
    .select('id, lahan_id, pekerjaan, tanggal_berikutnya, aktif')
    .eq('aktif', 1)
    .eq('tanggal_berikutnya', approvalTargetYmd);

  const schedulePlotIds = Array.from(
    new Set((schedules ?? []).map((s) => s.lahan_id as string).filter(Boolean)),
  );
  const { data: schedulePlots } = schedulePlotIds.length > 0
    ? await supabase
        .from('lahan')
        .select('id, nama, pemilik_akun_id, status')
        .in('id', schedulePlotIds)
    : {
        data: [] as Array<{
          id: string;
          nama: string;
          pemilik_akun_id: string;
          status: string;
        }>,
      };
  const schedulePlotById = new Map(
    (schedulePlots ?? []).map((p) => [p.id as string, p]),
  );

  for (const s of schedules ?? []) {
    const plot = schedulePlotById.get(s.lahan_id as string);
    if (!plot) continue;
    if (plot.status === 'berhenti' || plot.status === 'pindah_pemilik') {
      continue;
    }

    // Deduplicate: strictly ONE approval notification per schedule + date
    const dedupKey = `jadwal_setuju:${s.id}:${s.tanggal_berikutnya}`;
    const { data: existing } = await supabase
      .from('log_kabar_harian')
      .select('kunci')
      .eq('kunci', dedupKey)
      .maybeSingle();
    if (existing) continue;

    const { error: logErr } = await supabase.from('log_kabar_harian').insert({
      kunci: dedupKey,
      dikirim_pada: new Date().toISOString(),
    });
    if (logErr) continue;

    // Ensure a kegiatan_kebun row exists for this occurrence (status per skema-data.md)
    const { data: existingAct } = await supabase
      .from('kegiatan_kebun')
      .select('id')
      .eq('jadwal_id', s.id)
      .eq('rencana', s.tanggal_berikutnya)
      .maybeSingle();

    if (!existingAct) {
      await supabase.from('kegiatan_kebun').insert({
        id: crypto.randomUUID(),
        dibuat_pada: new Date().toISOString(),
        dibuat_oleh: plot.pemilik_akun_id,
        kode_hp: 'server-cron',
        lahan_id: s.lahan_id,
        jadwal_id: s.id,
        pekerjaan: s.pekerjaan,
        rencana: s.tanggal_berikutnya,
        status: 'rencana',
      });
    }

    await supabase.from('pemberitahuan').insert({
      id: crypto.randomUUID(),
      dibuat_pada: new Date().toISOString(),
      dibuat_oleh: plot.pemilik_akun_id,
      kode_hp: 'server-cron',
      akun_id: plot.pemilik_akun_id,
      jenis: 'jadwal_kebun',
      judul: `Setujui jadwal ${s.pekerjaan}`,
      isi: `${s.pekerjaan} di ${plot.nama} dijadwalkan pada ${s.tanggal_berikutnya}. Setujui atau tunda sekarang.`,
      rute: `/garden/calendar?plotId=${plot.id}`,
    });
    sentOwnerApprovals.push(dedupKey);
  }

  // 2. Notify active worker when a task passes 7 days without update
  //    (valid skema-data.md statuses: rencana, disetujui, ditunda; overdue is computed dynamically).
  const { data: overdueTasks } = await supabase
    .from('kegiatan_kebun')
    .select('id, lahan_id, pekerjaan, rencana, status')
    .in('status', ['rencana', 'disetujui', 'ditunda'])
    .lt('rencana', overdueCutoffYmd);

  const overduePlotIds = Array.from(
    new Set((overdueTasks ?? []).map((t) => t.lahan_id as string).filter(Boolean)),
  );
  const { data: overduePlots } = overduePlotIds.length > 0
    ? await supabase
        .from('lahan')
        .select('id, nama, status')
        .in('id', overduePlotIds)
    : { data: [] as Array<{ id: string; nama: string; status: string }> };
  const overduePlotById = new Map(
    (overduePlots ?? []).map((p) => [p.id as string, p]),
  );

  for (const t of overdueTasks ?? []) {
    const plot = overduePlotById.get(t.lahan_id as string);
    if (!plot) continue;
    if (plot.status === 'berhenti' || plot.status === 'pindah_pemilik') {
      continue;
    }

    const { data: tenancies } = await supabase
      .from('garapan')
      .select('penggarap_akun_id')
      .eq('lahan_id', plot.id)
      .eq('status', 'aktif')
      .not('penggarap_akun_id', 'is', null);

    for (const g of tenancies ?? []) {
      const workerId = g.penggarap_akun_id as string;
      const dedupKey = `jadwal_terlambat:${t.id}:${workerId}`;
      const { data: existing } = await supabase
        .from('log_kabar_harian')
        .select('kunci')
        .eq('kunci', dedupKey)
        .maybeSingle();
      if (existing) continue;

      const { error: logErr } = await supabase.from('log_kabar_harian').insert({
        kunci: dedupKey,
        dikirim_pada: new Date().toISOString(),
      });
      if (logErr) continue;

      await supabase.from('pemberitahuan').insert({
        id: crypto.randomUUID(),
        dibuat_pada: new Date().toISOString(),
        dibuat_oleh: workerId,
        kode_hp: 'server-cron',
        akun_id: workerId,
        jenis: 'jadwal_kebun',
        judul: `Jadwal ${t.pekerjaan} terlambat`,
        isi: `${t.pekerjaan} di ${plot.nama} (${t.rencana}) sudah lewat 7 hari. Laporkan selesai atau isi alasannya.`,
        rute: `/garden/calendar?plotId=${plot.id}`,
      });
      sentOverdueWorker.push(dedupKey);
    }
  }

  return new Response(
    JSON.stringify({
      ok: true,
      today_ymd: todayYmd,
      owner_approvals_sent: sentOwnerApprovals.length,
      overdue_worker_sent: sentOverdueWorker.length,
    }),
    { status: 200, headers: { 'Content-Type': 'application/json' } },
  );
});
