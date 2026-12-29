-- UC-27-T1 & UC-27-T4: Factory sales (`penjualan`, `penjualan_sesi`,
-- `biaya_usaha`) schema and strict owner-only Row Level Security policies.
--
-- Security guarantees (`docs/usecase/UC-27-jual-ke-pabrik.md`):
-- 1. ONLY `pemilik_bisnis` (`public.adalah_pemilik_bisnis(bisnis_id)`) may
--    SELECT, INSERT, UPDATE, or DELETE rows in `penjualan`, `penjualan_sesi`,
--    and `biaya_usaha`.
-- 2. Staff (`petugas`), members (`anggota`), plot workers (`penggarap`), and
--    plot owners (`pemilik_lahan`) are strictly denied access to profit and
--    factory sale records.

CREATE TABLE public.penjualan (
  id uuid PRIMARY KEY,
  dibuat_pada timestamptz NOT NULL,
  dibuat_oleh uuid NOT NULL,
  kode_hp text NOT NULL,
  diterima_server_pada timestamptz NOT NULL DEFAULT now(),
  bisnis_id uuid NOT NULL,
  pabrik text NOT NULL,
  tanggal text NOT NULL,
  diterima_pabrik_gram bigint NOT NULL CHECK (diterima_pabrik_gram > 0),
  harga_jual_per_kg bigint NOT NULL CHECK (harga_jual_per_kg > 0),
  nilai_jual bigint NOT NULL CHECK (nilai_jual >= 0),
  catatan text
);
ALTER TABLE public.penjualan ENABLE ROW LEVEL SECURITY;

CREATE TABLE public.penjualan_sesi (
  id uuid PRIMARY KEY,
  dibuat_pada timestamptz NOT NULL,
  dibuat_oleh uuid NOT NULL,
  kode_hp text NOT NULL,
  diterima_server_pada timestamptz NOT NULL DEFAULT now(),
  bisnis_id uuid NOT NULL,
  penjualan_id uuid NOT NULL,
  sesi_id uuid NOT NULL,
  gram_dijual bigint NOT NULL CHECK (gram_dijual > 0)
);
ALTER TABLE public.penjualan_sesi ENABLE ROW LEVEL SECURITY;

CREATE TABLE public.biaya_usaha (
  id uuid PRIMARY KEY,
  dibuat_pada timestamptz NOT NULL,
  dibuat_oleh uuid NOT NULL,
  kode_hp text NOT NULL,
  diterima_server_pada timestamptz NOT NULL DEFAULT now(),
  bisnis_id uuid NOT NULL,
  penjualan_id uuid,
  jenis text NOT NULL,
  jumlah bigint NOT NULL CHECK (jumlah >= 0),
  tanggal text NOT NULL,
  catatan text
);
ALTER TABLE public.biaya_usaha ENABLE ROW LEVEL SECURITY;

-- ── Strict owner-only RLS policies (staff/members/owners denied) ───────────

CREATE POLICY penjualan_owner_all
  ON public.penjualan
  FOR ALL
  TO authenticated
  USING (
    public.adalah_pemilik_bisnis(bisnis_id)
    AND public.perangkat_pemanggil_aktif()
  )
  WITH CHECK (
    public.adalah_pemilik_bisnis(bisnis_id)
    AND public.perangkat_aktif(kode_hp)
    AND public.perangkat_pemanggil_aktif()
  );

CREATE POLICY penjualan_sesi_owner_all
  ON public.penjualan_sesi
  FOR ALL
  TO authenticated
  USING (
    public.adalah_pemilik_bisnis(bisnis_id)
    AND public.perangkat_pemanggil_aktif()
  )
  WITH CHECK (
    public.adalah_pemilik_bisnis(bisnis_id)
    AND public.perangkat_aktif(kode_hp)
    AND public.perangkat_pemanggil_aktif()
  );

CREATE POLICY biaya_usaha_owner_all
  ON public.biaya_usaha
  FOR ALL
  TO authenticated
  USING (
    public.adalah_pemilik_bisnis(bisnis_id)
    AND public.perangkat_pemanggil_aktif()
  )
  WITH CHECK (
    public.adalah_pemilik_bisnis(bisnis_id)
    AND public.perangkat_aktif(kode_hp)
    AND public.perangkat_pemanggil_aktif()
  );
