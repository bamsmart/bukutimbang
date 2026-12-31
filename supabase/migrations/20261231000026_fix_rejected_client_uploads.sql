-- Memperbaiki kiriman sah dari aplikasi yang ditolak atau hilang diam-diam di
-- server. Semua temuan berasal dari pengiriman ulang data aplikasi ke Postgres
-- (`test/supabase/app_uploads_against_postgres_test.dart`).
--
-- Dasar yang dipakai berulang di berkas ini: `INSERT ... ON CONFLICT` dan
-- `UPDATE ... WHERE id = ...` juga memeriksa kebijakan SELECT. Baris yang tidak
-- boleh dibaca pengirimnya ditolak (42501), atau 0 baris berubah tanpa galat.

-- ── 1. UC-01: HP kedua bisa mendaftar, HP yang dikeluarkan tidak ───────────
-- Kebijakan lama memeriksa pengeluaran lewat SELECT biasa. HP yang dikeluarkan
-- tidak bisa membaca barisnya sendiri, jadi pemeriksaan itu selalu lolos.
CREATE OR REPLACE FUNCTION public.kode_hp_pemanggil()
RETURNS text
LANGUAGE sql
STABLE
SET search_path = public
AS $$
  SELECT trim(COALESCE(
    current_setting('request.headers', true)::jsonb ->> 'x-kode-hp', ''
  ));
$$;

CREATE OR REPLACE FUNCTION public.kode_hp_dikeluarkan(p_kode_hp text)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.perangkat p
    WHERE p.akun_id = auth.uid()
      AND p.kode_hp = trim(p_kode_hp)
      AND p.dikeluarkan_pada IS NOT NULL
  );
$$;

DROP POLICY IF EXISTS perangkat_select_owner ON public.perangkat;
CREATE POLICY perangkat_select_owner
  ON public.perangkat FOR SELECT TO authenticated
  USING (
    akun_id = auth.uid()
    AND (
      public.perangkat_pemanggil_aktif()
      OR (
        dikeluarkan_pada IS NULL
        AND kode_hp = public.kode_hp_pemanggil()
        AND NOT public.kode_hp_dikeluarkan(kode_hp)
      )
    )
  );

DROP POLICY IF EXISTS perangkat_insert_owner ON public.perangkat;
CREATE POLICY perangkat_insert_owner
  ON public.perangkat FOR INSERT TO authenticated
  WITH CHECK (
    akun_id = auth.uid()
    AND dikeluarkan_pada IS NULL
    AND length(trim(kode_hp)) > 0
    AND trim(kode_hp) = public.kode_hp_pemanggil()
    AND NOT public.kode_hp_dikeluarkan(kode_hp)
  );

-- ── 2. UC-26: HP yang sedang tersambung ditandai sebelum mengirim ───────────
-- Tanpa ini `terakhir_tersambung` hanya terisi saat masuk, sehingga semua
-- kiriman petugas ditolak 7 hari kemudian walau HP-nya selalu tersambung.
-- Mengembalikan jam server untuk memeriksa jam HP (UC-02), atau NULL bila HP
-- belum terdaftar atau sudah dikeluarkan.
CREATE OR REPLACE FUNCTION public.tandai_perangkat_tersambung()
RETURNS timestamptz
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  UPDATE public.perangkat
  SET terakhir_tersambung = now()
  WHERE akun_id = auth.uid()
    AND kode_hp = public.kode_hp_pemanggil()
    AND dikeluarkan_pada IS NULL;
  IF NOT FOUND THEN
    RETURN NULL;
  END IF;
  RETURN now();
END;
$$;

REVOKE ALL ON FUNCTION public.tandai_perangkat_tersambung() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.tandai_perangkat_tersambung() TO authenticated;

