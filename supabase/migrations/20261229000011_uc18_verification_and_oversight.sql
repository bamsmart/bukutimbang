-- UC-18: Periksa laporan, konfirmasi setoran, rekening pemilik, acuan harga,
-- cek acak, penyelesaian nota ganda, dan pemeriksaan nota ganda antar kebun.

-- =============================================================================
-- 1. Helper: cek apakah auth.uid() adalah pemilik lahan
-- =============================================================================
create or replace function public.adalah_pemilik_lahan(p_lahan_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1
    from public.lahan l
    where l.id = p_lahan_id
      and l.pemilik_akun_id = auth.uid()
  );
$$;

-- =============================================================================
-- 2. Trigger penjaga konfirmasi setoran (UC-18-T5)
--    Penggarap TIDAK boleh mengubah setoran.status menjadi 'diterima' atau
--    mengisi dikonfirmasi_pada. Hanya pemilik lahan yang diizinkan.
-- =============================================================================
create or replace function public.jaga_konfirmasi_setoran()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_pemilik uuid;
begin
  select pemilik_akun_id into v_pemilik
  from public.lahan
  where id = new.lahan_id;

  if new.status = 'diterima' or new.dikonfirmasi_pada is not null then
    if auth.uid() is distinct from v_pemilik then
      raise exception 'Hanya pemilik lahan yang boleh menandai setoran diterima'
        using errcode = '42501';
    end if;
  end if;

  if tg_op = 'UPDATE' and old.status = 'diterima' and new.status <> 'diterima' then
    if auth.uid() is distinct from v_pemilik then
      raise exception 'Hanya pemilik lahan yang boleh membatalkan konfirmasi setoran'
        using errcode = '42501';
    end if;
  end if;

  return new;
end;
$$;

drop trigger if exists trg_jaga_konfirmasi_setoran on public.setoran;
create trigger trg_jaga_konfirmasi_setoran
  before insert or update on public.setoran
  for each row
  execute function public.jaga_konfirmasi_setoran();

-- Penjaga buku_kas: hanya pemilik lahan yang boleh menulis setoran_diterima
create or replace function public.jaga_buku_kas_setoran_diterima()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_pemilik uuid;
begin
  if new.buku = 'penggarap_pemilik' and new.jenis = 'setoran_diterima' then
    select pemilik_akun_id into v_pemilik
    from public.lahan
    where id = new.lahan_id;

    if auth.uid() is distinct from v_pemilik then
      raise exception 'Hanya pemilik lahan yang boleh mencatat setoran_diterima'
        using errcode = '42501';
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists trg_jaga_buku_kas_setoran_diterima on public.buku_kas;
create trigger trg_jaga_buku_kas_setoran_diterima
  before insert on public.buku_kas
  for each row
  execute function public.jaga_buku_kas_setoran_diterima();

-- =============================================================================
-- 3. RLS ketat untuk acuan_harga, cek_lapangan, rekening_pemilik, pemeriksaan
--    (UC-18-T6, UC-18-T9, UC-18-T11)
-- =============================================================================
alter table public.acuan_harga enable row level security;
alter table public.cek_lapangan enable row level security;
alter table public.rekening_pemilik enable row level security;

-- acuan_harga: HANYA pemilik lahan (penggarap tidak punya izin SELECT/INSERT/UPDATE)
drop policy if exists acuan_harga_owner_all on public.acuan_harga;
create policy acuan_harga_owner_all
  on public.acuan_harga
  for all
  using (public.adalah_pemilik_lahan(lahan_id))
  with check (public.adalah_pemilik_lahan(lahan_id));

-- cek_lapangan: HANYA pemilik lahan (penggarap tidak tahu nota mana yang dicek)
drop policy if exists cek_lapangan_owner_all on public.cek_lapangan;
create policy cek_lapangan_owner_all
  on public.cek_lapangan
  for all
  using (public.adalah_pemilik_lahan(lahan_id))
  with check (public.adalah_pemilik_lahan(lahan_id));

-- rekening_pemilik: pemilik boleh SELECT + INSERT (append-only); penggarap hanya SELECT
drop policy if exists rekening_pemilik_select_owner_or_worker on public.rekening_pemilik;
create policy rekening_pemilik_select_owner_or_worker
  on public.rekening_pemilik
  for select
  using (
    public.adalah_pemilik_lahan(lahan_id)
    or exists (
      select 1 from public.garapan g
      where g.lahan_id = rekening_pemilik.lahan_id
        and g.penggarap_akun_id = auth.uid()
        and g.status in ('aktif', 'menunggu_setuju')
    )
  );

drop policy if exists rekening_pemilik_insert_owner_only on public.rekening_pemilik;
create policy rekening_pemilik_insert_owner_only
  on public.rekening_pemilik
  for insert
  with check (public.adalah_pemilik_lahan(lahan_id));

-- pemeriksaan: hanya pemilik yang boleh mengisi penjelasan_ditolak_pada / alasan_ditolak
create or replace function public.jaga_penolakan_penjelasan()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if (new.penjelasan_ditolak_pada is distinct from old.penjelasan_ditolak_pada
      or new.alasan_ditolak is distinct from old.alasan_ditolak)
     and new.penjelasan_ditolak_pada is not null then
    if not public.adalah_pemilik_lahan(new.lahan_id) then
      raise exception 'Hanya pemilik lahan yang boleh menolak penjelasan penggarap'
        using errcode = '42501';
    end if;
  end if;
  return new;
end;
$$;

