// Radar · gmail-connect: lets Radar send email from its own address (radar@adn.com) through Gmail.
//
//   POST (from Radar, signed in as an admin)  -> { url }: a one-time Google link, good for 7 days. Whoever has the
//        radar@adn.com login opens it, signs in to Google and clicks Allow.
//   GET  (Google sends the browser back here)  -> checks it was radar@adn.com, keeps the refresh token in the database.
//
// Deploy with JWT verification OFF: Google's redirect carries no Radar sign-in, so this function checks sign-in itself.
// Edge Function secrets: GMAIL_CLIENT_ID, GMAIL_CLIENT_SECRET. Optional: RADAR_SENDER (default radar@adn.com).
// Google's redirect URI must be https://<project>.supabase.co/functions/v1/gmail-connect
// Needs migration 21 (radar/supabase/migrations/20261216000021_email_sending.sql).
import postgres from "npm:postgres@3.4.5";

const env = (k: string, d = "") => Deno.env.get(k) ?? d;
const SUPABASE_URL = env("SUPABASE_URL").replace(/\/$/, "");
const SENDER = env("RADAR_SENDER", "radar@adn.com").trim().toLowerCase();
const REDIRECT = env("GMAIL_REDIRECT_URI", `${SUPABASE_URL}/functions/v1/gmail-connect`);
const CLIENT_ID = env("GMAIL_CLIENT_ID").trim(), CLIENT_SECRET = env("GMAIL_CLIENT_SECRET").trim();
const GOOGLE_AUTH = "https://accounts.google.com/o/oauth2/v2/auth";
const GOOGLE_TOKEN = env("RADAR_TEST_GOOGLE_TOKEN_URL", "https://oauth2.googleapis.com/token");   // override for local tests only
const SCOPE_SEND = "https://www.googleapis.com/auth/gmail.send";

const cors = (req: Request) => ({
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Methods": "POST, GET, OPTIONS",
  "Access-Control-Allow-Headers": req.headers.get("access-control-request-headers") ?? "authorization, x-client-info, apikey, content-type",
});
const json = (req: Request, body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { ...cors(req), "Content-Type": "application/json" } });
// Plain text: the page the radar@adn.com person sees after Google
const page = (text: string, status = 200) =>
  new Response(`Radar\n\n${text}\n`, { status, headers: { "Content-Type": "text/plain; charset=utf-8", "Cache-Control": "no-store" } });

// Who is calling? Asks Supabase Auth to check the sign-in token (works with any key type).
async function caller(req: Request): Promise<{ id: string; email: string } | null> {
  const auth = req.headers.get("authorization") ?? "";
  if (!/^Bearer\s+\S+$/i.test(auth)) return null;
  const apikey = req.headers.get("apikey") ?? env("SUPABASE_ANON_KEY");
  const r = await fetch(`${SUPABASE_URL}/auth/v1/user`, { headers: { Authorization: auth, apikey } });
  if (!r.ok) return null;
  const u = await r.json().catch(() => null);
  return u && typeof u.id === "string" ? { id: u.id, email: String(u.email ?? "") } : null;
}
// log the error, never its query parameters (they can include the token)
const safe = (e: unknown) => `${(e as { code?: string }).code ?? ""} ${String((e as Error)?.message ?? e)}`.trim();
const db = () => postgres(env("SUPABASE_DB_URL"), { prepare: false, max: 1, idle_timeout: 2, connect_timeout: 10 });
const STATUS: Record<string, number> = { "42501": 403, "22023": 400, "54000": 429, "55000": 409 };
const dbMessage = (e: unknown) => (e as { code?: string }).code && STATUS[(e as { code: string }).code] ? (e as Error).message : null;

function jwtClaims(t: string): Record<string, unknown> {   // the ID token came straight from Google's token endpoint over TLS
  const p = t.split(".")[1] ?? "", b = atob(p.replace(/-/g, "+").replace(/_/g, "/") + "=".repeat((4 - p.length % 4) % 4));
  return JSON.parse(new TextDecoder().decode(Uint8Array.from(b, c => c.charCodeAt(0))));
}

