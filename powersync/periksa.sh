#!/usr/bin/env bash
# Periksa sync-rules.yaml dengan pembaca resmi PowerSync. Butuh Node dan npm.
# Pakai: powersync/periksa.sh
set -euo pipefail
aturan="$(cd "$(dirname "$0")" && pwd)/sync-rules.yaml"
kerja="$(mktemp -d)"
trap 'rm -rf "$kerja"' EXIT
cd "$kerja"
npm init -y >/dev/null
npm install --silent --ignore-scripts @powersync/service-sync-rules@0.45.6 esbuild@0.25.12 >/dev/null
cat >periksa.mjs <<'JS'
import fs from "node:fs";
import { SqlSyncRules } from "@powersync/service-sync-rules";
const isi = fs.readFileSync(process.argv[2], "utf8");
const { errors } = SqlSyncRules.fromYaml(isi, { defaultSchema: "public", throwOnError: false });
const salah = errors.filter((e) => e.type !== "warning");
for (const e of salah) {
  console.log(`GAGAL ${e.message} -- ${isi.slice(e.location?.start ?? 0, e.location?.end ?? 0)}`);
}
if (salah.length > 0) process.exit(1);
console.log("ok   sync-rules.yaml diterima PowerSync");
JS
npx esbuild periksa.mjs --bundle --platform=node --target=node20 --format=cjs --outfile=periksa.cjs --log-level=error
node periksa.cjs "$aturan"
