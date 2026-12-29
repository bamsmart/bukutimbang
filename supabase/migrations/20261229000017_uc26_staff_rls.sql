-- UC-26-T1: Row Level Security policies for weighing staff (`petugas`).
--
-- Security guarantees (`docs/usecase/UC-26-petugas-timbang.md`):
-- 1. Staff boundaries are enforced in Postgres RLS, not just hidden in UI.
-- 2. K1: Staff can NEVER INSERT, UPDATE, or DELETE `harga` (read-only so
--    weighing can price receipts). Same for `aturan_potongan`, `bisnis`,
--    `tempat`, `kualitas`, and `peran_pengguna`.
-- 3. Staff can override a weighing deduction (`alasan_diubah IS NOT NULL` on
--    `potongan_timbangan`) ONLY when `bisnis.boleh_ubah_potongan = 1` (UC-07).
-- 4. Revoked staff (row removed from `peran_pengguna`) immediately lose all
--    read/write access when online.
-- 5. K2: Staff device must have connected within the last 7 days
--    (`terakhir_tersambung >= now() - interval '7 days'`) to write weighing
--    records on the server.
-- 6. Staff can NEVER read or write factory sales/profit tables (UC-27).

CREATE OR REPLACE FUNCTION public.adalah_petugas_aktif(p_bisnis_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.peran_pengguna pp
    WHERE pp.bisnis_id = p_bisnis_id
      AND pp.akun_id = auth.uid()
      AND pp.peran = 'petugas'
  );
$$;

CREATE OR REPLACE FUNCTION public.perangkat_petugas_masih_segar()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
AS $$
  SELECT EXISTS (
    SELECT 1
    FROM public.perangkat pr
    WHERE pr.akun_id = auth.uid()
      AND pr.dikeluarkan_pada IS NULL
      AND pr.terakhir_tersambung IS NOT NULL
      AND pr.terakhir_tersambung >= (now() - interval '7 days')
  );
$$;

-- ── Read-only business config tables for active staff ──────────────────────

DROP POLICY IF EXISTS bisnis_select_staff ON public.bisnis;
CREATE POLICY bisnis_select_staff
  ON public.bisnis
  FOR SELECT
  TO authenticated
  USING (
    public.adalah_petugas_aktif(id)
    AND public.perangkat_pemanggil_aktif()
  );

DROP POLICY IF EXISTS tempat_select_staff ON public.tempat;
CREATE POLICY tempat_select_staff
  ON public.tempat
  FOR SELECT
  TO authenticated
  USING (
    public.adalah_petugas_aktif(bisnis_id)
    AND public.perangkat_pemanggil_aktif()
  );

DROP POLICY IF EXISTS kualitas_select_staff ON public.kualitas;
CREATE POLICY kualitas_select_staff
  ON public.kualitas
  FOR SELECT
  TO authenticated
  USING (
    public.adalah_petugas_aktif(bisnis_id)
    AND public.perangkat_pemanggil_aktif()
  );

-- K1: `harga` is strictly SELECT-only for staff. No INSERT/UPDATE/DELETE.
DROP POLICY IF EXISTS harga_select_staff ON public.harga;
CREATE POLICY harga_select_staff
  ON public.harga
  FOR SELECT
  TO authenticated
  USING (
    public.adalah_petugas_aktif(bisnis_id)
    AND public.perangkat_pemanggil_aktif()
  );

-- `aturan_potongan` is strictly SELECT-only for staff.
DROP POLICY IF EXISTS aturan_potongan_select_staff ON public.aturan_potongan;
CREATE POLICY aturan_potongan_select_staff
  ON public.aturan_potongan
  FOR SELECT
  TO authenticated
  USING (
    public.adalah_petugas_aktif(bisnis_id)
    AND public.perangkat_pemanggil_aktif()
  );

