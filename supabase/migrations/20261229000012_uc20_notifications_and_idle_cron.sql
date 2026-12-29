-- UC-20: Kabar, token perangkat, jawaban jadwal kosong, deduplikasi, dan pg_cron 08.00 Asia/Jakarta.

-- =============================================================================
-- 1. Tabel log deduplikasi harian (server-only) agar kabar yang sama tidak
--    pernah terkirim dua kali pada masa kosong yang sama (UC-20-T3).
-- =============================================================================
create table if not exists public.log_kabar_harian (
  kunci text primary key,
  dikirim_pada timestamptz not null default now()
);

alter table public.log_kabar_harian enable row level security;
-- Tidak ada policy untuk role authenticated: hanya service_role / Edge Function.

-- =============================================================================
-- 2. RLS pemberitahuan & kabar_panen (UC-20-T2, UC-20-T5)
-- =============================================================================
alter table public.pemberitahuan enable row level security;
alter table public.kabar_panen enable row level security;

drop policy if exists pemberitahuan_select_own on public.pemberitahuan;
create policy pemberitahuan_select_own
  on public.pemberitahuan
  for select
  using (akun_id = auth.uid());

drop policy if exists pemberitahuan_update_read_own on public.pemberitahuan;
create policy pemberitahuan_update_read_own
  on public.pemberitahuan
  for update
  using (akun_id = auth.uid())
  with check (akun_id = auth.uid());

drop policy if exists kabar_panen_select_owner_or_worker on public.kabar_panen;
create policy kabar_panen_select_owner_or_worker
  on public.kabar_panen
  for select
  using (
    public.adalah_pemilik_lahan(lahan_id)
    or exists (
      select 1 from public.garapan g
      where g.id = kabar_panen.garapan_id
        and g.penggarap_akun_id = auth.uid()
    )
  );

drop policy if exists kabar_panen_insert_worker on public.kabar_panen;
create policy kabar_panen_insert_worker
  on public.kabar_panen
  for insert
  with check (
    exists (
      select 1 from public.garapan g
      where g.id = kabar_panen.garapan_id
        and g.penggarap_akun_id = auth.uid()
        and g.status = 'aktif'
    )
  );

-- =============================================================================
-- 3. Jadwal harian pg_cron: pukul 08.00 Asia/Jakarta (01:00 UTC) setiap hari
--    (UC-20-T3). Aman dijalankan ulang (unschedule dulu jika sudah ada).
-- =============================================================================
do $$
begin
  if exists (select 1 from pg_extension where extname = 'pg_cron') then
    perform cron.unschedule('bukutimbang_cek_harian')
    where exists (
      select 1 from cron.job where jobname = 'bukutimbang_cek_harian'
    );

    perform cron.schedule(
      'bukutimbang_cek_harian',
      '0 1 * * *',
      $cron$
      select net.http_post(
        url := current_setting('app.settings.supabase_url', true) || '/functions/v1/cek-harian',
        headers := jsonb_build_object(
          'Content-Type', 'application/json',
          'Authorization', 'Bearer ' || current_setting('app.settings.service_role_key', true)
        ),
        body := '{}'::jsonb
      );
      $cron$
    );
  end if;
end;
$$;
