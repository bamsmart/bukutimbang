-- Security & data-integrity hardening migration
-- Closes:
-- 1. Locked-receipt immutability bypass via `timbangan.nota_id` reassignment.
-- 2. Missing `jaga_potongan_timbangan_nota_terkunci` alignment with `harga_menyusul`.
-- 3. Mutual-approval forgery on `aturan_bagi`, `penyelesaian`, and `kasbon`.
-- 4. Missing RLS policies on `buku_kas` (`penggarap_pemilik`), `setoran`,
--    `setoran_nota`, `patokan_hasil`, `pengecualian_poin`, `aturan_bonus` (SELECT),
--    `nota_lahan` (UPDATE), and `pemeriksaan` (UPDATE).
-- 5. `rekening_pemilik` blocking settling workers (`status = 'penyelesaian'`).
-- 6. `peran_pengguna` allowing staff to delete their own role row.
-- 7. `perangkat` allowing a revoked device to clear its own `dikeluarkan_pada`.
-- 8. Remittance double-credit idempotency index on `buku_kas`.

-- ── 1. Fix locked-receipt immutability bypass on `timbangan` ────────────────
CREATE OR REPLACE FUNCTION public.jaga_timbangan_nota_terkunci()
RETURNS trigger
LANGUAGE plpgsql
AS $$
DECLARE
  v_old_status text;
  v_new_status text;
BEGIN
  IF TG_OP = 'UPDATE' AND OLD.nota_id IS DISTINCT FROM NEW.nota_id THEN
    SELECT status INTO v_old_status FROM public.nota WHERE id = OLD.nota_id;
    SELECT status INTO v_new_status FROM public.nota WHERE id = NEW.nota_id;
    IF v_old_status IS DISTINCT FROM 'draf' OR v_new_status IS DISTINCT FROM 'draf' THEN
      RAISE EXCEPTION 'nota_id pada timbangan tidak boleh dipindahkan dari/ke nota non-draf';
    END IF;
  END IF;

  IF TG_OP IN ('UPDATE', 'DELETE') THEN
    SELECT status INTO v_old_status FROM public.nota WHERE id = OLD.nota_id;
    IF v_old_status IN ('terkunci', 'dibatalkan') THEN
      RAISE EXCEPTION 'timbangan pada nota % tidak boleh diubah atau dihapus', v_old_status;
    END IF;
    IF v_old_status = 'harga_menyusul' THEN
      IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION 'timbangan pada nota harga_menyusul tidak boleh dihapus';
      END IF;
      IF NEW.bruto_gram IS DISTINCT FROM OLD.bruto_gram
         OR NEW.tara_gram IS DISTINCT FROM OLD.tara_gram
         OR NEW.jumlah_karung IS DISTINCT FROM OLD.jumlah_karung
         OR NEW.potongan_gram IS DISTINCT FROM OLD.potongan_gram
         OR NEW.netto_gram IS DISTINCT FROM OLD.netto_gram
         OR NEW.kualitas_id IS DISTINCT FROM OLD.kualitas_id THEN
        RAISE EXCEPTION 'berat dan kualitas timbangan pada nota harga_menyusul tidak boleh diubah';
      END IF;
    END IF;
  END IF;

  IF TG_OP = 'INSERT' THEN
    SELECT status INTO v_new_status FROM public.nota WHERE id = NEW.nota_id;
    IF v_new_status IN ('terkunci', 'dibatalkan', 'harga_menyusul') THEN
      RAISE EXCEPTION 'tidak boleh menambah timbangan ke nota berstatus %', v_new_status;
    END IF;
  END IF;

  IF TG_OP = 'DELETE' THEN
    RETURN OLD;
  END IF;
  RETURN NEW;
END;
$$;

-- Fix `jaga_potongan_timbangan_nota_terkunci` to also guard `harga_menyusul`
-- and prevent moving `potongan_timbangan` between `timbangan` rows.
CREATE OR REPLACE FUNCTION public.jaga_potongan_timbangan_nota_terkunci()
RETURNS trigger
LANGUAGE plpgsql
AS $$
DECLARE
  v_old_status text;
  v_new_status text;
