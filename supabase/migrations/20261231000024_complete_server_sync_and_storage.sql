-- Complete server-side persistence prerequisites:
-- 1. Multi-device registration policy on `public.perangkat` so a second phone
--    signing in with Google OAuth can register its new `kode_hp` while revoked
--    devices remain permanently blocked.
-- 2. Collector INSERT/UPDATE policies on `nota_lahan` and INSERT policy on
--    `buku_kas` (`penggarap_pemilik`) for QR-linked receipts, pending price
--    completion (`ENH-03`), and receipt cancellations/corrections (`UC-13-T4`),
--    still strictly forbidding collector `SELECT` on plot data.
-- 3. Missing client-write RLS policies (`pemberitahuan` INSERT, `nota_luar`
--    UPDATE, `pengecualian_poin` UPDATE, `rekening_pemilik` UPDATE, `garapan`
--    worker stop-request UPDATE with immutable-column guard, `riwayat_perubahan`
--    worker INSERT, `tanggapan_nota` owner INSERT).
-- 4. Private Supabase Storage bucket `foto-bukti` and `storage.objects` RLS.
-- 5. Idempotent PostgreSQL `PUBLICATION powersync` for all 49 synced tables.

-- ── 1. Multi-device registration on `public.perangkat` ──────────────────────

DROP POLICY IF EXISTS perangkat_insert_owner ON public.perangkat;
CREATE POLICY perangkat_insert_owner
  ON public.perangkat
  FOR INSERT
  TO authenticated
  WITH CHECK (
    akun_id = auth.uid()
    AND dikeluarkan_pada IS NULL
    AND length(trim(kode_hp)) > 0
    AND trim(kode_hp) = trim(
      COALESCE(
        current_setting('request.headers', true)::jsonb ->> 'x-kode-hp',
        ''
      )
    )
    AND NOT EXISTS (
      SELECT 1
      FROM public.perangkat p
      WHERE p.akun_id = auth.uid()
        AND p.kode_hp = trim(perangkat.kode_hp)
        AND p.dikeluarkan_pada IS NOT NULL
    )
  );

-- ── 2. Collector QR-linked `nota_lahan` & `buku_kas` (`UC-16`, `ENH-03`) ────
-- Collector / active fresh staff can write `nota_lahan` and `bagian_pemilik`
-- ledger entries linked to their own business `nota`, but NEVER `SELECT` plot
-- history.

DROP POLICY IF EXISTS nota_lahan_insert_from_collector ON public.nota_lahan;
CREATE POLICY nota_lahan_insert_from_collector
  ON public.nota_lahan
  FOR INSERT
  TO authenticated
  WITH CHECK (
    label_sumber = 'dari_pengepul'
    AND nota_id IS NOT NULL
    AND EXISTS (
      SELECT 1
      FROM public.nota n
      WHERE n.id = nota_id
        AND (
          public.adalah_pemilik_bisnis(n.bisnis_id)
          OR (
            public.adalah_petugas_aktif(n.bisnis_id)
            AND public.perangkat_petugas_masih_segar()
          )
        )
    )
    AND public.perangkat_aktif(kode_hp)
    AND public.perangkat_pemanggil_aktif()
  );

DROP POLICY IF EXISTS nota_lahan_update_from_collector ON public.nota_lahan;
CREATE POLICY nota_lahan_update_from_collector
  ON public.nota_lahan
  FOR UPDATE
  TO authenticated
  USING (
    label_sumber = 'dari_pengepul'
    AND nota_id IS NOT NULL
    AND EXISTS (
      SELECT 1
      FROM public.nota n
      WHERE n.id = nota_lahan.nota_id
        AND (
          public.adalah_pemilik_bisnis(n.bisnis_id)
          OR (
            public.adalah_petugas_aktif(n.bisnis_id)
            AND public.perangkat_petugas_masih_segar()
          )
        )
    )
    AND public.perangkat_pemanggil_aktif()
  )
  WITH CHECK (
    label_sumber = 'dari_pengepul'
    AND nota_id IS NOT NULL
    AND EXISTS (
      SELECT 1
      FROM public.nota n
      WHERE n.id = nota_lahan.nota_id
        AND (
          public.adalah_pemilik_bisnis(n.bisnis_id)
          OR (
            public.adalah_petugas_aktif(n.bisnis_id)
            AND public.perangkat_petugas_masih_segar()
          )
        )
    )
    AND public.perangkat_pemanggil_aktif()
  );

