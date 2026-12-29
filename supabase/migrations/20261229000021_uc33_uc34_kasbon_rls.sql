-- UC-33-T6, UC-33-T7, UC-34-T3: Strict RLS, role-guarded transitions, and
-- append-only agreement photos (`kasbon` & `foto_kesepakatan`).
--
-- Guarantees:
-- 1. Plot kasbon (`pihak = 'pemilik_lahan'`) is strictly isolated to
--    `lahan.pemilik_akun_id` and `garapan.penggarap_akun_id`. Collectors and
--    other plot owners NEVER read or write it (UC-33 K6, T6).
-- 2. Collector kasbon (`pihak = 'pengepul'`) is strictly isolated to
--    `bisnis.pemilik_akun_id` and `anggota.akun_id`. Other members and plot
--    owners NEVER read or write it (UC-34 T3).
-- 3. Trigger `trg_jaga_transisi_kasbon` ensures borrowers can NEVER approve,
--    reject, or mark their own request `diserahkan`, and lenders can NEVER
--    confirm `diterima` on behalf of an account-holding borrower.
-- 4. `foto_kesepakatan` is strictly APPEND-ONLY (SELECT + INSERT only; NO
--    UPDATE and NO DELETE policies) so agreement photos can NEVER be altered
--    or deleted after money is received (UC-33 K10, T7).

-- Helper: returns true if caller is the member (`anggota.akun_id`) for `p_anggota_id`.
CREATE OR REPLACE FUNCTION public.adalah_anggota_kasbon(p_anggota_id uuid)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
AS $$
  SELECT EXISTS (
    SELECT 1 FROM public.anggota a
    WHERE a.id = p_anggota_id
      AND a.akun_id = auth.uid()
      AND a.aktif = 1
  );
$$;

-- Trigger enforcing role separation on `kasbon` status transitions.
CREATE OR REPLACE FUNCTION public.jaga_transisi_kasbon()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
AS $$
DECLARE
  v_is_lender boolean := false;
  v_is_borrower boolean := false;
BEGIN
  IF auth.role() = 'authenticated' THEN
    IF NEW.pihak = 'pemilik_lahan' THEN
      v_is_lender := public.adalah_pemilik_lahan(NEW.lahan_id);
      v_is_borrower := public.adalah_penggarap_garapan(NEW.garapan_id);
    ELSIF NEW.pihak = 'pengepul' THEN
      v_is_lender := public.adalah_pemilik_bisnis(NEW.bisnis_id);
      v_is_borrower := public.adalah_anggota_kasbon(NEW.anggota_id);
    END IF;

    -- Borrower can NEVER approve, reject, or mark handed over.
    IF NEW.status IN ('disetujui', 'ditolak', 'diserahkan')
       AND OLD.status IS DISTINCT FROM NEW.status
       AND NOT v_is_lender THEN
      RAISE EXCEPTION 'Hanya pemberi kasbon yang boleh menyetujui, menolak, atau menyerahkan kasbon.';
    END IF;

    -- Only borrower may confirm received or disputed (except paper receipt for worker without account).
    IF NEW.status IN ('diterima', 'berselisih')
       AND OLD.status IS DISTINCT FROM NEW.status
       AND NEW.cara_setuju <> 'kertas'
       AND NOT v_is_borrower THEN
      RAISE EXCEPTION 'Hanya peminjam yang boleh menyatakan uang diterima atau belum diterima.';
    END IF;

    -- Client cannot set `kedaluwarsa` manually (daily server job only).
    IF NEW.status = 'kedaluwarsa'
       AND OLD.status IS DISTINCT FROM NEW.status THEN
      RAISE EXCEPTION 'Status kedaluwarsa hanya ditetapkan pemeriksaan harian server.';
    END IF;
  END IF;
  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_jaga_transisi_kasbon ON public.kasbon;
CREATE TRIGGER trg_jaga_transisi_kasbon
  BEFORE UPDATE ON public.kasbon
  FOR EACH ROW
  EXECUTE FUNCTION public.jaga_transisi_kasbon();