BEGIN
  IF TG_OP IN ('UPDATE', 'DELETE') THEN
    SELECT n.status INTO v_old_status
    FROM public.timbangan t
    JOIN public.nota n ON n.id = t.nota_id
    WHERE t.id = OLD.timbangan_id;

    IF v_old_status IN ('terkunci', 'dibatalkan', 'harga_menyusul') THEN
      RAISE EXCEPTION 'potongan_timbangan pada nota % tidak boleh diubah atau dihapus', v_old_status;
    END IF;
  END IF;

  IF TG_OP IN ('INSERT', 'UPDATE') THEN
    SELECT n.status INTO v_new_status
    FROM public.timbangan t
    JOIN public.nota n ON n.id = t.nota_id
    WHERE t.id = NEW.timbangan_id;

    IF v_new_status IN ('terkunci', 'dibatalkan', 'harga_menyusul') THEN
      RAISE EXCEPTION 'potongan_timbangan pada nota % tidak boleh ditambahkan atau dipindahkan', v_new_status;
    END IF;
  END IF;

  IF TG_OP = 'DELETE' THEN
    RETURN OLD;
  END IF;
  RETURN NEW;
END;
$$;

-- ── 2. Mutual-approval column guards on `aturan_bagi`, `penyelesaian`, `kasbon` ─
CREATE OR REPLACE FUNCTION public.jaga_persetujuan_aturan_bagi()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_is_owner boolean;
  v_is_worker boolean;
BEGIN
  IF auth.role() = 'authenticated' THEN
    v_is_owner := public.adalah_pemilik_lahan(NEW.lahan_id);
    v_is_worker := public.adalah_penggarap_garapan(NEW.garapan_id);

    IF NOT v_is_owner AND v_is_worker THEN
      IF TG_OP = 'INSERT' THEN
        IF NEW.disetujui_pemilik_pada IS NOT NULL THEN
          RAISE EXCEPTION 'Penggarap tidak boleh mengisi persetujuan pemilik lahan';
        END IF;
      ELSIF TG_OP = 'UPDATE' THEN
        IF NEW.disetujui_pemilik_pada IS DISTINCT FROM OLD.disetujui_pemilik_pada
           OR NEW.bagian_pemilik_bp IS DISTINCT FROM OLD.bagian_pemilik_bp
           OR NEW.berlaku_dari IS DISTINCT FROM OLD.berlaku_dari THEN
          RAISE EXCEPTION 'Penggarap tidak boleh mengubah aturan atau persetujuan pemilik lahan';
        END IF;
      END IF;
    END IF;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_jaga_persetujuan_aturan_bagi ON public.aturan_bagi;
CREATE TRIGGER trg_jaga_persetujuan_aturan_bagi
  BEFORE INSERT OR UPDATE ON public.aturan_bagi
  FOR EACH ROW
  EXECUTE FUNCTION public.jaga_persetujuan_aturan_bagi();

-- Restrict `penyelesaian` to SELECT/INSERT/UPDATE (no DELETE) and guard approval columns
DROP POLICY IF EXISTS penyelesaian_write_owner_or_worker ON public.penyelesaian;
CREATE POLICY penyelesaian_insert_owner_or_worker
  ON public.penyelesaian FOR INSERT TO authenticated
  WITH CHECK (
    (
      public.adalah_pemilik_lahan(lahan_id)
      OR public.adalah_penggarap_garapan(garapan_id)
    )
    AND public.perangkat_aktif(kode_hp)
    AND public.perangkat_pemanggil_aktif()
  );

CREATE POLICY penyelesaian_update_owner_or_worker
  ON public.penyelesaian FOR UPDATE TO authenticated
  USING (
    (
      public.adalah_pemilik_lahan(lahan_id)
      OR public.adalah_penggarap_garapan(garapan_id)
    )
    AND public.perangkat_pemanggil_aktif()
  )
  WITH CHECK (
    (
      public.adalah_pemilik_lahan(lahan_id)
      OR public.adalah_penggarap_garapan(garapan_id)
    )
    AND public.perangkat_pemanggil_aktif()
  );