-- ── 3. UC-13: alasan boleh diisi tepat saat nota dibatalkan ─────────────────
CREATE OR REPLACE FUNCTION public.jaga_nota_terkunci()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
  IF TG_OP = 'DELETE' THEN
    IF OLD.status <> 'draf' THEN
      RAISE EXCEPTION 'Nota dengan status % tidak boleh dihapus', OLD.status
        USING ERRCODE = 'check_violation';
    END IF;
    RETURN OLD;
  END IF;

  IF OLD.status = 'dibatalkan' THEN
    RAISE EXCEPTION 'Nota dibatalkan tidak boleh diubah'
      USING ERRCODE = 'check_violation';
  END IF;

  IF OLD.status IN ('harga_menyusul', 'terkunci') THEN
    IF NEW.bisnis_id IS DISTINCT FROM OLD.bisnis_id
       OR NEW.sesi_id IS DISTINCT FROM OLD.sesi_id
       OR NEW.anggota_id IS DISTINCT FROM OLD.anggota_id
       OR NEW.nomor IS DISTINCT FROM OLD.nomor
       OR NEW.total_netto_gram IS DISTINCT FROM OLD.total_netto_gram
       OR NEW.penyesuaian IS DISTINCT FROM OLD.penyesuaian
       OR NEW.keterangan_penyesuaian IS DISTINCT FROM OLD.keterangan_penyesuaian
       OR NEW.nota_akar_id IS DISTINCT FROM OLD.nota_akar_id
       OR NEW.mengoreksi_nota_id IS DISTINCT FROM OLD.mengoreksi_nota_id
       OR NEW.pengantar IS DISTINCT FROM OLD.pengantar
       OR (
         NEW.alasan_koreksi IS DISTINCT FROM OLD.alasan_koreksi
         AND NEW.status <> 'dibatalkan'
       ) THEN
      RAISE EXCEPTION 'Nota % tidak boleh diubah; buat nota koreksi', OLD.status
        USING ERRCODE = 'check_violation';
    END IF;
  END IF;

  IF OLD.status = 'harga_menyusul'
     AND NEW.status NOT IN ('harga_menyusul', 'terkunci', 'dibatalkan') THEN
    RAISE EXCEPTION 'Nota harga_menyusul hanya boleh mengubah harga, total nilai, dan status'
      USING ERRCODE = 'check_violation';
  END IF;

  IF OLD.status = 'terkunci'
     AND (
       NEW.status <> 'dibatalkan'
       OR NEW.total_nilai IS DISTINCT FROM OLD.total_nilai
       OR NEW.dikunci_pada IS DISTINCT FROM OLD.dikunci_pada
     ) THEN
    RAISE EXCEPTION 'Nota terkunci tidak boleh diubah; buat nota koreksi'
      USING ERRCODE = 'check_violation';
  END IF;

  RETURN NEW;
END;
$$;

-- ── 4. UC-20: kabar untuk akun lain ─────────────────────────────────────────
-- Pengirim boleh membaca kabar yang ia tulis sendiri, supaya kirimannya tidak
-- ditolak. Aturan sinkron tidak berubah: HP pengirim tetap tidak menerimanya.
DROP POLICY IF EXISTS pemberitahuan_select_pengirim ON public.pemberitahuan;
CREATE POLICY pemberitahuan_select_pengirim
  ON public.pemberitahuan FOR SELECT TO authenticated
  USING (dibuat_oleh = auth.uid() AND public.perangkat_pemanggil_aktif());

-- Sama untuk riwayat perubahan yang ditulis penggarap di lahan garapannya.
DROP POLICY IF EXISTS riwayat_perubahan_select_penulis ON public.riwayat_perubahan;
CREATE POLICY riwayat_perubahan_select_penulis
  ON public.riwayat_perubahan FOR SELECT TO authenticated
  USING (dibuat_oleh = auth.uid() AND public.perangkat_pemanggil_aktif());

-- ── 5. UC-15: kode lahan terbit saat penggarap menyetujui di aplikasi ───────
DROP POLICY IF EXISTS kode_lahan_insert_penggarap ON public.kode_lahan;
CREATE POLICY kode_lahan_insert_penggarap
  ON public.kode_lahan FOR INSERT TO authenticated
  WITH CHECK (
    dibuat_oleh = auth.uid()
    AND aktif = 1
    AND dimatikan_pada IS NULL
    AND EXISTS (
      SELECT 1
      FROM public.garapan g
      WHERE g.id = kode_lahan.garapan_id
        AND g.lahan_id = kode_lahan.lahan_id
        AND g.penggarap_akun_id = auth.uid()
        AND g.status = 'aktif'
    )
    AND public.perangkat_aktif(kode_hp)
    AND public.perangkat_pemanggil_aktif()
  );

-- ── 6. UC-21: tanggal pertama dipilih pemilik, jadi awalnya kosong ──────────
ALTER TABLE public.jadwal_kebun ALTER COLUMN tanggal_berikutnya DROP NOT NULL;

-- ── 7. UC-19: alasan hasil rendah dari penggarap ────────────────────────────
-- Kosong berarti belum dijawab pemilik, 0 berarti ditolak.
ALTER TABLE public.patokan_hasil ALTER COLUMN alasan_diterima DROP NOT NULL;
ALTER TABLE public.patokan_hasil ALTER COLUMN alasan_diterima DROP DEFAULT;