drop trigger if exists trg_jaga_penolakan_penjelasan on public.pemeriksaan;
create trigger trg_jaga_penolakan_penjelasan
  before update on public.pemeriksaan
  for each row
  execute function public.jaga_penolakan_penjelasan();

-- =============================================================================
-- 4. Pemeriksaan nota ganda antar kebun & penyelesaian ganda di kebun sama
--    (UC-18-T5, UC-18-T8, K4, K5, K8, K10)
--    SECURITY DEFINER agar server dapat mencocokkan lintas kebun TANPA
--    membocorkan nama kebun atau pemilik lain ke pemeriksaan.pesan!
-- =============================================================================
create or replace function public.periksa_nota_ganda_antar_kebun()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_penggarap_akun_id uuid;
  v_kelompok_baru uuid;
  v_sha_baru text;
  v_netto_nota_baru integer;
  v_lain record;
  v_pesan_umum constant text := 'Nota ini mungkin sudah dipakai di catatan lain';
begin
  if new.dibatalkan_pada is not null or new.ditolak_penggarap_pada is not null then
    return new;
  end if;

  select g.penggarap_akun_id into v_penggarap_akun_id
  from public.garapan g
  where g.id = new.garapan_id;

  if new.nota_luar_id is not null then
    select nl.kelompok_nota_id, nl.foto_sha256, coalesce(nl.netto_nota_gram, nl.netto_gram)
    into v_kelompok_baru, v_sha_baru, v_netto_nota_baru
    from public.nota_luar nl
    where nl.id = new.nota_luar_id;
  else
    v_kelompok_baru := null;
    v_sha_baru := null;
    v_netto_nota_baru := new.netto_gram;
  end if;

  -- A. Ganda di kebun yang SAMA (tanggal + netto sama):
  --    Urutan pemenang: dari_pengepul > dibuat_pada paling awal.
  for v_lain in
    select nl.id, nl.label_sumber, nl.dibuat_pada, nl.garapan_id
    from public.nota_lahan nl
    where nl.id <> new.id
      and nl.lahan_id = new.lahan_id
      and nl.tanggal = new.tanggal
      and nl.netto_gram = new.netto_gram
      and nl.dibatalkan_pada is null
      and nl.ditolak_penggarap_pada is null
      and nl.ganda_dari_id is null
  loop
    if new.label_sumber = 'dari_pengepul' and v_lain.label_sumber <> 'dari_pengepul' then
      update public.nota_lahan set ganda_dari_id = new.id where id = v_lain.id;
    elsif v_lain.label_sumber = 'dari_pengepul' and new.label_sumber <> 'dari_pengepul' then
      update public.nota_lahan set ganda_dari_id = v_lain.id where id = new.id;
    elsif v_lain.dibuat_pada <= new.dibuat_pada then
      update public.nota_lahan set ganda_dari_id = v_lain.id where id = new.id;
    else
      update public.nota_lahan set ganda_dari_id = new.id where id = v_lain.id;
    end if;
  end loop;

  -- B. Dugaan ganda ANTAR KEBUN (penggarap yang sama, kebun berbeda,
  --    kelompok_nota_id berbeda): tandai KEDUANYA dengan pesan generik tanpa
  --    membocorkan nama kebun atau pemilik lain (K5, K8).
  if v_penggarap_akun_id is not null then
    for v_lain in
      select nl.id, nl.lahan_id, nl.garapan_id
      from public.nota_lahan nl
      join public.garapan g on g.id = nl.garapan_id
      left join public.nota_luar nlu on nlu.id = nl.nota_luar_id
      where nl.id <> new.id
        and nl.lahan_id <> new.lahan_id
        and g.penggarap_akun_id = v_penggarap_akun_id
        and nl.dibatalkan_pada is null
        and nl.ditolak_penggarap_pada is null
        and (v_kelompok_baru is null or nlu.kelompok_nota_id is distinct from v_kelompok_baru)
        and (
          (
            nl.tanggal = new.tanggal
            and coalesce(nlu.netto_nota_gram, nl.netto_gram) = v_netto_nota_baru
            and nl.harga_per_kg is not distinct from new.harga_per_kg
          )
          or (
            v_sha_baru is not null
            and nlu.foto_sha256 = v_sha_baru
          )
        )
    loop
      -- Tandai catatan baru (tanpa info kebun lain)
      insert into public.pemeriksaan (
        id, dibuat_pada, dibuat_oleh, kode_hp,
        lahan_id, garapan_id, nota_lahan_id, jenis, pesan
      ) values (
        gen_random_uuid(), now(), new.dibuat_oleh, new.kode_hp,
        new.lahan_id, new.garapan_id, new.id, 'nota_ganda_antar_kebun', v_pesan_umum
      );

      -- Tandai catatan lama (tanpa info kebun baru)
      insert into public.pemeriksaan (
        id, dibuat_pada, dibuat_oleh, kode_hp,
        lahan_id, garapan_id, nota_lahan_id, jenis, pesan
      ) values (
        gen_random_uuid(), now(), new.dibuat_oleh, new.kode_hp,
        v_lain.lahan_id, v_lain.garapan_id, v_lain.id, 'nota_ganda_antar_kebun', v_pesan_umum
      );
    end loop;
  end if;

  return new;
end;
$$;

drop trigger if exists trg_periksa_nota_ganda_antar_kebun on public.nota_lahan;
create trigger trg_periksa_nota_ganda_antar_kebun
  after insert on public.nota_lahan
  for each row
  execute function public.periksa_nota_ganda_antar_kebun();
