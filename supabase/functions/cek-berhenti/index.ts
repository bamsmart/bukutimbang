// UC-24-T7: Daily cron Edge Function for pending stop requests (`Ajukan berhenti`).
// - Sends reminder to the non-responding party on day 3 and day 7 (deduped via log_kabar_harian).
// - Notifies the requesting party on day 14 that they may now unilaterally stop the tenancy
//   (leaving settlement status `belum_sepakat`, K6).
// - Also auto-expires temporary replacement tenancies (`pengganti_sementara`) past their end date.

import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';
import { requireServiceAuth } from '../_shared/service_auth.ts';

function formatYmdUtc(d: Date): string {
  return d.toISOString().slice(0, 10);
}

function diffDays(fromYmd: string, toYmd: string): number {
  const a = Date.parse(`${fromYmd}T00:00:00Z`);
  const b = Date.parse(`${toYmd}T00:00:00Z`);
  return Math.floor((b - a) / 86_400_000);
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

  const supabase = createClient(
    Deno.env.get('SUPABASE_URL')!,
    Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!,
  );

  const allowTestOverrides = Deno.env.get('ALLOW_TEST_OVERRIDES') === '1';
  const body = await req.json().catch(() => ({}));
  const todayYmd: string =
    allowTestOverrides && typeof body.today_ymd === 'string'
      ? body.today_ymd
      : formatYmdUtc(new Date());

  let remindersSent = 0;
  let expiredTempCount = 0;

  // 1. Check unanswered stop requests on active tenancies
  const { data: pendingStops } = await supabase
    .from('garapan')
    .select('id, lahan_id, penggarap_akun_id, diajukan_berhenti_pada, berhenti')
    .eq('status', 'aktif')
    .not('diajukan_berhenti_pada', 'is', null);

  const stopPlotIds = Array.from(
    new Set((pendingStops ?? []).map((g) => g.lahan_id as string).filter(Boolean)),
  );
  const { data: stopPlots } = stopPlotIds.length > 0
    ? await supabase
        .from('lahan')
        .select('id, nama, pemilik_akun_id')
        .in('id', stopPlotIds)
    : { data: [] as Array<{ id: string; nama: string; pemilik_akun_id: string }> };
  const plotById = new Map(
    (stopPlots ?? []).map((p) => [p.id as string, p]),
  );

  for (const g of pendingStops ?? []) {
    const plot = plotById.get(g.lahan_id as string);
    if (!plot) continue;
    const reqDateYmd = (g.diajukan_berhenti_pada as string).slice(0, 10);
    const days = diffDays(reqDateYmd, todayYmd);

    let milestone: 'day3' | 'day7' | 'day14' | null = null;
    if (days >= 14) milestone = 'day14';
    else if (days >= 7) milestone = 'day7';
    else if (days >= 3) milestone = 'day3';

    if (!milestone) continue;

    const dedupKey = `berhenti_cek:${g.id}:${milestone}`;
    const { data: exists } = await supabase
      .from('log_kabar_harian')
      .select('kunci')
      .eq('kunci', dedupKey)
      .maybeSingle();
    if (exists) continue;

    const { error: logErr } = await supabase.from('log_kabar_harian').insert({
      kunci: dedupKey,
      dikirim_pada: new Date().toISOString(),
    });
    if (logErr) continue;

    const targetAccountId =
      milestone === 'day14'
        ? (g.penggarap_akun_id ?? plot.pemilik_akun_id)
        : plot.pemilik_akun_id;

    const title =
      milestone === 'day14'
        ? 'Pengajuan berhenti melewati 14 hari'
        : `Pengingat pengajuan berhenti (hari ke-${milestone === 'day3' ? 3 : 7})`;
    const isi =
      milestone === 'day14'
        ? `Pengajuan berhenti untuk ${plot.nama} belum dijawab selama 14 hari. Garapan kini dapat dihentikan dengan status belum sepakat.`
        : `Pengajuan berhenti untuk ${plot.nama} menunggu jawaban Anda.`;

    await supabase.from('pemberitahuan').insert({
      id: crypto.randomUUID(),
      dibuat_pada: new Date().toISOString(),
      dibuat_oleh: targetAccountId,
      kode_hp: 'server-cron',
      akun_id: targetAccountId,
      jenis: 'berhenti',
      judul: title,
      isi,
      rute: `/garden/tenancy/stop?tenancyId=${g.id}`,
    });
    remindersSent++;
  }

  // 2. Auto-expire temporary replacement tenancies (`pengganti_sementara`) past end date
  const { data: tempTenancies } = await supabase
    .from('garapan')
    .select('id, berhenti')
    .eq('status', 'aktif')
    .eq('cara_berhenti', 'pengganti_sementara')
    .not('berhenti', 'is', null)
    .lt('berhenti', todayYmd);

  for (const t of tempTenancies ?? []) {
    await supabase
      .from('garapan')
      .update({ status: 'selesai', cara_berhenti: 'pengganti_berakhir' })
      .eq('id', t.id);
    await supabase
      .from('kode_lahan')
      .update({ aktif: 0, dimatikan_pada: new Date().toISOString() })
      .eq('garapan_id', t.id)
      .eq('aktif', 1);
    expiredTempCount++;
  }

  return new Response(
    JSON.stringify({
      ok: true,
      today_ymd: todayYmd,
      reminders_sent: remindersSent,
      expired_temp_tenancies: expiredTempCount,
    }),
    { status: 200, headers: { 'Content-Type': 'application/json' } },
  );
});