-- ── Staff invitations (`undangan` with `jenis = 'petugas'`) ─────────────────
-- Only the business owner can create or inspect staff invitations.
DROP POLICY IF EXISTS undangan_owner_staff_all ON public.undangan;
CREATE POLICY undangan_owner_staff_all
  ON public.undangan
  FOR ALL
  TO authenticated
  USING (
    jenis = 'petugas'
    AND public.adalah_pemilik_bisnis(target_id)
    AND public.perangkat_pemanggil_aktif()
  )
  WITH CHECK (
    jenis = 'petugas'
    AND public.adalah_pemilik_bisnis(target_id)
    AND public.perangkat_aktif(kode_hp)
    AND public.perangkat_pemanggil_aktif()
  );

-- ── `anggota`: staff can read, add, and update members while active ────────
DROP POLICY IF EXISTS anggota_select_staff ON public.anggota;
CREATE POLICY anggota_select_staff
  ON public.anggota
  FOR SELECT
  TO authenticated
  USING (
    public.adalah_petugas_aktif(bisnis_id)
    AND public.perangkat_pemanggil_aktif()
  );

DROP POLICY IF EXISTS anggota_insert_staff ON public.anggota;
CREATE POLICY anggota_insert_staff
  ON public.anggota
  FOR INSERT
  TO authenticated
  WITH CHECK (
    public.adalah_petugas_aktif(bisnis_id)
    AND public.perangkat_aktif(kode_hp)
    AND public.perangkat_pemanggil_aktif()
    AND public.perangkat_petugas_masih_segar()
  );

DROP POLICY IF EXISTS anggota_update_staff ON public.anggota;
CREATE POLICY anggota_update_staff
  ON public.anggota
  FOR UPDATE
  TO authenticated
  USING (
    public.adalah_petugas_aktif(bisnis_id)
    AND public.perangkat_pemanggil_aktif()
  )
  WITH CHECK (
    public.adalah_petugas_aktif(bisnis_id)
    AND public.perangkat_aktif(kode_hp)
    AND public.perangkat_pemanggil_aktif()
    AND public.perangkat_petugas_masih_segar()
  );

-- ── `sesi_timbang`: staff can read, open, and close weighing sessions ──────
DROP POLICY IF EXISTS sesi_timbang_select_staff ON public.sesi_timbang;
CREATE POLICY sesi_timbang_select_staff
  ON public.sesi_timbang
  FOR SELECT
  TO authenticated
  USING (
    public.adalah_petugas_aktif(bisnis_id)
    AND public.perangkat_pemanggil_aktif()
  );

DROP POLICY IF EXISTS sesi_timbang_insert_staff ON public.sesi_timbang;
CREATE POLICY sesi_timbang_insert_staff
  ON public.sesi_timbang
  FOR INSERT
  TO authenticated
  WITH CHECK (
    public.adalah_petugas_aktif(bisnis_id)
    AND public.perangkat_aktif(kode_hp)
    AND public.perangkat_pemanggil_aktif()
    AND public.perangkat_petugas_masih_segar()
  );

DROP POLICY IF EXISTS sesi_timbang_update_staff ON public.sesi_timbang;
CREATE POLICY sesi_timbang_update_staff
  ON public.sesi_timbang
  FOR UPDATE
  TO authenticated
  USING (
    public.adalah_petugas_aktif(bisnis_id)
    AND public.perangkat_pemanggil_aktif()
  )
  WITH CHECK (
    public.adalah_petugas_aktif(bisnis_id)
    AND public.perangkat_aktif(kode_hp)
    AND public.perangkat_pemanggil_aktif()
    AND public.perangkat_petugas_masih_segar()
  );

-- ── `nota`: staff can read, create, update, and delete draft receipts ──────
DROP POLICY IF EXISTS nota_select_staff ON public.nota;
CREATE POLICY nota_select_staff
  ON public.nota
  FOR SELECT
  TO authenticated
  USING (
    public.adalah_petugas_aktif(bisnis_id)
    AND public.perangkat_pemanggil_aktif()
  );