CREATE OR REPLACE FUNCTION public.jaga_persetujuan_penyelesaian()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_is_owner boolean;
  v_is_worker boolean;
BEGIN
  IF auth.role() = 'authenticated' THEN
    v_is_owner := public.adalah_pemilik_lahan(NEW.lahan_id);
    v_is_worker := public.adalah_penggarap_garapan(NEW.garapan_id);

    IF NOT v_is_owner AND v_is_worker THEN
      IF TG_OP = 'INSERT' AND NEW.disetujui_pemilik_pada IS NOT NULL THEN
        RAISE EXCEPTION 'Penggarap tidak boleh mengisi persetujuan pemilik pada penyelesaian';
      ELSIF TG_OP = 'UPDATE' AND (
        NEW.disetujui_pemilik_pada IS DISTINCT FROM OLD.disetujui_pemilik_pada
        OR NEW.dibayar_pemilik IS DISTINCT FROM OLD.dibayar_pemilik
      ) THEN
        RAISE EXCEPTION 'Penggarap tidak boleh mengubah persetujuan atau angka pemilik pada penyelesaian';
      END IF;
    END IF;

    IF v_is_owner AND NOT v_is_worker THEN
      IF TG_OP = 'INSERT' AND NEW.disetujui_penggarap_pada IS NOT NULL THEN
        RAISE EXCEPTION 'Pemilik tidak boleh mengisi persetujuan penggarap pada penyelesaian';
      ELSIF TG_OP = 'UPDATE' AND NEW.disetujui_penggarap_pada IS DISTINCT FROM OLD.disetujui_penggarap_pada THEN
        RAISE EXCEPTION 'Pemilik tidak boleh mengubah persetujuan penggarap pada penyelesaian';
      END IF;
    END IF;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_jaga_persetujuan_penyelesaian ON public.penyelesaian;
CREATE TRIGGER trg_jaga_persetujuan_penyelesaian
  BEFORE INSERT OR UPDATE ON public.penyelesaian
  FOR EACH ROW
  EXECUTE FUNCTION public.jaga_persetujuan_penyelesaian();

-- Harden `jaga_transisi_kasbon` to also fire BEFORE INSERT and restrict `cara_setuju = 'kertas'`
CREATE OR REPLACE FUNCTION public.jaga_transisi_kasbon()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_is_lender boolean := false;
  v_is_borrower boolean := false;
  v_worker_has_account boolean := false;
