-- Alat bantu uji SQL. Dipasang ulang di setiap salinan database uji.
CREATE SCHEMA uji;
GRANT USAGE ON SCHEMA uji TO anon, authenticated, service_role;

-- Tabel yang dikirim aplikasi dengan ON CONFLICT DO NOTHING. Harus sama dengan
-- `appendOnlySyncedTables` di lib/core/sync/supabase_sync_transport.dart.
CREATE FUNCTION uji.hanya_tambah() RETURNS text[] LANGUAGE sql IMMUTABLE AS $$
  SELECT ARRAY['buku_kas','foto_kesepakatan','riwayat_perubahan','panen_nota',
    'setoran_nota','kabar_panen','aturan_bonus','potongan_timbangan'] $$;

-- Bertindak sebagai satu akun di satu HP, seperti permintaan PostgREST.
CREATE FUNCTION uji.sebagai(p_akun uuid, p_hp text) RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  PERFORM set_config('request.jwt.claims',
    json_build_object('sub', p_akun, 'role', 'authenticated')::text, false);
  PERFORM set_config('request.headers',
    CASE WHEN p_hp IS NULL THEN '{}' ELSE json_build_object('x-kode-hp', p_hp)::text END, false);
  PERFORM set_config('role', 'authenticated', false);
END $$;

CREATE FUNCTION uji.tanpa_masuk() RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  PERFORM set_config('request.jwt.claims', '{"role":"anon"}', false);
  PERFORM set_config('request.headers', '{}', false);
  PERFORM set_config('role', 'anon', false);
END $$;

CREATE FUNCTION uji.server() RETURNS void LANGUAGE plpgsql AS $$
BEGIN
  PERFORM set_config('role', 'none', false);
  PERFORM set_config('request.jwt.claims', '', false);
  PERFORM set_config('request.headers', '{}', false);
END $$;

CREATE FUNCTION uji.catat(p_lulus boolean, p_nama text, p_ket text DEFAULT '') RETURNS void
LANGUAGE plpgsql AS $$
BEGIN
  IF p_lulus THEN RAISE NOTICE 'lulus: %', p_nama;
  ELSE RAISE WARNING 'GAGAL: % %', p_nama, coalesce('-- ' || nullif(p_ket, ''), ''); END IF;
END $$;

CREATE FUNCTION uji.boleh(p_sql text, p_nama text) RETURNS void LANGUAGE plpgsql AS $$
DECLARE v_n bigint;
BEGIN
  BEGIN
    EXECUTE p_sql;
    GET DIAGNOSTICS v_n = ROW_COUNT;
  EXCEPTION WHEN OTHERS THEN
    PERFORM uji.catat(false, p_nama, SQLSTATE || ' ' || SQLERRM); RETURN;
  END;
  PERFORM uji.catat(v_n > 0, p_nama, 'tidak ada baris yang berubah');
END $$;

-- Lulus bila server menolak, atau bila tidak ada baris yang tersentuh.
CREATE FUNCTION uji.ditolak(p_sql text, p_nama text) RETURNS void LANGUAGE plpgsql AS $$
DECLARE v_n bigint;
BEGIN
  BEGIN
    EXECUTE p_sql;
    GET DIAGNOSTICS v_n = ROW_COUNT;
    IF v_n > 0 THEN RAISE EXCEPTION USING ERRCODE = 'UJI01'; END IF;
  EXCEPTION
    WHEN SQLSTATE 'UJI01' THEN PERFORM uji.catat(false, p_nama, 'seharusnya ditolak'); RETURN;
    WHEN insufficient_privilege OR raise_exception OR check_violation OR unique_violation THEN NULL;
    -- Galat lain (salah ketik, kolom kosong) bukan penolakan yang diuji.
    WHEN OTHERS THEN PERFORM uji.catat(false, p_nama, 'galat lain: ' || SQLSTATE || ' ' || SQLERRM); RETURN;
  END;
  PERFORM uji.catat(true, p_nama);
END $$;

CREATE FUNCTION uji.jumlah(p_sql text, p_harap bigint, p_nama text) RETURNS void LANGUAGE plpgsql AS $$
DECLARE v_n bigint;
BEGIN
  EXECUTE format('SELECT count(*) FROM (%s) q', p_sql) INTO v_n;
  PERFORM uji.catat(v_n = p_harap, p_nama, format('dapat %s baris, seharusnya %s', v_n, p_harap));
END $$;

-- SQL yang sama bentuknya dengan upsert PostgREST dari SupabaseSyncTransport.
CREATE FUNCTION uji.sql_kirim(p_tabel text, p_data jsonb) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT format(
    'INSERT INTO public.%I (%s) SELECT %s FROM jsonb_populate_record(NULL::public.%I, %L::jsonb) ON CONFLICT (id) %s',
    p_tabel, string_agg(quote_ident(k), ', '), string_agg(quote_ident(k), ', '), p_tabel, p_data,
    CASE WHEN p_tabel = ANY (uji.hanya_tambah()) THEN 'DO NOTHING'
      ELSE 'DO UPDATE SET ' || string_agg(format('%1$I = EXCLUDED.%1$I', k), ', ') END)
  FROM jsonb_object_keys(p_data) k $$;

-- Kolom yang selalu ada di setiap baris.
CREATE FUNCTION uji.baris(p_id uuid, p_akun uuid, p_hp text, p_isi jsonb) RETURNS jsonb LANGUAGE sql STABLE AS $$
  SELECT jsonb_build_object('id', p_id, 'dibuat_pada', now(), 'dibuat_oleh', p_akun, 'kode_hp', p_hp) || p_isi $$;

-- Kirim satu baris atas nama pemanggil yang sedang aktif.
CREATE FUNCTION uji.kirim(p_tabel text, p_id uuid, p_isi jsonb) RETURNS text LANGUAGE sql STABLE AS $$
  SELECT uji.sql_kirim(p_tabel, uji.baris(p_id, auth.uid(),
    current_setting('request.headers')::jsonb ->> 'x-kode-hp', p_isi)) $$;

-- UUID pendek supaya uji mudah dibaca: uji.u(7) = 00000000-0000-4000-8000-000000000007
CREATE FUNCTION uji.u(p_n int) RETURNS uuid LANGUAGE sql IMMUTABLE AS $$
  SELECT ('00000000-0000-4000-8000-' || lpad(p_n::text, 12, '0'))::uuid $$;

-- Isi powersync/sync-rules.yaml, dimuat oleh jalankan.sh.
CREATE TABLE uji.aturan_sinkron (kelompok text, parameter text, data text);

-- Baris yang turun ke HP satu akun menurut aturan sinkron. Dipanggil sebagai server.
CREATE FUNCTION uji.turun(p_akun uuid, p_tabel text) RETURNS SETOF uuid LANGUAGE plpgsql AS $$
DECLARE r record;
BEGIN
  FOR r IN SELECT parameter, data FROM uji.aturan_sinkron
            WHERE substring(data FROM 'FROM ([a-z_]+)') = p_tabel LOOP
    RETURN QUERY EXECUTE format('SELECT d.id FROM (%s) b, LATERAL (%s) d',
      replace(r.parameter, 'request.user_id()', quote_literal(p_akun) || '::uuid'),
      replace(regexp_replace(r.data, 'bucket\.(\w+) IN (\w+)\.(\w+)', '\2.\3 ? b.\1::text', 'g'),
        'bucket.', 'b.'));
  END LOOP;
END $$;

GRANT EXECUTE ON ALL FUNCTIONS IN SCHEMA uji TO anon, authenticated, service_role;
