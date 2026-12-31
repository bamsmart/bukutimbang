-- UC-00-T11: tanpa aturan khusus, semua akses ditolak.
DO $$
DECLARE t text; v_tanpa text; v_n bigint;
BEGIN
  SELECT string_agg(relname, ', ') INTO v_tanpa FROM pg_class
   WHERE relnamespace = 'public'::regnamespace AND relkind = 'r' AND NOT relrowsecurity;
  PERFORM uji.catat(v_tanpa IS NULL, 'RLS menyala di semua tabel', v_tanpa);

  SELECT string_agg(c.relname, ', ') INTO v_tanpa FROM pg_class c
   WHERE c.relnamespace = 'public'::regnamespace AND c.relkind = 'r'
     AND NOT EXISTS (SELECT 1 FROM pg_attribute a WHERE a.attrelid = c.oid AND a.attname = 'diterima_server_pada')
     -- Catatan milik server sendiri, tidak pernah dikirim dari HP.
     AND c.relname <> 'log_kabar_harian';
  PERFORM uji.catat(v_tanpa IS NULL, 'semua tabel punya diterima_server_pada', v_tanpa);

  SELECT string_agg(tablename || '.' || policyname, ', ') INTO v_tanpa FROM pg_policies
   WHERE schemaname = 'public' AND (qual = 'true' OR with_check = 'true');
  PERFORM uji.catat(v_tanpa IS NULL, 'tidak ada aturan yang membuka semua baris', v_tanpa);

  SELECT string_agg(c.relname, ', ') INTO v_tanpa FROM pg_class c
   WHERE c.relnamespace = 'public'::regnamespace AND c.relkind = 'r' AND c.relname <> 'perangkat'
     AND NOT EXISTS (SELECT 1 FROM pg_policies p WHERE p.schemaname = 'public' AND p.tablename = c.relname AND p.policyname = 'hanya_hp_aktif');
  PERFORM uji.catat(v_tanpa IS NULL, 'semua tabel tertutup untuk HP yang dikeluarkan', v_tanpa);

  -- Tabel baru tanpa aturan harus tertutup.
  CREATE TABLE public.uji_kosong (id uuid PRIMARY KEY);
  ALTER TABLE public.uji_kosong ENABLE ROW LEVEL SECURITY;
  INSERT INTO public.uji_kosong VALUES (uji.u(1));
END $$;
SELECT uji.sebagai(uji.u(1), 'HPA');
SELECT uji.jumlah('SELECT 1 FROM public.uji_kosong', 0, 'tabel tanpa aturan tidak terbaca');
SELECT uji.ditolak('INSERT INTO public.uji_kosong VALUES (uji.u(2))', 'tabel tanpa aturan tidak bisa ditulis');
