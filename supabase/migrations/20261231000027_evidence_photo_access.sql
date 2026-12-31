-- Hak baca foto bukti, dan foto nota yang sampai ke pemilik lahan.
-- Terpisah dari migrasi 26 karena versi 26 itu sudah ada di cabang lain:
-- migrasi yang sudah berjalan tidak dijalankan ulang oleh Supabase.
--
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