CREATE OR REPLACE FUNCTION public.jaga_alasan_patokan_penggarap()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  IF auth.role() IS DISTINCT FROM 'authenticated'
     OR public.adalah_pemilik_lahan(NEW.lahan_id) THEN
    RETURN NEW;
  END IF;

  IF NEW.alasan_rendah IS NULL OR NEW.alasan_diterima IS NOT NULL THEN
    RAISE EXCEPTION 'Penggarap hanya boleh mengisi alasan hasil rendah'
      USING ERRCODE = 'check_violation';
  END IF;

  IF TG_OP = 'INSERT' THEN
    IF NEW.asal <> 'awal' THEN
      RAISE EXCEPTION 'Patokan hasil hanya boleh diisi pemilik lahan'
        USING ERRCODE = 'check_violation';
    END IF;
  ELSIF NEW.lahan_id IS DISTINCT FROM OLD.lahan_id
     OR NEW.bulan IS DISTINCT FROM OLD.bulan
     OR NEW.wajar_gram IS DISTINCT FROM OLD.wajar_gram
     OR NEW.asal IS DISTINCT FROM OLD.asal
     OR NEW.dibuat_oleh IS DISTINCT FROM OLD.dibuat_oleh
     OR NEW.dibuat_pada IS DISTINCT FROM OLD.dibuat_pada THEN
    RAISE EXCEPTION 'Patokan hasil hanya boleh diubah pemilik lahan'
      USING ERRCODE = 'check_violation';
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_jaga_alasan_patokan_penggarap ON public.patokan_hasil;
CREATE TRIGGER trg_jaga_alasan_patokan_penggarap
  BEFORE INSERT OR UPDATE ON public.patokan_hasil
  FOR EACH ROW
  EXECUTE FUNCTION public.jaga_alasan_patokan_penggarap();

CREATE OR REPLACE FUNCTION public.adalah_penggarap_aktif_lahan(p_lahan_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.garapan g
    WHERE g.lahan_id = p_lahan_id
      AND g.penggarap_akun_id = auth.uid()
      AND g.status = 'aktif'
  );
$$;

DROP POLICY IF EXISTS patokan_hasil_insert_penggarap ON public.patokan_hasil;
CREATE POLICY patokan_hasil_insert_penggarap
  ON public.patokan_hasil FOR INSERT TO authenticated
  WITH CHECK (
    dibuat_oleh = auth.uid()
    AND public.adalah_penggarap_aktif_lahan(lahan_id)
    AND public.perangkat_aktif(kode_hp)
    AND public.perangkat_pemanggil_aktif()
  );

DROP POLICY IF EXISTS patokan_hasil_update_penggarap ON public.patokan_hasil;
CREATE POLICY patokan_hasil_update_penggarap
  ON public.patokan_hasil FOR UPDATE TO authenticated
  USING (
    public.adalah_penggarap_aktif_lahan(lahan_id)
    AND public.perangkat_pemanggil_aktif()
  )
  WITH CHECK (
    public.adalah_penggarap_aktif_lahan(lahan_id)
    AND public.perangkat_pemanggil_aktif()
  );

-- ── 8. UC-16: nota kebun yang dikirim pengepul dari kode lahan ──────────────
-- Pengepul hanya melihat baris yang menempel pada nota bisnisnya sendiri,
-- bukan riwayat lahan. Tanpa ini setiap kiriman dan pembatalannya ditolak.
-- Aturan sinkron tidak berubah.
DROP POLICY IF EXISTS nota_lahan_select_pengirim_pengepul ON public.nota_lahan;
CREATE POLICY nota_lahan_select_pengirim_pengepul
  ON public.nota_lahan FOR SELECT TO authenticated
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
  );

-- Untuk buku kas kebun, pengirim hanya melihat baris yang ia tulis sendiri dari
-- nota bisnisnya, supaya kiriman ulang tidak ditolak.
DROP POLICY IF EXISTS buku_kas_garden_select_pengirim ON public.buku_kas;
CREATE POLICY buku_kas_garden_select_pengirim
  ON public.buku_kas FOR SELECT TO authenticated
  USING (
    buku = 'penggarap_pemilik'
    AND jenis IN ('bagian_pemilik', 'pembalik')
    AND nota_lahan_id IS NOT NULL
    AND dibuat_oleh = auth.uid()
    AND public.perangkat_pemanggil_aktif()
  );

