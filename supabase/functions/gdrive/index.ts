// AB.OS : donne au site un accès Google Drive valable 1 heure.
// Les secrets se règlent dans Supabase (Edge Functions > Secrets), jamais dans ce code :
// GOOGLE_CLIENT_ID, GOOGLE_CLIENT_SECRET, GOOGLE_REFRESH_TOKEN, ALLOWED_EMAIL.

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { ...cors, "Content-Type": "application/json" } });

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });

  // 1. Qui demande ? Seulement la personne connectée au site avec l'e-mail autorisé.
  const auth = req.headers.get("Authorization") ?? "";
  const apikey = req.headers.get("apikey") || Deno.env.get("SUPABASE_ANON_KEY") || "";
  const u = await fetch(`${Deno.env.get("SUPABASE_URL")}/auth/v1/user`, { headers: { Authorization: auth, apikey } });
  if (!u.ok) return json({ error: "Connecte-toi d’abord." }, 401);
  const user = await u.json();
  const allowed = (Deno.env.get("ALLOWED_EMAIL") ?? "").trim().toLowerCase();
  if (!allowed) return json({ error: "Secret ALLOWED_EMAIL manquant dans Supabase." }, 500);
  if ((user.email ?? "").toLowerCase() !== allowed) return json({ error: "Ce compte n’a pas accès au stockage." }, 403);

  // 2. Demande à Google un accès temporaire au Drive de stockage.
  const r = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      client_id: Deno.env.get("GOOGLE_CLIENT_ID") ?? "",
      client_secret: Deno.env.get("GOOGLE_CLIENT_SECRET") ?? "",
      refresh_token: Deno.env.get("GOOGLE_REFRESH_TOKEN") ?? "",
      grant_type: "refresh_token",
    }),
  });
  const t = await r.json();
  if (!r.ok) return json({ error: "Google refuse l’accès : " + (t.error_description || t.error || r.status) }, 502);
  return json({ access_token: t.access_token, expires_in: t.expires_in });
});