BEGIN
  IF auth.role() = 'authenticated' THEN
    IF NEW.pihak = 'pemilik_lahan' THEN
      v_is_lender := public.adalah_pemilik_lahan(NEW.lahan_id);
      v_is_borrower := public.adalah_penggarap_garapan(NEW.garapan_id);
      SELECT (g.penggarap_akun_id IS NOT NULL) INTO v_worker_has_account
      FROM public.garapan g
      WHERE g.id = NEW.garapan_id;
    ELSIF NEW.pihak = 'pengepul' THEN
      v_is_lender := public.adalah_pemilik_bisnis(NEW.bisnis_id);
      v_is_borrower := public.adalah_anggota_kasbon(NEW.anggota_id);
      v_worker_has_account := true;
    END IF;

    IF TG_OP = 'INSERT' THEN
      IF v_is_borrower AND NOT v_is_lender AND NEW.status <> 'diajukan' THEN
        RAISE EXCEPTION 'Peminjam hanya boleh mengajukan kasbon berstatus diajukan';
      END IF;
      IF v_is_lender AND NOT v_is_borrower AND NEW.status = 'diterima' THEN
        IF NOT (NEW.pihak = 'pemilik_lahan' AND NEW.cara_setuju = 'kertas' AND NOT COALESCE(v_worker_has_account, true)) THEN
          RAISE EXCEPTION 'Pemberi pinjaman tidak boleh langsung membuat kasbon berstatus diterima';
        END IF;
      END IF;
      RETURN NEW;
    END IF;

    IF NEW.status IN ('disetujui', 'disetujui_sebagian', 'ditolak', 'diserahkan')
       AND OLD.status IS DISTINCT FROM NEW.status
       AND NOT v_is_lender THEN
      RAISE EXCEPTION 'Hanya pemilik lahan/pengepul yang boleh mengubah status kasbon ke %', NEW.status;
    END IF;

    IF NEW.status = 'diterima'
       AND OLD.status IS DISTINCT FROM NEW.status
       AND NOT v_is_borrower THEN
      IF NOT (NEW.pihak = 'pemilik_lahan' AND NEW.cara_setuju = 'kertas' AND NOT COALESCE(v_worker_has_account, true)) THEN
        RAISE EXCEPTION 'Peminjam berakun harus mengonfirmasi penerimaan kasbon sendiri';
      END IF;
    END IF;

    IF NEW.status = 'berselisih'
       AND OLD.status IS DISTINCT FROM NEW.status
       AND NOT v_is_borrower THEN
      RAISE EXCEPTION 'Hanya peminjam yang boleh menandai kasbon belum diterima';
    END IF;
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_jaga_transisi_kasbon ON public.kasbon;
CREATE TRIGGER trg_jaga_transisi_kasbon
  BEFORE INSERT OR UPDATE ON public.kasbon
  FOR EACH ROW
  EXECUTE FUNCTION public.jaga_transisi_kasbon();

-- ── 3. Missing RLS policies for Plantation Mode tables ──────────────────────
-- `buku_kas` (`buku = 'penggarap_pemilik'`)
DROP POLICY IF EXISTS buku_kas_garden_select ON public.buku_kas;
CREATE POLICY buku_kas_garden_select
  ON public.buku_kas FOR SELECT TO authenticated
  USING (
    buku = 'penggarap_pemilik'
    AND (
      public.adalah_pemilik_lahan(lahan_id)
      OR public.adalah_penggarap_garapan(garapan_id)
    )
    AND public.perangkat_pemanggil_aktif()
  );

DROP POLICY IF EXISTS buku_kas_garden_insert ON public.buku_kas;
CREATE POLICY buku_kas_garden_insert
  ON public.buku_kas FOR INSERT TO authenticated
  WITH CHECK (
    buku = 'penggarap_pemilik'
    AND (
      public.adalah_pemilik_lahan(lahan_id)
      OR public.adalah_penggarap_garapan(garapan_id)
    )
    AND public.perangkat_aktif(kode_hp)
    AND public.perangkat_pemanggil_aktif()
  );

-- `setoran` & `setoran_nota`
DROP POLICY IF EXISTS setoran_select_owner_or_worker ON public.setoran;
CREATE POLICY setoran_select_owner_or_worker
  ON public.setoran FOR SELECT TO authenticated
  USING (
    (
      public.adalah_pemilik_lahan(lahan_id)
      OR public.adalah_penggarap_garapan(garapan_id)
    )
    AND public.perangkat_pemanggil_aktif()
  );

DROP POLICY IF EXISTS setoran_insert_owner_or_worker ON public.setoran;
CREATE POLICY setoran_insert_owner_or_worker
  ON public.setoran FOR INSERT TO authenticated
  WITH CHECK (
    (
      public.adalah_pemilik_lahan(lahan_id)
      OR public.adalah_penggarap_garapan(garapan_id)
    )
    AND public.perangkat_aktif(kode_hp)
    AND public.perangkat_pemanggil_aktif()
  );

