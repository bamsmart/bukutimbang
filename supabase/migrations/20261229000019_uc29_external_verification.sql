-- UC-29-T1 & UC-29-T2: External collector receipt verification (`tautan_pembenaran`)
-- and owner-only collector phone approval enforcement.
--
-- Security guarantees (`docs/usecase/UC-29-pembenaran-nota-luar.md`):
-- 1. K2: Plot workers (`penggarap`) NEVER receive, read, or create
--    `tautan_pembenaran` rows (strictly owner-only RLS; never synced to worker
--    devices in PowerSync).
-- 2. Only the plot owner (`public.adalah_pemilik_lahan(lahan_id)`) can approve
--    an external collector phone number (`riwayat_perubahan.kolom = 'nomor_pengepul_disetujui'`).
-- 3. Each verification link has a SHA-256 `token_hash`, 7-day expiry, and
--    single-use `dipakai_pada` timestamp enforced atomically by the Edge Function.

CREATE TABLE public.tautan_pembenaran (
  id uuid PRIMARY KEY,
  dibuat_pada timestamptz NOT NULL DEFAULT now(),
  dibuat_oleh uuid NOT NULL,
  diterima_server_pada timestamptz NOT NULL DEFAULT now(),
  lahan_id uuid NOT NULL,
  nota_lahan_id uuid NOT NULL,
  nomor_wa_pengepul text NOT NULL,
  token_hash text NOT NULL UNIQUE,
  kedaluwarsa_pada timestamptz NOT NULL,
  dipakai_pada timestamptz,
  dimatikan_pada timestamptz,
  jawaban text CHECK (jawaban IS NULL OR jawaban IN ('benar', 'salah')),
  koreksi_netto_gram bigint,
  koreksi_harga_per_kg bigint,
  koreksi_total bigint,
  catatan text
);
ALTER TABLE public.tautan_pembenaran ENABLE ROW LEVEL SECURITY;

-- Strictly owner-only: workers can NEVER read or write verification links (K2).
CREATE POLICY tautan_pembenaran_owner_select
  ON public.tautan_pembenaran
  FOR SELECT
  TO authenticated
  USING (
    public.adalah_pemilik_lahan(lahan_id)
    AND public.perangkat_pemanggil_aktif()
  );

CREATE POLICY tautan_pembenaran_owner_insert
  ON public.tautan_pembenaran
  FOR INSERT
  TO authenticated
  WITH CHECK (
    public.adalah_pemilik_lahan(lahan_id)
    AND dibuat_oleh = auth.uid()
    AND public.perangkat_pemanggil_aktif()
  );

CREATE POLICY tautan_pembenaran_owner_update
  ON public.tautan_pembenaran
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

-- Enforce that only plot owners can insert approved collector phone records in
-- `riwayat_perubahan` (workers cannot self-approve collector numbers).
CREATE OR REPLACE FUNCTION public.cek_setuju_nomor_pengepul_pemilik()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
BEGIN
  IF NEW.kolom = 'nomor_pengepul_disetujui' THEN
    IF NEW.lahan_id IS NULL OR NOT public.adalah_pemilik_lahan(NEW.lahan_id) THEN
      RAISE EXCEPTION 'Hanya pemilik lahan yang boleh menyetujui nomor pengepul.';
    END IF;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_cek_setuju_nomor_pengepul_pemilik ON public.riwayat_perubahan;
CREATE TRIGGER trg_cek_setuju_nomor_pengepul_pemilik
  BEFORE INSERT ON public.riwayat_perubahan
  FOR EACH ROW
  EXECUTE FUNCTION public.cek_setuju_nomor_pengepul_pemilik();