DROP POLICY IF EXISTS nota_insert_staff ON public.nota;
CREATE POLICY nota_insert_staff
  ON public.nota
  FOR INSERT
  TO authenticated
  WITH CHECK (
    public.adalah_petugas_aktif(bisnis_id)
    AND dibuat_oleh = auth.uid()
    AND public.perangkat_aktif(kode_hp)
    AND public.perangkat_pemanggil_aktif()
    AND public.perangkat_petugas_masih_segar()
  );

DROP POLICY IF EXISTS nota_update_staff ON public.nota;
CREATE POLICY nota_update_staff
  ON public.nota
  FOR UPDATE
  TO authenticated
  USING (
    public.adalah_petugas_aktif(bisnis_id)
    AND public.perangkat_pemanggil_aktif()
  )
  WITH CHECK (
    public.adalah_petugas_aktif(bisnis_id)
    AND public.perangkat_aktif(kode_hp)
    AND public.perangkat_pemanggil_aktif()
    AND public.perangkat_petugas_masih_segar()
  );

DROP POLICY IF EXISTS nota_delete_draft_staff ON public.nota;
CREATE POLICY nota_delete_draft_staff
  ON public.nota
  FOR DELETE
  TO authenticated
  USING (
    public.adalah_petugas_aktif(bisnis_id)
    AND status = 'draf'
    AND public.perangkat_pemanggil_aktif()
  );

-- ── `timbangan`: staff can read/write items on receipts in their business ──
DROP POLICY IF EXISTS timbangan_select_staff ON public.timbangan;
CREATE POLICY timbangan_select_staff
  ON public.timbangan
  FOR SELECT
  TO authenticated
  USING (
    public.adalah_petugas_aktif(bisnis_id)
    AND public.perangkat_pemanggil_aktif()
  );

DROP POLICY IF EXISTS timbangan_insert_staff ON public.timbangan;
CREATE POLICY timbangan_insert_staff
  ON public.timbangan
  FOR INSERT
  TO authenticated
  WITH CHECK (
    public.adalah_petugas_aktif(bisnis_id)
    AND public.perangkat_aktif(kode_hp)
    AND public.perangkat_pemanggil_aktif()
    AND public.perangkat_petugas_masih_segar()
  );

DROP POLICY IF EXISTS timbangan_update_staff ON public.timbangan;
CREATE POLICY timbangan_update_staff
  ON public.timbangan
  FOR UPDATE
  TO authenticated
  USING (
    public.adalah_petugas_aktif(bisnis_id)
    AND public.perangkat_pemanggil_aktif()
  )
  WITH CHECK (
    public.adalah_petugas_aktif(bisnis_id)
    AND public.perangkat_aktif(kode_hp)
    AND public.perangkat_pemanggil_aktif()
    AND public.perangkat_petugas_masih_segar()
  );

DROP POLICY IF EXISTS timbangan_delete_draft_staff ON public.timbangan;
CREATE POLICY timbangan_delete_draft_staff
  ON public.timbangan
  FOR DELETE
  TO authenticated
  USING (
    public.adalah_petugas_aktif(bisnis_id)
    AND EXISTS (
      SELECT 1 FROM public.nota n
      WHERE n.id = nota_id AND n.status = 'draf'
    )
    AND public.perangkat_pemanggil_aktif()
  );

-- ── `potongan_timbangan`: staff deduction override enforced by UC-07 flag ──
DROP POLICY IF EXISTS potongan_timbangan_select_staff ON public.potongan_timbangan;
CREATE POLICY potongan_timbangan_select_staff
  ON public.potongan_timbangan
  FOR SELECT
  TO authenticated
  USING (
    public.adalah_petugas_aktif(bisnis_id)
    AND public.perangkat_pemanggil_aktif()
  );

DROP POLICY IF EXISTS potongan_timbangan_insert_staff ON public.potongan_timbangan;
CREATE POLICY potongan_timbangan_insert_staff
  ON public.potongan_timbangan
  FOR INSERT
  TO authenticated
  WITH CHECK (
    public.adalah_petugas_aktif(bisnis_id)
    AND public.perangkat_aktif(kode_hp)
    AND public.perangkat_pemanggil_aktif()
    AND public.perangkat_petugas_masih_segar()
    AND (
      alasan_diubah IS NULL
      OR EXISTS (
        SELECT 1
        FROM public.bisnis b
        WHERE b.id = bisnis_id
          AND b.boleh_ubah_potongan = 1
      )
    )
  );