DROP POLICY IF EXISTS setoran_update_owner_or_worker ON public.setoran;
CREATE POLICY setoran_update_owner_or_worker
  ON public.setoran FOR UPDATE TO authenticated
  USING (
    (
      public.adalah_pemilik_lahan(lahan_id)
      OR public.adalah_penggarap_garapan(garapan_id)
    )
    AND public.perangkat_pemanggil_aktif()
  )
  WITH CHECK (
    (
      public.adalah_pemilik_lahan(lahan_id)
      OR public.adalah_penggarap_garapan(garapan_id)
    )
    AND public.perangkat_pemanggil_aktif()
  );

DROP POLICY IF EXISTS setoran_nota_select_owner_or_worker ON public.setoran_nota;
CREATE POLICY setoran_nota_select_owner_or_worker
  ON public.setoran_nota FOR SELECT TO authenticated
  USING (
    (
      public.adalah_pemilik_lahan(lahan_id)
      OR EXISTS (
        SELECT 1 FROM public.setoran s
        WHERE s.id = setoran_nota.setoran_id
          AND public.adalah_penggarap_garapan(s.garapan_id)
      )
    )
    AND public.perangkat_pemanggil_aktif()
  );

DROP POLICY IF EXISTS setoran_nota_insert_owner_or_worker ON public.setoran_nota;
CREATE POLICY setoran_nota_insert_owner_or_worker
  ON public.setoran_nota FOR INSERT TO authenticated
  WITH CHECK (
    (
      public.adalah_pemilik_lahan(lahan_id)
      OR EXISTS (
        SELECT 1 FROM public.setoran s
        WHERE s.id = setoran_nota.setoran_id
          AND public.adalah_penggarap_garapan(s.garapan_id)
      )
    )
    AND public.perangkat_aktif(kode_hp)
    AND public.perangkat_pemanggil_aktif()
  );

-- `patokan_hasil`
DROP POLICY IF EXISTS patokan_hasil_select_owner_or_worker ON public.patokan_hasil;
CREATE POLICY patokan_hasil_select_owner_or_worker
  ON public.patokan_hasil FOR SELECT TO authenticated
  USING (
    (
      public.adalah_pemilik_lahan(lahan_id)
      OR EXISTS (
        SELECT 1 FROM public.garapan g
        WHERE g.lahan_id = patokan_hasil.lahan_id
          AND g.penggarap_akun_id = auth.uid()
      )
    )
    AND public.perangkat_pemanggil_aktif()
  );

DROP POLICY IF EXISTS patokan_hasil_write_owner ON public.patokan_hasil;
CREATE POLICY patokan_hasil_write_owner
  ON public.patokan_hasil FOR ALL TO authenticated
  USING (
    public.adalah_pemilik_lahan(lahan_id)
    AND public.perangkat_pemanggil_aktif()
  )
  WITH CHECK (
    public.adalah_pemilik_lahan(lahan_id)
    AND public.perangkat_pemanggil_aktif()
  );

-- `pengecualian_poin`
DROP POLICY IF EXISTS pengecualian_poin_select_owner_or_worker ON public.pengecualian_poin;
CREATE POLICY pengecualian_poin_select_owner_or_worker
  ON public.pengecualian_poin FOR SELECT TO authenticated
  USING (
    (
      public.adalah_pemilik_lahan(lahan_id)
      OR public.adalah_penggarap_garapan(garapan_id)
    )
    AND public.perangkat_pemanggil_aktif()
  );

DROP POLICY IF EXISTS pengecualian_poin_insert_owner_or_worker ON public.pengecualian_poin;
CREATE POLICY pengecualian_poin_insert_owner_or_worker
  ON public.pengecualian_poin FOR INSERT TO authenticated
  WITH CHECK (
    (
      public.adalah_pemilik_lahan(lahan_id)
      OR public.adalah_penggarap_garapan(garapan_id)
    )
    AND public.perangkat_aktif(kode_hp)
    AND public.perangkat_pemanggil_aktif()
  );

-- `aturan_bonus` (missing SELECT policy)
DROP POLICY IF EXISTS aturan_bonus_select_owner_or_worker ON public.aturan_bonus;
CREATE POLICY aturan_bonus_select_owner_or_worker
  ON public.aturan_bonus FOR SELECT TO authenticated
  USING (
    (
      public.adalah_pemilik_lahan(lahan_id)
      OR public.adalah_penggarap_garapan(garapan_id)
    )
    AND public.perangkat_pemanggil_aktif()
  );

