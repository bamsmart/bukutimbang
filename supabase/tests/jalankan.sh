#!/usr/bin/env bash
# Menjalankan semua migrasi, lalu semua uji SQL, di Postgres sementara.
# Butuh Postgres 15+ (initdb, pg_ctl, psql). Tidak menyentuh server mana pun.
# Pakai: supabase/tests/jalankan.sh [nama_uji.sql ...]
set -euo pipefail
cd "$(dirname "$0")"
export LC_ALL=C
bin="${PG_BIN:-}"
if [ -z "$bin" ]; then
  if command -v initdb >/dev/null; then bin="$(dirname "$(command -v initdb)")"
  else bin="$(ls -d /usr/lib/postgresql/*/bin 2>/dev/null | sort -V | tail -1)"; fi
fi
[ -x "$bin/initdb" ] || { echo "Postgres tidak ditemukan. Isi PG_BIN." >&2; exit 2; }

kerja="$(mktemp -d)"
if [ "$(id -u)" = 0 ]; then chown postgres "$kerja"; pg() { runuser -u postgres -- "$@"; }
else pg() { "$@"; }; fi
selesai() { pg "$bin/pg_ctl" -D "$kerja/data" -m immediate stop >/dev/null 2>&1 || true; rm -rf "$kerja"; }
trap selesai EXIT

pg "$bin/initdb" -D "$kerja/data" -U postgres -A trust -E UTF8 >/dev/null
pg "$bin/pg_ctl" -D "$kerja/data" -w -l "$kerja/log" \
  -o "-k $kerja -c listen_addresses='' -c fsync=off -c wal_level=logical" start >/dev/null
sql() { "$bin/psql" -h "$kerja" -U postgres -d "$1" -X -q -v ON_ERROR_STOP=1 "${@:2}"; }

sql postgres -c 'CREATE DATABASE dasar'
sql dasar -f 00_tiruan_supabase.sql
for m in ../migrations/*.sql; do
  # Satu transaksi per file, sama dengan `supabase db push`.
  sql dasar -1 -f "$m" 2>"$kerja/galat" || { echo "GAGAL migrasi $(basename "$m")"; grep -v NOTICE "$kerja/galat"; exit 1; }
done
echo "ok   $(ls ../migrations/*.sql | wc -l) migrasi"

# Aturan sinkron dibaca apa adanya, supaya batas data yang turun ke HP ikut diuji.
awk -v q="'" '
  /^  [a-z_]+:/ { kelompok = $1; sub(":", "", kelompok); n = 0 }
  /^    parameters:/ { bagian = "p" } /^    data:/ { bagian = "d" }
  /^      - SELECT / {
    sub(/^      - /, ""); gsub(q, q q)
    if (bagian == "p") { p[n++] = $0; next }
    for (i = 0; i < n; i++)
      print "INSERT INTO uji.aturan_sinkron VALUES (" q kelompok q ", " q p[i] q ", " q $0 q ");"
  }' ../../powersync/sync-rules.yaml >"$kerja/sinkron.sql"

if [ $# -gt 0 ]; then uji=("$@"); else uji=(uji_*.sql); fi
gagal=0
for u in "${uji[@]}"; do
  # Tiap file mendapat salinan database sendiri, jadi urutannya tidak berpengaruh.
  sql postgres -c 'DROP DATABASE IF EXISTS uji' -c 'CREATE DATABASE uji TEMPLATE dasar' 2>/dev/null
  if sql uji -f alat_uji.sql -f "$kerja/sinkron.sql" -f "$u" >"$kerja/keluar" 2>"$kerja/galat"; then
    if grep -q 'GAGAL:' "$kerja/galat"; then gagal=1; echo "GAGAL $u"; grep 'GAGAL:' "$kerja/galat"
    else echo "ok   $u ($(grep -c 'lulus:' "$kerja/galat") pemeriksaan)"; fi
  else gagal=1; echo "GAGAL $u"; grep -v 'lulus:' "$kerja/galat"; fi
done
exit $gagal
