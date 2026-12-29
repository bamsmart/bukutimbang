// Shared constant-time authentication guard for internal / cron Edge Functions.
// Requires `Authorization: Bearer <SUPABASE_SERVICE_ROLE_KEY>` (or `CRON_SECRET`
// if configured) so unauthenticated callers cannot invoke privileged jobs.

function constantTimeEquals(a: string, b: string): boolean {
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) {
    diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  }
  return diff === 0;
}

export function requireServiceAuth(req: Request): Response | null {
  const authHeader = req.headers.get("authorization") ?? "";
  if (!authHeader.toLowerCase().startsWith("bearer ")) {
    return new Response(JSON.stringify({ error: "unauthorized" }), {
      status: 401,
      headers: { "Content-Type": "application/json" },
    });
  }
  const token = authHeader.slice(7).trim();
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ?? "";
  const cronSecret = Deno.env.get("CRON_SECRET") ?? "";

  const validService =
    serviceRoleKey.length > 0 && constantTimeEquals(token, serviceRoleKey);
  const validCron =
    cronSecret.length > 0 && constantTimeEquals(token, cronSecret);

  if (!validService && !validCron) {
    return new Response(JSON.stringify({ error: "forbidden" }), {
      status: 403,
      headers: { "Content-Type": "application/json" },
    });
  }
  return null;
}