-- `nota_lahan` & `pemeriksaan` (missing UPDATE policies)
DROP POLICY IF EXISTS nota_lahan_update_owner_or_worker ON public.nota_lahan;
CREATE POLICY nota_lahan_update_owner_or_worker
  ON public.nota_lahan FOR UPDATE TO authenticated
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

DROP POLICY IF EXISTS pemeriksaan_update_owner_or_worker ON public.pemeriksaan;
CREATE POLICY pemeriksaan_update_owner_or_worker
  ON public.pemeriksaan FOR UPDATE TO authenticated
  USING (
    (
      public.adalah_pemilik_lahan(lahan_id)
      OR public.adalah_penggarap_garapan(garapan_id)
    )
    AND public.perangkat_pemanggil_aktif()
  )
  WITH CHECK (
    (
      public.adalah_pemilik_lahan(lahan_id)
      OR public.adalah_penggarap_garapan(garapan_id)
    )
    AND public.perangkat_pemanggil_aktif()
  );

-- ── 4. Allow settling workers to view owner bank details (`rekening_pemilik`) ─
DROP POLICY IF EXISTS rekening_pemilik_select_owner_or_worker ON public.rekening_pemilik;
CREATE POLICY rekening_pemilik_select_owner_or_worker
  ON public.rekening_pemilik FOR SELECT TO authenticated
  USING (
    (
      public.adalah_pemilik_lahan(lahan_id)
      OR EXISTS (
        SELECT 1 FROM public.garapan g
        WHERE g.lahan_id = rekening_pemilik.lahan_id
          AND g.penggarap_akun_id = auth.uid()
          AND g.status IN ('aktif', 'penyelesaian')
      )
    )
    AND public.perangkat_pemanggil_aktif()
  );

-- ── 5. Prevent staff from deleting their own `peran_pengguna` row ───────────
DROP POLICY IF EXISTS peran_pengguna_owner_all ON public.peran_pengguna;
CREATE POLICY peran_pengguna_select_owner_or_self
  ON public.peran_pengguna FOR SELECT TO authenticated
  USING (
    (public.adalah_pemilik_bisnis(bisnis_id) OR akun_id = auth.uid())
    AND public.perangkat_pemanggil_aktif()
  );

CREATE POLICY peran_pengguna_write_owner
  ON public.peran_pengguna FOR ALL TO authenticated
  USING (
    public.adalah_pemilik_bisnis(bisnis_id)
    AND public.perangkat_pemanggil_aktif()
  )
  WITH CHECK (
    public.adalah_pemilik_bisnis(bisnis_id)
    AND public.perangkat_pemanggil_aktif()
  );

-- ── 6. Prevent revoked devices from clearing their own `dikeluarkan_pada` ───
CREATE OR REPLACE FUNCTION public.jaga_perangkat_dikeluarkan()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
  IF OLD.dikeluarkan_pada IS NOT NULL AND NEW.dikeluarkan_pada IS NULL THEN
    RAISE EXCEPTION 'Perangkat yang sudah dikeluarkan tidak dapat diaktifkan kembali';
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_jaga_perangkat_dikeluarkan ON public.perangkat;
CREATE TRIGGER trg_jaga_perangkat_dikeluarkan
  BEFORE UPDATE ON public.perangkat
  FOR EACH ROW
  EXECUTE FUNCTION public.jaga_perangkat_dikeluarkan();

-- ── 7. Idempotency index preventing duplicate remittance credits in `buku_kas` ─
CREATE UNIQUE INDEX IF NOT EXISTS ux_buku_kas_setoran_jenis
  ON public.buku_kas (setoran_id, jenis)
  WHERE setoran_id IS NOT NULL
    AND jenis IN ('setoran_diterima', 'bayar_pinjaman');