DROP POLICY IF EXISTS buku_kas_garden_insert_from_collector ON public.buku_kas;
CREATE POLICY buku_kas_garden_insert_from_collector
  ON public.buku_kas
  FOR INSERT
  TO authenticated
  WITH CHECK (
    buku = 'penggarap_pemilik'
    AND jenis IN ('bagian_pemilik', 'pembalik')
    AND nota_lahan_id IS NOT NULL
    AND EXISTS (
      SELECT 1
      FROM public.nota_lahan nl
      JOIN public.nota n ON n.id = nl.nota_id
      WHERE nl.id = buku_kas.nota_lahan_id
        AND nl.label_sumber = 'dari_pengepul'
        AND (
          public.adalah_pemilik_bisnis(n.bisnis_id)
          OR (
            public.adalah_petugas_aktif(n.bisnis_id)
            AND public.perangkat_petugas_masih_segar()
          )
        )
    )
    AND public.perangkat_aktif(kode_hp)
    AND public.perangkat_pemanggil_aktif()
  );

-- ── 3. Missing client-write RLS policies ────────────────────────────────────

-- `pemberitahuan`: allow active authenticated actor to insert notification rows
-- created during app workflows (kasbon, harvest, remittance, stop request).
DROP POLICY IF EXISTS pemberitahuan_insert_actor ON public.pemberitahuan;
CREATE POLICY pemberitahuan_insert_actor
  ON public.pemberitahuan
  FOR INSERT
  TO authenticated
  WITH CHECK (
    dibuat_oleh = auth.uid()
    AND public.perangkat_aktif(kode_hp)
    AND public.perangkat_pemanggil_aktif()
  );

-- `nota_luar`: allow owner or active worker to update approval timestamp.
DROP POLICY IF EXISTS nota_luar_update_owner_or_worker ON public.nota_luar;
CREATE POLICY nota_luar_update_owner_or_worker
  ON public.nota_luar
  FOR UPDATE
  TO authenticated
  USING (
    (
      public.adalah_pemilik_lahan(lahan_id)
      OR public.penggarap_boleh_akses_pada_tanggal(garapan_id, tanggal::date)
    )
    AND public.perangkat_pemanggil_aktif()
  )
  WITH CHECK (
    (
      public.adalah_pemilik_lahan(lahan_id)
      OR public.penggarap_boleh_akses_pada_tanggal(garapan_id, tanggal::date)
    )
    AND public.perangkat_pemanggil_aktif()
  );

-- `pengecualian_poin`: plot owner accepts/rejects worker exception requests.
DROP POLICY IF EXISTS pengecualian_poin_update_owner ON public.pengecualian_poin;
CREATE POLICY pengecualian_poin_update_owner
  ON public.pengecualian_poin
  FOR UPDATE
  TO authenticated
  USING (
    public.adalah_pemilik_lahan(lahan_id)
    AND public.perangkat_pemanggil_aktif()
  )
  WITH CHECK (
    public.adalah_pemilik_lahan(lahan_id)
    AND public.perangkat_pemanggil_aktif()
  );

-- `rekening_pemilik`: plot owner may update their own bank account details.
DROP POLICY IF EXISTS rekening_pemilik_update_owner_only ON public.rekening_pemilik;
CREATE POLICY rekening_pemilik_update_owner_only
  ON public.rekening_pemilik
  FOR UPDATE
  TO authenticated
  USING (
    public.adalah_pemilik_lahan(lahan_id)
    AND public.perangkat_pemanggil_aktif()
  )
  WITH CHECK (
    public.adalah_pemilik_lahan(lahan_id)
    AND public.perangkat_pemanggil_aktif()
  );