DROP POLICY IF EXISTS potongan_timbangan_delete_draft_staff ON public.potongan_timbangan;
CREATE POLICY potongan_timbangan_delete_draft_staff
  ON public.potongan_timbangan
  FOR DELETE
  TO authenticated
  USING (
    public.adalah_petugas_aktif(bisnis_id)
    AND EXISTS (
      SELECT 1
      FROM public.timbangan tb
      JOIN public.nota n ON n.id = tb.nota_id
      WHERE tb.id = timbangan_id AND n.status = 'draf'
    )
    AND public.perangkat_pemanggil_aktif()
  );

-- ── `tautan_nota` and `tanggapan_nota` ─────────────────────────────────────
DROP POLICY IF EXISTS tautan_nota_staff_select ON public.tautan_nota;
CREATE POLICY tautan_nota_staff_select
  ON public.tautan_nota
  FOR SELECT
  TO authenticated
  USING (
    public.adalah_petugas_aktif(bisnis_id)
    AND public.perangkat_pemanggil_aktif()
  );

DROP POLICY IF EXISTS tautan_nota_staff_insert ON public.tautan_nota;
CREATE POLICY tautan_nota_staff_insert
  ON public.tautan_nota
  FOR INSERT
  TO authenticated
  WITH CHECK (
    public.adalah_petugas_aktif(bisnis_id)
    AND public.perangkat_aktif(kode_hp)
    AND public.perangkat_pemanggil_aktif()
    AND public.perangkat_petugas_masih_segar()
  );

DROP POLICY IF EXISTS tanggapan_nota_staff_select ON public.tanggapan_nota;
CREATE POLICY tanggapan_nota_staff_select
  ON public.tanggapan_nota
  FOR SELECT
  TO authenticated
  USING (
    public.adalah_petugas_aktif(bisnis_id)
    AND public.perangkat_pemanggil_aktif()
  );

-- ── `buku_kas`: staff can read collector ledger and record `nilai_panen` ───
-- Staff cannot create debts or modify owner-only financial entries.
DROP POLICY IF EXISTS buku_kas_select_staff ON public.buku_kas;
CREATE POLICY buku_kas_select_staff
  ON public.buku_kas
  FOR SELECT
  TO authenticated
  USING (
    buku = 'pengepul_anggota'
    AND bisnis_id IS NOT NULL
    AND public.adalah_petugas_aktif(bisnis_id)
    AND public.perangkat_pemanggil_aktif()
  );

DROP POLICY IF EXISTS buku_kas_insert_nilai_panen_staff ON public.buku_kas;
CREATE POLICY buku_kas_insert_nilai_panen_staff
  ON public.buku_kas
  FOR INSERT
  TO authenticated
  WITH CHECK (
    buku = 'pengepul_anggota'
    AND bisnis_id IS NOT NULL
    AND jenis = 'nilai_panen'
    AND public.adalah_petugas_aktif(bisnis_id)
    AND public.perangkat_aktif(kode_hp)
    AND public.perangkat_pemanggil_aktif()
    AND public.perangkat_petugas_masih_segar()
  );

-- ── `riwayat_perubahan`: staff can log audit rows for their business ───────
DROP POLICY IF EXISTS riwayat_perubahan_staff_insert ON public.riwayat_perubahan;
CREATE POLICY riwayat_perubahan_staff_insert
  ON public.riwayat_perubahan
  FOR INSERT
  TO authenticated
  WITH CHECK (
    bisnis_id IS NOT NULL
    AND public.adalah_petugas_aktif(bisnis_id)
    AND public.perangkat_aktif(kode_hp)
    AND public.perangkat_pemanggil_aktif()
  );