-- ── 9. UC-01: HP yang dikeluarkan tertutup di semua tabel ───────────────────
-- Tabel kebun (`lahan`, `garapan`, `aturan_bagi`, `kode_lahan`, `biaya_kebun`,
-- dan lainnya) tidak memeriksa HP pemanggil, sehingga HP yang sudah dikeluarkan
-- masih bisa membaca dan menulis. Aturan RESTRICTIVE berlaku di atas semua
-- aturan lain. `perangkat` dikecualikan karena HP baru mendaftar lewat sana dan
-- aturannya sudah memeriksa sendiri.
DO $$
DECLARE
  t text;
BEGIN
  FOR t IN
    SELECT c.relname
    FROM pg_class c
    WHERE c.relnamespace = 'public'::regnamespace
      AND c.relkind = 'r'
      AND c.relrowsecurity
      AND c.relname <> 'perangkat'
  LOOP
    EXECUTE format('DROP POLICY IF EXISTS hanya_hp_aktif ON public.%I', t);
    EXECUTE format(
      'CREATE POLICY hanya_hp_aktif ON public.%I AS RESTRICTIVE FOR ALL '
      'TO authenticated USING (public.perangkat_pemanggil_aktif()) '
      'WITH CHECK (public.perangkat_pemanggil_aktif())', t);
  END LOOP;
END;
$$;

-- ── 10. UC-02, UC-24: batas masa garapan untuk aturan sinkron ───────────────
-- Aturan sinkron PowerSync tidak bisa membandingkan tanggal dengan data
-- penggarap. Karena itu server menandai garapan mana yang boleh menerima baris
-- pada tabel tanpa `garapan_id`. Kolom ini hanya milik server: HP tidak pernah
-- mengirimnya, dan nilainya selalu dihitung ulang.
ALTER TABLE public.panen_nota ADD COLUMN IF NOT EXISTS garapan_boleh jsonb NOT NULL DEFAULT '[]';
ALTER TABLE public.setoran_nota ADD COLUMN IF NOT EXISTS garapan_boleh jsonb NOT NULL DEFAULT '[]';
ALTER TABLE public.kegiatan_kebun ADD COLUMN IF NOT EXISTS garapan_boleh jsonb NOT NULL DEFAULT '[]';

CREATE OR REPLACE FUNCTION public.isi_garapan_boleh()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_ids jsonb;
BEGIN
  IF TG_TABLE_NAME = 'panen_nota' THEN
    SELECT jsonb_agg(p.garapan_id) INTO v_ids
    FROM public.panen p WHERE p.id = NEW.panen_id;
  ELSIF TG_TABLE_NAME = 'setoran_nota' THEN
    SELECT jsonb_agg(s.garapan_id) INTO v_ids
    FROM public.setoran s WHERE s.id = NEW.setoran_id;
  ELSE
    SELECT jsonb_agg(g.id ORDER BY g.id) INTO v_ids
    FROM public.garapan g
    WHERE g.lahan_id = NEW.lahan_id
      AND NEW.rencana >= g.mulai
      AND NEW.rencana <= COALESCE(g.berhenti, '9999-12-31');
  END IF;
  NEW.garapan_boleh := COALESCE(v_ids, '[]'::jsonb);
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_isi_garapan_boleh ON public.panen_nota;
CREATE TRIGGER trg_isi_garapan_boleh
  BEFORE INSERT OR UPDATE ON public.panen_nota
  FOR EACH ROW EXECUTE FUNCTION public.isi_garapan_boleh();
DROP TRIGGER IF EXISTS trg_isi_garapan_boleh ON public.setoran_nota;
CREATE TRIGGER trg_isi_garapan_boleh
  BEFORE INSERT OR UPDATE ON public.setoran_nota
  FOR EACH ROW EXECUTE FUNCTION public.isi_garapan_boleh();
DROP TRIGGER IF EXISTS trg_isi_garapan_boleh ON public.kegiatan_kebun;
CREATE TRIGGER trg_isi_garapan_boleh
  BEFORE INSERT OR UPDATE ON public.kegiatan_kebun
  FOR EACH ROW EXECUTE FUNCTION public.isi_garapan_boleh();

-- Masa garapan berubah: hitung ulang pekerjaan kebun di lahan itu.
CREATE OR REPLACE FUNCTION public.hitung_ulang_kegiatan_garapan()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  UPDATE public.kegiatan_kebun SET garapan_boleh = '[]' WHERE lahan_id = NEW.lahan_id;
  RETURN NULL;
END;
$$;