-- Strict RLS policies on `kasbon`
DROP POLICY IF EXISTS kasbon_select ON public.kasbon;
DROP POLICY IF EXISTS kasbon_insert ON public.kasbon;
DROP POLICY IF EXISTS kasbon_update ON public.kasbon;

CREATE POLICY kasbon_select
  ON public.kasbon
  FOR SELECT
  TO authenticated
  USING (
    public.perangkat_pemanggil_aktif()
    AND (
      (
        pihak = 'pemilik_lahan'
        AND bisnis_id IS NULL
        AND (
          public.adalah_pemilik_lahan(lahan_id)
          OR public.adalah_penggarap_garapan(garapan_id)
        )
      )
      OR (
        pihak = 'pengepul'
        AND lahan_id IS NULL
        AND (
          public.adalah_pemilik_bisnis(bisnis_id)
          OR public.adalah_anggota_kasbon(anggota_id)
        )
      )
    )
  );

CREATE POLICY kasbon_insert
  ON public.kasbon
  FOR INSERT
  TO authenticated
  WITH CHECK (
    public.perangkat_pemanggil_aktif()
    AND dibuat_oleh = auth.uid()
    AND (
      (
        pihak = 'pemilik_lahan'
        AND bisnis_id IS NULL
        AND (
          public.adalah_pemilik_lahan(lahan_id)
          OR public.adalah_penggarap_garapan(garapan_id)
        )
      )
      OR (
        pihak = 'pengepul'
        AND lahan_id IS NULL
        AND (
          public.adalah_pemilik_bisnis(bisnis_id)
          OR public.adalah_anggota_kasbon(anggota_id)
        )
      )
    )
  );

CREATE POLICY kasbon_update
  ON public.kasbon
  FOR UPDATE
  TO authenticated
  USING (
    public.perangkat_pemanggil_aktif()
    AND (
      (
        pihak = 'pemilik_lahan'
        AND bisnis_id IS NULL
        AND (
          public.adalah_pemilik_lahan(lahan_id)
          OR public.adalah_penggarap_garapan(garapan_id)
        )
      )
      OR (
        pihak = 'pengepul'
        AND lahan_id IS NULL
        AND (
          public.adalah_pemilik_bisnis(bisnis_id)
          OR public.adalah_anggota_kasbon(anggota_id)
        )
      )
    )
  );

-- Strict APPEND-ONLY RLS on `foto_kesepakatan` (NO UPDATE, NO DELETE!)
DROP POLICY IF EXISTS foto_kesepakatan_select ON public.foto_kesepakatan;
DROP POLICY IF EXISTS foto_kesepakatan_insert ON public.foto_kesepakatan;
DROP POLICY IF EXISTS foto_kesepakatan_update ON public.foto_kesepakatan;
DROP POLICY IF EXISTS foto_kesepakatan_delete ON public.foto_kesepakatan;

CREATE POLICY foto_kesepakatan_select
  ON public.foto_kesepakatan
  FOR SELECT
  TO authenticated
  USING (
    public.perangkat_pemanggil_aktif()
    AND (
      (
        lahan_id IS NOT NULL
        AND bisnis_id IS NULL
        AND (
          public.adalah_pemilik_lahan(lahan_id)
          OR public.adalah_penggarap_garapan(garapan_id)
        )
      )
      OR (
        bisnis_id IS NOT NULL
        AND lahan_id IS NULL
        AND (
          public.adalah_pemilik_bisnis(bisnis_id)
          OR public.adalah_anggota_kasbon(anggota_id)
        )
      )
    )
  );

CREATE POLICY foto_kesepakatan_insert
  ON public.foto_kesepakatan
  FOR INSERT
  TO authenticated
  WITH CHECK (
    public.perangkat_pemanggil_aktif()
    AND dibuat_oleh = auth.uid()
    AND (
      (
        lahan_id IS NOT NULL
        AND bisnis_id IS NULL
        AND (
          public.adalah_pemilik_lahan(lahan_id)
          OR public.adalah_penggarap_garapan(garapan_id)
        )
      )
      OR (
        bisnis_id IS NOT NULL
        AND lahan_id IS NULL
        AND (
          public.adalah_pemilik_bisnis(bisnis_id)
          OR public.adalah_anggota_kasbon(anggota_id)
        )
      )
    )
  );