-- `garapan`: worker may update stop-request / settlement progression fields on
-- their own tenancy while immutable tenancy terms remain protected by trigger.
CREATE OR REPLACE FUNCTION public.jaga_kolom_garapan_penggarap()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF auth.role() = 'authenticated'
     AND NOT public.adalah_pemilik_lahan(OLD.lahan_id) THEN
    IF NEW.lahan_id IS DISTINCT FROM OLD.lahan_id
       OR NEW.penggarap_akun_id IS DISTINCT FROM OLD.penggarap_akun_id
       OR NEW.luas_m2 IS DISTINCT FROM OLD.luas_m2
       OR NEW.cara_upah IS DISTINCT FROM OLD.cara_upah
       OR NEW.cara_bayar IS DISTINCT FROM OLD.cara_bayar
       OR NEW.batas_kasbon IS DISTINCT FROM OLD.batas_kasbon
       OR NEW.mulai IS DISTINCT FROM OLD.mulai THEN
      RAISE EXCEPTION 'Penggarap tidak dapat mengubah ketentuan pokok garapan.';
    END IF;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_jaga_kolom_garapan_penggarap ON public.garapan;
CREATE TRIGGER trg_jaga_kolom_garapan_penggarap
  BEFORE UPDATE ON public.garapan
  FOR EACH ROW
  EXECUTE FUNCTION public.jaga_kolom_garapan_penggarap();

DROP POLICY IF EXISTS garapan_update_worker ON public.garapan;
CREATE POLICY garapan_update_worker
  ON public.garapan
  FOR UPDATE
  TO authenticated
  USING (
    penggarap_akun_id = auth.uid()
    AND public.perangkat_pemanggil_aktif()
  )
  WITH CHECK (
    penggarap_akun_id = auth.uid()
    AND public.perangkat_pemanggil_aktif()
  );

-- `riwayat_perubahan`: allow worker to log audit changes on their own plot
-- (owner-only collector phone approval remains guarded by
-- `trg_cek_setuju_nomor_pengepul_pemilik`).
DROP POLICY IF EXISTS riwayat_perubahan_plot_worker_insert ON public.riwayat_perubahan;
CREATE POLICY riwayat_perubahan_plot_worker_insert
  ON public.riwayat_perubahan
  FOR INSERT
  TO authenticated
  WITH CHECK (
    lahan_id IS NOT NULL
    AND dibuat_oleh = auth.uid()
    AND EXISTS (
      SELECT 1
      FROM public.garapan g
      WHERE g.lahan_id = riwayat_perubahan.lahan_id
        AND g.penggarap_akun_id = auth.uid()
    )
    AND public.perangkat_aktif(kode_hp)
    AND public.perangkat_pemanggil_aktif()
  );

-- `tanggapan_nota`: allow business owner to insert a response row for their
-- own business receipt when recorded from the app.
DROP POLICY IF EXISTS tanggapan_nota_insert_owner ON public.tanggapan_nota;
CREATE POLICY tanggapan_nota_insert_owner
  ON public.tanggapan_nota
  FOR INSERT
  TO authenticated
  WITH CHECK (
    public.adalah_pemilik_bisnis(bisnis_id)
    AND public.perangkat_aktif(kode_hp)
    AND public.perangkat_pemanggil_aktif()
  );

-- ── 4. Private Supabase Storage bucket `foto-bukti` & RLS ───────────────────