DROP TRIGGER IF EXISTS trg_hitung_ulang_kegiatan_garapan ON public.garapan;
CREATE TRIGGER trg_hitung_ulang_kegiatan_garapan
  AFTER INSERT OR UPDATE OF mulai, berhenti, lahan_id ON public.garapan
  FOR EACH ROW EXECUTE FUNCTION public.hitung_ulang_kegiatan_garapan();

UPDATE public.panen_nota SET garapan_boleh = '[]';
UPDATE public.setoran_nota SET garapan_boleh = '[]';
UPDATE public.kegiatan_kebun SET garapan_boleh = '[]';

-- ── 11. UC-17-T11: foto layar timbangan kebun, tidak wajib ──────────────────
ALTER TABLE public.panen ADD COLUMN IF NOT EXISTS foto_timbangan_path text;

-- ── 12. Foto bukti ──────────────────────────────────────────────────────────
-- Sebelum ini setiap akun bisa membaca dan menimpa foto milik siapa pun. Foto
-- kini mengikuti barisnya: yang boleh membaca baris boleh membuka fotonya, dan
-- hanya pengirim yang boleh mengirim ulang file yang sama.
CREATE OR REPLACE FUNCTION public.boleh_lihat_foto(p_nama text)
RETURNS boolean
LANGUAGE plpgsql
STABLE
SECURITY INVOKER
SET search_path = public
AS $$
DECLARE
  v_folder text := split_part(p_nama, '/', 1);
  v_kolom record;
  v_ada boolean;
BEGIN
  FOR v_kolom IN
    SELECT c.table_name, c.column_name
    FROM information_schema.columns c
    WHERE c.table_schema = 'public'
      AND c.column_name IN (
        'foto_path', 'bukti_path', 'foto_alasan_path', 'foto_persetujuan_path',
        'foto_timbangan_path', 'foto_terima_path'
      )
      AND (
        c.table_name = v_folder
        OR (v_folder = 'nota_luar' AND c.table_name = 'nota_lahan')
      )
  LOOP
    EXECUTE format(
      'SELECT EXISTS (SELECT 1 FROM public.%I WHERE %I = $1)',
      v_kolom.table_name, v_kolom.column_name
    ) INTO v_ada USING p_nama;
    IF v_ada THEN
      RETURN true;
    END IF;
  END LOOP;
  RETURN false;
END;
$$;
REVOKE ALL ON FUNCTION public.boleh_lihat_foto(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.boleh_lihat_foto(text) TO authenticated;

DO $$
BEGIN
  IF to_regclass('storage.objects') IS NOT NULL THEN
    DROP POLICY IF EXISTS foto_bukti_select_authenticated ON storage.objects;
    CREATE POLICY foto_bukti_select_authenticated
      ON storage.objects
      FOR SELECT
      TO authenticated
      USING (
        bucket_id = 'foto-bukti'
        AND public.perangkat_pemanggil_aktif()
        AND (owner_id = auth.uid()::text OR public.boleh_lihat_foto(name))
      );

    DROP POLICY IF EXISTS foto_bukti_update_authenticated ON storage.objects;
    CREATE POLICY foto_bukti_update_authenticated
      ON storage.objects
      FOR UPDATE
      TO authenticated
      USING (
        bucket_id = 'foto-bukti'
        AND owner_id = auth.uid()::text
        AND public.perangkat_pemanggil_aktif()
      )
      WITH CHECK (
        bucket_id = 'foto-bukti'
        AND owner_id = auth.uid()::text
        AND public.perangkat_pemanggil_aktif()
      );
  END IF;
END
$$;

-- Foto nota dikirim atas nama `nota_luar`. Tanpa ini `nota_lahan`, satu-satunya
-- baris yang dibaca pemilik, terus menunjuk ke file di HP penggarap.
CREATE OR REPLACE FUNCTION public.salin_foto_nota_ke_lahan()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  UPDATE public.nota_lahan
  SET foto_path = NEW.foto_path
  WHERE nota_luar_id = NEW.id AND foto_path = OLD.foto_path;
  RETURN NULL;
END;
$$;

DROP TRIGGER IF EXISTS trg_salin_foto_nota_ke_lahan ON public.nota_luar;
CREATE TRIGGER trg_salin_foto_nota_ke_lahan
  AFTER UPDATE OF foto_path ON public.nota_luar
  FOR EACH ROW
  WHEN (NEW.foto_path IS DISTINCT FROM OLD.foto_path)
  EXECUTE FUNCTION public.salin_foto_nota_ke_lahan();
