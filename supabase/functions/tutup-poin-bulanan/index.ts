// UC-32-T5: Scheduled Edge Function `tutup-poin-bulanan`
// Runs on the 8th of each month (via service_role) to close the previous
// month's `poin_bulanan` for every active tenancy with an account-holding
// worker. Idempotent via UNIQUE `(garapan_id, bulan)` + `ignoreDuplicates`:
// running twice NEVER creates duplicate rows and NEVER alters closed scores.

import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { requireServiceAuth } from "../_shared/service_auth.ts";

function roundHalfUp(n: number, d: number): number {
  const num = Math.trunc(n);
  const den = Math.trunc(d);
  return Math.trunc((2 * num + den) / (2 * den));
}

Deno.serve(async (req: Request) => {
  if (req.method !== "POST") {
    return new Response(JSON.stringify({ error: "method_not_allowed" }), {
      status: 405,
    });
  }

  const authError = requireServiceAuth(req);
  if (authError) return authError;

  const supabase = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
  );

  const allowTestOverrides = Deno.env.get("ALLOW_TEST_OVERRIDES") === "1";
  const body = await req.json().catch(() => ({}));
  const now = new Date();
  const prevMonth = new Date(
    Date.UTC(now.getUTCFullYear(), now.getUTCMonth() - 1, 1),
  );
  const targetMonth =
    allowTestOverrides &&
    typeof body?.bulan === "string" &&
    /^\d{4}-\d{2}$/.test(body.bulan)
      ? body.bulan
      : `${prevMonth.getUTCFullYear()}-${String(prevMonth.getUTCMonth() + 1).padStart(2, "0")}`;

  const { data: tenancies, error } = await supabase
    .from("garapan")
    .select("id, lahan_id, penggarap_akun_id, status")
    .eq("status", "aktif")
    .not("penggarap_akun_id", "is", null);

  if (error) {
    return new Response(JSON.stringify({ error: error.message }), { status: 500 });
  }

  const plotIds = Array.from(
    new Set((tenancies ?? []).map((t) => t.lahan_id as string).filter(Boolean)),
  );
  const { data: plots } = plotIds.length > 0
    ? await supabase
        .from("lahan")
        .select("id, pemilik_akun_id")
        .in("id", plotIds)
    : { data: [] as Array<{ id: string; pemilik_akun_id: string }> };
  const ownerByPlotId = new Map(
    (plots ?? []).map((p) => [p.id as string, p.pemilik_akun_id as string]),
  );

  let closedCount = 0;
  const nowIso = now.toISOString();

  for (const t of tenancies ?? []) {
    // Skip if owner farms their own plot
    const ownerId = ownerByPlotId.get(t.lahan_id as string);
    if (ownerId && ownerId === t.penggarap_akun_id) continue;

    // Skip if already closed (idempotent)
    const { data: existing } = await supabase
      .from("poin_bulanan")
      .select("id")
      .eq("garapan_id", t.id)
      .eq("bulan", targetMonth)
      .maybeSingle();
    if (existing) continue;

    const { data: bonusRule } = await supabase
      .from("aturan_bonus")
      .select("bonus_maks")
      .eq("garapan_id", t.id)
      .lte("berlaku_dari", targetMonth)
      .order("berlaku_dari", { ascending: false })
      .limit(1)
      .maybeSingle();
    const bonusMax = Math.trunc((bonusRule?.bonus_maks as number) ?? 0);

    const { data: openInspect } = await supabase
      .from("pemeriksaan")
      .select("id")
      .eq("garapan_id", t.id)
      .is("dijelaskan_pada", null)
      .limit(1)
      .maybeSingle();

    const nilai =
      allowTestOverrides && typeof body?.precomputed_scores?.[t.id] === "number"
        ? Math.trunc(body.precomputed_scores[t.id])
        : null;
    const bonus = nilai !== null && bonusMax > 0 ? roundHalfUp(bonusMax * nilai, 100) : 0;
    const status =
      nilai === null || bonusMax <= 0
        ? "tanpa_bonus"
        : openInspect
        ? "ditahan"
        : "menunggu";

    const { error: insErr } = await supabase.from("poin_bulanan").upsert(
      {
        id: crypto.randomUUID(),
        dibuat_pada: nowIso,
        dibuat_oleh: ownerId ?? t.penggarap_akun_id,
        kode_hp: "SRVR",
        lahan_id: t.lahan_id,
        garapan_id: t.id,
        bulan: targetMonth,
        rincian_json: JSON.stringify(body?.precomputed_breakdowns?.[t.id] ?? {}),
        nilai,
        bonus_maks: bonusMax,
        bonus,
        status,
      },
      { onConflict: "garapan_id,bulan", ignoreDuplicates: true },
    );

    if (!insErr) closedCount++;
  }

  return new Response(
    JSON.stringify({ bulan: targetMonth, closed_count: closedCount }),
    { status: 200, headers: { "Content-Type": "application/json" } },
  );
});