DO $$
BEGIN
  IF to_regclass('storage.buckets') IS NOT NULL THEN
    INSERT INTO storage.buckets (
      id, name, public, file_size_limit, allowed_mime_types
    ) VALUES (
      'foto-bukti',
      'foto-bukti',
      false,
      5242880,
      ARRAY['image/jpeg', 'image/png', 'image/webp']
    )
    ON CONFLICT (id) DO UPDATE
      SET public = false,
          file_size_limit = EXCLUDED.file_size_limit,
          allowed_mime_types = EXCLUDED.allowed_mime_types;
  END IF;

  IF to_regclass('storage.objects') IS NOT NULL THEN
    DROP POLICY IF EXISTS foto_bukti_insert_authenticated ON storage.objects;
    CREATE POLICY foto_bukti_insert_authenticated
      ON storage.objects
      FOR INSERT
      TO authenticated
      WITH CHECK (
        bucket_id = 'foto-bukti'
        AND (storage.foldername(name))[1] IN (
          'timbangan',
          'panen',
          'nota_luar',
          'nota_lahan',
          'biaya_kebun',
          'kegiatan_kebun',
          'foto_kesepakatan',
          'cek_lapangan',
          'setoran',
          'kasbon',
          'patokan_hasil',
          'aturan_bagi',
          'penyelesaian'
        )
        AND public.perangkat_pemanggil_aktif()
      );

    DROP POLICY IF EXISTS foto_bukti_update_authenticated ON storage.objects;
    CREATE POLICY foto_bukti_update_authenticated
      ON storage.objects
      FOR UPDATE
      TO authenticated
      USING (
        bucket_id = 'foto-bukti'
        AND (storage.foldername(name))[1] IN (
          'timbangan',
          'panen',
          'nota_luar',
          'nota_lahan',
          'biaya_kebun',
          'kegiatan_kebun',
          'foto_kesepakatan',
          'cek_lapangan',
          'setoran',
          'kasbon',
          'patokan_hasil',
          'aturan_bagi',
          'penyelesaian'
        )
        AND public.perangkat_pemanggil_aktif()
      )
      WITH CHECK (
        bucket_id = 'foto-bukti'
        AND public.perangkat_pemanggil_aktif()
      );

    DROP POLICY IF EXISTS foto_bukti_select_authenticated ON storage.objects;
    CREATE POLICY foto_bukti_select_authenticated
      ON storage.objects
      FOR SELECT
      TO authenticated
      USING (
        bucket_id = 'foto-bukti'
        AND public.perangkat_pemanggil_aktif()
      );
  END IF;
END
$$;

-- ── 5. PostgreSQL `PUBLICATION powersync` for all 49 synced tables ──────────

DO $$
DECLARE
  v_table text;
  v_tables text[] := ARRAY[
    'akun',
    'perangkat',
    'bisnis',
    'tempat',
    'kualitas',
    'peran_pengguna',
    'anggota',
    'undangan',
    'harga',
    'aturan_potongan',
    'riwayat_perubahan',
    'pemberitahuan',
    'sesi_timbang',
    'nota',
    'timbangan',
    'potongan_timbangan',
    'tautan_nota',
    'tanggapan_nota',
    'lahan',
    'garapan',
    'aturan_bagi',
    'kode_lahan',
    'nota_luar',
    'nota_lahan',
    'pemeriksaan',
    'panen',
    'panen_nota',
    'patokan_hasil',
    'jadwal_kebun',
    'kegiatan_kebun',
    'biaya_kebun',
    'anggaran_kebun',
    'barang_kebun',
    'acuan_harga',
    'rekening_pemilik',
    'cek_lapangan',
    'kabar_panen',
    'aturan_bonus',
    'pengecualian_poin',
    'poin_bulanan',
    'penyelesaian',
    'buku_kas',
    'kasbon',
    'foto_kesepakatan',
    'setoran',
    'setoran_nota',
    'penjualan',
    'penjualan_sesi',
    'biaya_usaha'
  ];
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_publication WHERE pubname = 'powersync') THEN
    CREATE PUBLICATION powersync;
  END IF;

  FOREACH v_table IN ARRAY v_tables LOOP
    IF NOT EXISTS (
      SELECT 1
      FROM pg_publication_tables
      WHERE pubname = 'powersync'
        AND schemaname = 'public'
        AND tablename = v_table
    ) THEN
      EXECUTE format('ALTER PUBLICATION powersync ADD TABLE public.%I', v_table);
    END IF;
  END LOOP;
END
$$;