async function start(req: Request) {
  if (!CLIENT_ID || !CLIENT_SECRET) return json(req, { error: "GMAIL_CLIENT_ID and GMAIL_CLIENT_SECRET aren't set in Supabase's Edge Function secrets yet." }, 500);
  const who = await caller(req);
  if (!who) return json(req, { error: "Please sign in to Radar again." }, 401);
  const sql = db();
  try {
    const [{ state }] = await sql`select radar_private.mail_start(${who.id}::uuid) as state`;
    const url = GOOGLE_AUTH + "?" + new URLSearchParams({
      client_id: CLIENT_ID, redirect_uri: REDIRECT, response_type: "code", scope: `openid email ${SCOPE_SEND}`,
      access_type: "offline", prompt: "consent", login_hint: SENDER, hd: SENDER.split("@")[1], state });
    return json(req, { url, sender: SENDER });
  } catch (e) {
    const m = dbMessage(e); if (m) return json(req, { error: m }, STATUS[(e as { code: string }).code]);
    console.error(safe(e)); return json(req, { error: "Radar couldn't make the link. Has SQL step 21 been run in Supabase?" }, 500);
  } finally { await sql.end(); }
}

async function finish(req: Request) {
  const q = new URL(req.url).searchParams, code = q.get("code"), state = q.get("state"), err = q.get("error");
  if (err) return page(`Not connected: Google said "${err}". Nothing was changed. To try again, open the link again (or make a new one in Radar: Settings, Email).`, 400);
  if (!code || !state) return page("This address is where Google's sign-in comes back to. To connect Radar's email, use Radar: Settings, Email.", 400);
  if (!CLIENT_ID || !CLIENT_SECRET) return page("Not connected: GMAIL_CLIENT_ID and GMAIL_CLIENT_SECRET aren't set in Supabase's Edge Function secrets yet.", 500);
  const sql = db();
  try {
    await sql`select radar_private.mail_take(${state}, false)`;            // is the link still good? (not used up yet)
    const r = await fetch(GOOGLE_TOKEN, { method: "POST", headers: { "Content-Type": "application/x-www-form-urlencoded" },
      body: new URLSearchParams({ code, client_id: CLIENT_ID, client_secret: CLIENT_SECRET, redirect_uri: REDIRECT, grant_type: "authorization_code" }) });
    const t = await r.json().catch(() => ({}));
    if (!r.ok || !t.id_token) return page(`Not connected: Google didn't accept the sign-in (${t.error ?? r.status}). Open the link again to retry.`, 400);
    const c = jwtClaims(t.id_token), email = String(c.email ?? "").toLowerCase();
    if (c.aud !== CLIENT_ID || !["https://accounts.google.com", "accounts.google.com"].includes(String(c.iss))) return page("Not connected: the sign-in wasn't for Radar.", 400);
    if (email !== SENDER || !(c.email_verified === true || c.email_verified === "true"))
      return page(`Not connected: you signed in as ${email || "an unknown account"}. Radar can only send from ${SENDER}. Open the link again and choose ${SENDER} (in a private window if your browser is signed in to another Google account).`, 400);
    if (!String(t.scope ?? "").split(" ").includes(SCOPE_SEND))
      return page(`Not connected: Radar needs permission to send email. Open the link again and leave "Send email on your behalf" ticked.`, 400);
    if (!t.refresh_token)
      return page(`Not connected: Google didn't give Radar lasting permission. Signed in as ${SENDER}, remove "Radar" at myaccount.google.com/permissions, then open a new link from Radar.`, 400);
    const [{ by }] = await sql`select radar_private.mail_take(${state}, true) as by`;   // use the link up
    await sql`select radar_private.mail_save(${by}::uuid, ${email}, ${t.refresh_token}, ${String(t.scope ?? "")})`;
    return page(`Connected. Radar can now send the weekly update from ${SENDER}.\n\nYou can close this window. Nothing else is needed, and you don't need to keep this mailbox open.`);
  } catch (e) {
    const m = dbMessage(e); if (m) return page(`Not connected: ${m}`, STATUS[(e as { code: string }).code]);
    console.error(safe(e)); return page("Not connected: something went wrong on Radar's side. Please try again later.", 500);
  } finally { await sql.end(); }
}

Deno.serve(async req => {
  if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: cors(req) });
  if (req.method === "POST") return start(req);
  if (req.method === "GET") return finish(req);
  return json(req, { error: "Method not allowed" }, 405);
});
