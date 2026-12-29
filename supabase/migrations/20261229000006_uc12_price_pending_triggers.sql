-- UC-12-T3: Tighten Postgres immutability triggers for `harga_menyusul`
-- receipts so that ONLY price, calculated value, and status (`terkunci` or
-- `dibatalkan`) may change — weights (`bruto_gram`, `tara_gram`,
-- `potongan_gram`, `netto_gram`), deductions, and photos remain strictly
-- immutable (`docs/skema-data.md`, UC-12).

-- ── 1. Update `jaga_nota_terkunci` to protect `harga_menyusul` ─────────────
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

  IF TG_OP = 'UPDATE' THEN
    IF OLD.status = 'dibatalkan' THEN
      RAISE EXCEPTION 'Nota dibatalkan tidak boleh diubah'
        USING ERRCODE = 'check_violation';
    END IF;

    IF OLD.status = 'harga_menyusul' THEN
      -- Only allow transitioning `harga_menyusul` -> `terkunci` or `dibatalkan`
      -- (or updating `total_nilai` / `dikunci_pada` when finalizing prices).
      -- Weight, member, adjustment, and metadata columns are strictly frozen.
      IF NEW.status NOT IN ('harga_menyusul', 'terkunci', 'dibatalkan')
         OR NEW.bisnis_id IS DISTINCT FROM OLD.bisnis_id
         OR NEW.sesi_id IS DISTINCT FROM OLD.sesi_id
         OR NEW.anggota_id IS DISTINCT FROM OLD.anggota_id
         OR NEW.nomor IS DISTINCT FROM OLD.nomor
         OR NEW.total_netto_gram IS DISTINCT FROM OLD.total_netto_gram
         OR NEW.penyesuaian IS DISTINCT FROM OLD.penyesuaian
         OR NEW.keterangan_penyesuaian IS DISTINCT FROM OLD.keterangan_penyesuaian
         OR NEW.nota_akar_id IS DISTINCT FROM OLD.nota_akar_id
         OR NEW.mengoreksi_nota_id IS DISTINCT FROM OLD.mengoreksi_nota_id
         OR NEW.alasan_koreksi IS DISTINCT FROM OLD.alasan_koreksi
         OR NEW.pengantar IS DISTINCT FROM OLD.pengantar THEN
        RAISE EXCEPTION 'Nota harga_menyusul hanya boleh mengubah harga, total nilai, dan status'
          USING ERRCODE = 'check_violation';
      END IF;
    END IF;

    IF OLD.status = 'terkunci' THEN
      IF NEW.status <> 'dibatalkan'
         OR NEW.bisnis_id IS DISTINCT FROM OLD.bisnis_id
         OR NEW.sesi_id IS DISTINCT FROM OLD.sesi_id
         OR NEW.anggota_id IS DISTINCT FROM OLD.anggota_id
         OR NEW.nomor IS DISTINCT FROM OLD.nomor
         OR NEW.total_netto_gram IS DISTINCT FROM OLD.total_netto_gram
         OR NEW.penyesuaian IS DISTINCT FROM OLD.penyesuaian
         OR NEW.keterangan_penyesuaian IS DISTINCT FROM OLD.keterangan_penyesuaian
         OR NEW.total_nilai IS DISTINCT FROM OLD.total_nilai
         OR NEW.nota_akar_id IS DISTINCT FROM OLD.nota_akar_id
         OR NEW.mengoreksi_nota_id IS DISTINCT FROM OLD.mengoreksi_nota_id
         OR NEW.alasan_koreksi IS DISTINCT FROM OLD.alasan_koreksi
         OR NEW.pengantar IS DISTINCT FROM OLD.pengantar
         OR NEW.dikunci_pada IS DISTINCT FROM OLD.dikunci_pada THEN
        RAISE EXCEPTION 'Nota terkunci tidak boleh diubah; buat nota koreksi'
          USING ERRCODE = 'check_violation';
      END IF;
    END IF;

    RETURN NEW;
  END IF;

  RETURN NEW;
END;
$$;

-- ── 2. Update `jaga_timbangan_nota_terkunci` to freeze kg on `harga_menyusul` ─
CREATE OR REPLACE FUNCTION public.jaga_timbangan_nota_terkunci()
RETURNS trigger
LANGUAGE plpgsql
AS $$
DECLARE
  v_nota_id uuid;
  v_status text;
BEGIN
  v_nota_id := COALESCE(NEW.nota_id, OLD.nota_id);

  SELECT status INTO v_status
  FROM public.nota
  WHERE id = v_nota_id;

  IF v_status IN ('terkunci', 'dibatalkan') THEN
    RAISE EXCEPTION 'Timbangan pada nota % tidak boleh diubah atau dihapus', v_status
      USING ERRCODE = 'check_violation';
  END IF;

  IF v_status = 'harga_menyusul' THEN
    IF TG_OP IN ('INSERT', 'DELETE') THEN
      RAISE EXCEPTION 'Timbangan pada nota harga_menyusul tidak boleh ditambah atau dihapus'
        USING ERRCODE = 'check_violation';
    END IF;

    -- On UPDATE, ONLY `harga_per_kg`, `alasan_harga`, and `nilai` may change.
    -- All weight (`bruto_gram`, `tara_gram`, `potongan_gram`, `netto_gram`),
    -- sack count, quality, sequence, and photo columns are frozen.
    IF NEW.bisnis_id IS DISTINCT FROM OLD.bisnis_id
       OR NEW.nota_id IS DISTINCT FROM OLD.nota_id
       OR NEW.urutan IS DISTINCT FROM OLD.urutan
       OR NEW.kualitas_id IS DISTINCT FROM OLD.kualitas_id
       OR NEW.bruto_gram IS DISTINCT FROM OLD.bruto_gram
       OR NEW.tara_gram IS DISTINCT FROM OLD.tara_gram
       OR NEW.jumlah_karung IS DISTINCT FROM OLD.jumlah_karung
       OR NEW.potongan_gram IS DISTINCT FROM OLD.potongan_gram
       OR NEW.netto_gram IS DISTINCT FROM OLD.netto_gram
       OR NEW.foto_path IS DISTINCT FROM OLD.foto_path THEN
      RAISE EXCEPTION 'Berat, potongan, dan foto pada nota harga_menyusul tidak boleh diubah; hanya harga dan nilai yang boleh diisi'
        USING ERRCODE = 'check_violation';
    END IF;
  END IF;

  IF TG_OP = 'DELETE' THEN
    RETURN OLD;
  END IF;
  RETURN NEW;
END;
$$;

-- ── 3. Update `jaga_potongan_nota_terkunci` to freeze deductions on `harga_menyusul` ─
CREATE OR REPLACE FUNCTION public.jaga_potongan_nota_terkunci()
RETURNS trigger
LANGUAGE plpgsql
AS $$
DECLARE
  v_timbangan_id uuid;
  v_status text;
BEGIN
  v_timbangan_id := COALESCE(NEW.timbangan_id, OLD.timbangan_id);

  SELECT n.status INTO v_status
  FROM public.timbangan tb
  JOIN public.nota n ON n.id = tb.nota_id
  WHERE tb.id = v_timbangan_id;

  IF v_status IN ('harga_menyusul', 'terkunci', 'dibatalkan') THEN
    RAISE EXCEPTION 'Potongan timbangan pada nota % tidak boleh diubah atau dihapus', v_status
      USING ERRCODE = 'check_violation';
  END IF;

  IF TG_OP = 'DELETE' THEN
    RETURN OLD;
  END IF;
  RETURN NEW;
END;
$$;
