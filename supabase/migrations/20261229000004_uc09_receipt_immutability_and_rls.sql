-- UC-09-T2 & UC-10-T5: Immutability triggers for locked `nota`, `timbangan`,
-- `potongan_timbangan`, and append-only `buku_kas`, plus RLS for `tautan_nota`
-- and `tanggapan_nota`.

-- ── Immutability trigger: `nota` ───────────────────────────────────────────
CREATE OR REPLACE FUNCTION public.jaga_nota_terkunci()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
  IF TG_OP = 'DELETE' THEN
    IF OLD.status <> 'draf' THEN
      RAISE EXCEPTION 'Nota terkunci atau dibatalkan tidak boleh dihapus';
    END IF;
    RETURN OLD;
  END IF;

  IF OLD.status = 'terkunci' THEN
    -- Only legal transition from `terkunci` is `terkunci` -> `dibatalkan`
    -- without altering any weight, price, or total columns.
    IF NEW.status = 'dibatalkan'
       AND NEW.total_netto_gram = OLD.total_netto_gram
       AND NEW.penyesuaian = OLD.penyesuaian
       AND NEW.total_nilai IS NOT DISTINCT FROM OLD.total_nilai
       AND NEW.nomor = OLD.nomor
       AND NEW.anggota_id = OLD.anggota_id THEN
      RETURN NEW;
    END IF;
    RAISE EXCEPTION 'Nota terkunci tidak boleh diubah';
  END IF;

  IF OLD.status = 'dibatalkan' THEN
    RAISE EXCEPTION 'Nota berstatus dibatalkan tidak boleh diubah';
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_jaga_nota_terkunci ON public.nota;
CREATE TRIGGER trg_jaga_nota_terkunci
  BEFORE UPDATE OR DELETE ON public.nota
  FOR EACH ROW
  EXECUTE FUNCTION public.jaga_nota_terkunci();

-- ── Immutability trigger: `timbangan` & `potongan_timbangan` ───────────────
CREATE OR REPLACE FUNCTION public.jaga_timbangan_nota_terkunci()
RETURNS trigger
LANGUAGE plpgsql
AS $$
DECLARE
  v_nota_id uuid;
  v_status text;
BEGIN
  v_nota_id := COALESCE(OLD.nota_id, NEW.nota_id);
  SELECT status INTO v_status FROM public.nota WHERE id = v_nota_id;
  IF v_status IS NOT NULL AND v_status <> 'draf' THEN
    RAISE EXCEPTION 'Timbangan pada nota terkunci tidak boleh diubah atau dihapus';
  END IF;
  RETURN COALESCE(NEW, OLD);
END;
$$;

DROP TRIGGER IF EXISTS trg_jaga_timbangan_nota_terkunci ON public.timbangan;
CREATE TRIGGER trg_jaga_timbangan_nota_terkunci
  BEFORE INSERT OR UPDATE OR DELETE ON public.timbangan
  FOR EACH ROW
  EXECUTE FUNCTION public.jaga_timbangan_nota_terkunci();

CREATE OR REPLACE FUNCTION public.jaga_potongan_timbangan_nota_terkunci()
RETURNS trigger
LANGUAGE plpgsql
AS $$
DECLARE
  v_tb_id uuid;
  v_status text;
BEGIN
  v_tb_id := COALESCE(OLD.timbangan_id, NEW.timbangan_id);
  SELECT n.status INTO v_status
  FROM public.timbangan tb
  JOIN public.nota n ON n.id = tb.nota_id
  WHERE tb.id = v_tb_id;
  IF v_status IS NOT NULL AND v_status <> 'draf' THEN
    RAISE EXCEPTION 'Potongan pada nota terkunci tidak boleh diubah atau dihapus';
  END IF;
  RETURN COALESCE(NEW, OLD);
END;
$$;

DROP TRIGGER IF EXISTS trg_jaga_potongan_timbangan_nota_terkunci ON public.potongan_timbangan;
CREATE TRIGGER trg_jaga_potongan_timbangan_nota_terkunci
  BEFORE INSERT OR UPDATE OR DELETE ON public.potongan_timbangan
  FOR EACH ROW
  EXECUTE FUNCTION public.jaga_potongan_timbangan_nota_terkunci();

-- ── Append-only trigger: `buku_kas` (UC-09-T2 & UC-10-T5) ──────────────────
CREATE OR REPLACE FUNCTION public.jaga_buku_kas_hanya_tambah()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
  RAISE EXCEPTION 'Baris buku_kas hanya boleh ditambah; gunakan baris pembalik untuk pembatalan';
END;
$$;

DROP TRIGGER IF EXISTS trg_jaga_buku_kas_hanya_tambah ON public.buku_kas;
CREATE TRIGGER trg_jaga_buku_kas_hanya_tambah
  BEFORE UPDATE OR DELETE ON public.buku_kas
  FOR EACH ROW
  EXECUTE FUNCTION public.jaga_buku_kas_hanya_tambah();

-- ── RLS for `tautan_nota` & `tanggapan_nota` ───────────────────────────────
CREATE POLICY tautan_nota_select_owner
  ON public.tautan_nota
  FOR SELECT
  TO authenticated
  USING (
    public.adalah_pemilik_bisnis(bisnis_id)
    AND public.perangkat_pemanggil_aktif()
  );

CREATE POLICY tautan_nota_insert_owner
  ON public.tautan_nota
  FOR INSERT
  TO authenticated
  WITH CHECK (
    public.adalah_pemilik_bisnis(bisnis_id)
    AND public.perangkat_aktif(kode_hp)
    AND public.perangkat_pemanggil_aktif()
  );

CREATE POLICY tautan_nota_update_owner
  ON public.tautan_nota
  FOR UPDATE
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

CREATE POLICY tanggapan_nota_select_owner
  ON public.tanggapan_nota
  FOR SELECT
  TO authenticated
  USING (
    public.adalah_pemilik_bisnis(bisnis_id)
    AND public.perangkat_pemanggil_aktif()
  );

CREATE POLICY tanggapan_nota_update_reply_owner
  ON public.tanggapan_nota
  FOR UPDATE
  TO authenticated
  USING (
    public.adalah_pemilik_bisnis(bisnis_id)
    AND public.perangkat_pemanggil_aktif()
  )
  WITH CHECK (
    public.adalah_pemilik_bisnis(bisnis_id)
    AND public.perangkat_pemanggil_aktif()
  );
