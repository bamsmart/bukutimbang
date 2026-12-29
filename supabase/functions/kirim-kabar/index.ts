// UC-20-T2: Edge Function kirim-kabar
// Menulis baris pemberitahuan dan mengirim push FCM ke perangkat aktif pengguna.
// ATURAN KERAS: isi kabar di layar kunci TIDAK BOLEH memuat jumlah uang (Rp / IDR / angka rupiah).

import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { requireServiceAuth } from "../_shared/service_auth.ts";

const MONEY_REGEX =
  /(?:Rp\.?\s*\d[\d.,]*|IDR\s*\d[\d.,]*|\b\d{1,3}(?:\.\d{3})+\s*(?:rupiah|rb|ribu|jt|juta)\b|\b\d+\s*(?:rupiah|juta)\b)/gi;

export function sanitizeLockScreenText(raw: string): string {
  return raw.replace(MONEY_REGEX, "").replace(/\s{2,}/g, " ").trim();
}

export function buildSafeMessage(input: {
  plotName?: string;
  title: string;
  body: string;
}): { title: string; body: string } {
  const title = sanitizeLockScreenText(input.title);
  let body = sanitizeLockScreenText(input.body);
  const plot = (input.plotName ?? "").trim();
  if (plot && !body.toLowerCase().includes(plot.toLowerCase())) {
    body = `${plot}: ${body}`;
  }
  return { title, body };
}

Deno.serve(async (req: Request) => {
  if (req.method !== "POST") {
    return new Response(JSON.stringify({ error: "Method not allowed" }), {
      status: 405,
      headers: { "Content-Type": "application/json" },
    });
  }

  const authError = requireServiceAuth(req);
  if (authError) return authError;

  try {
    const supabaseUrl = Deno.env.get("SUPABASE_URL")!;
    const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
    const fcmServerKey = Deno.env.get("FCM_SERVER_KEY") ?? "";
    const supabase = createClient(supabaseUrl, serviceRoleKey);

    const payload = await req.json();
    const {
      akun_id,
      jenis,
      judul,
      isi,
      nama_kebun,
      rute,
      dibuat_oleh,
    } = payload;

    if (!akun_id || !jenis || !judul || !isi) {
      return new Response(JSON.stringify({ error: "Field wajib belum lengkap" }), {
        status: 400,
        headers: { "Content-Type": "application/json" },
      });
    }

    const safe = buildSafeMessage({
      plotName: nama_kebun,
      title: judul,
      body: isi,
    });

    const { data: inserted, error: insertError } = await supabase
      .from("pemberitahuan")
      .insert({
        id: crypto.randomUUID(),
        dibuat_pada: new Date().toISOString(),
        dibuat_oleh: dibuat_oleh ?? akun_id,
        kode_hp: "server",
        akun_id,
        jenis,
        judul: safe.title,
        isi: safe.body,
        rute: rute ?? "/notifications",
      })
      .select("id")
      .single();

    if (insertError) {
      return new Response(JSON.stringify({ error: insertError.message }), {
        status: 500,
        headers: { "Content-Type": "application/json" },
      });
    }

    // Ambil token perangkat aktif yang belum dikeluarkan
    const { data: devices } = await supabase
      .from("perangkat")
      .select("token_kabar")
      .eq("akun_id", akun_id)
      .is("dikeluarkan_pada", null)
      .not("token_kabar", "is", null);

    let sentPushCount = 0;
    if (fcmServerKey && devices && devices.length > 0) {
      for (const dev of devices) {
        if (!dev.token_kabar) continue;
        await fetch("https://fcm.googleapis.com/fcm/send", {
          method: "POST",
          headers: {
            Authorization: `key=${fcmServerKey}`,
            "Content-Type": "application/json",
          },
          body: JSON.stringify({
            to: dev.token_kabar,
            notification: {
              title: safe.title,
              body: safe.body,
            },
            data: {
              jenis,
              rute: rute ?? "/notifications",
              pemberitahuan_id: inserted.id,
            },
          }),
        });
        sentPushCount++;
      }
    }

    return new Response(
      JSON.stringify({
        ok: true,
        id: inserted.id,
        title: safe.title,
        body: safe.body,
        sentPushCount,
      }),
      { status: 200, headers: { "Content-Type": "application/json" } },
    );
  } catch (err) {
    return new Response(JSON.stringify({ error: String(err) }), {
      status: 500,
      headers: { "Content-Type": "application/json" },
    });
  }
});
