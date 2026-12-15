// Radar · radar-send: sends the weekly update from Radar's own address (radar@adn.com) through Gmail.
//
//   POST (from Radar's Publish dialog, signed in) { to: [emails], subject, html, text, png?, asOf? }
//
// Checks: the caller is a Radar editor or admin; every recipient is a Radar user or on Radar's email list; at most
// 10 sends an hour. The email comes From "ADN Radar" <radar@adn.com>, with Reply-To set to the person who sent it.
// Every send (and failure) is logged in public.email_sends.
//
// Deploy with JWT verification OFF (this function checks the Radar sign-in itself).
// Edge Function secrets: GMAIL_CLIENT_ID, GMAIL_CLIENT_SECRET. Optional: RADAR_FROM_NAME (default "ADN Radar").
// Needs migration 21 and a connection made with the gmail-connect function.
import postgres from "npm:postgres@3.4.5";

const env = (k: string, d = "") => Deno.env.get(k) ?? d;
const SUPABASE_URL = env("SUPABASE_URL").replace(/\/$/, "");
const CLIENT_ID = env("GMAIL_CLIENT_ID").trim(), CLIENT_SECRET = env("GMAIL_CLIENT_SECRET").trim();
const FROM_NAME = env("RADAR_FROM_NAME", "ADN Radar");
const GOOGLE_TOKEN = env("RADAR_TEST_GOOGLE_TOKEN_URL", "https://oauth2.googleapis.com/token");                          // overrides for
const GMAIL_SEND = env("RADAR_TEST_GMAIL_SEND_URL", "https://gmail.googleapis.com/gmail/v1/users/me/messages/send");   // local tests only

const cors = (req: Request) => ({
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Access-Control-Allow-Headers": req.headers.get("access-control-request-headers") ?? "authorization, x-client-info, apikey, content-type",
});
const json = (req: Request, body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { ...cors(req), "Content-Type": "application/json" } });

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

// ---- the email itself (MIME), built here so headers can't be tampered with ----
const b64 = (bytes: Uint8Array) => { let s = ""; for (let i = 0; i < bytes.length; i += 0x8000) s += String.fromCharCode(...bytes.subarray(i, i + 0x8000)); return btoa(s); };
const utf8 = (s: string) => new TextEncoder().encode(s);
const wrap = (s: string) => s.replace(/.{1,76}/g, "$&\r\n").trimEnd();
const word = (s: string) => /^[\x20-\x7e]*$/.test(s) ? s : `=?UTF-8?B?${b64(utf8(s))}?=`;
const phrase = (s: string) => /^[\x20-\x7e]*$/.test(s) ? `"${s.replace(/["\\]/g, "\\$&")}"` : word(s);

function mime(o: { from: string; to: string[]; replyTo: string; subject: string; html: string; text: string; png: Uint8Array | null }) {
  const id = crypto.randomUUID().replace(/-/g, ""), A = `radar-alt-${id}`, B = `radar-rel-${id}`;
  return [
    `From: ${phrase(FROM_NAME)} <${o.from}>`, `To: ${o.to.join(", ")}`, ...(o.replyTo ? [`Reply-To: ${o.replyTo}`] : []),
    `Subject: ${word(o.subject)}`, `Date: ${new Date().toUTCString().replace("GMT", "+0000")}`, "MIME-Version: 1.0",
    `Content-Type: multipart/alternative; boundary="${A}"`, "",
    `--${A}`, "Content-Type: text/plain; charset=UTF-8", "Content-Transfer-Encoding: base64", "", wrap(b64(utf8(o.text))), "",
    `--${A}`, `Content-Type: multipart/related; boundary="${B}"; type="text/html"`, "",
    `--${B}`, "Content-Type: text/html; charset=UTF-8", "Content-Transfer-Encoding: base64", "", wrap(b64(utf8(o.html))), "",
    ...(o.png ? [`--${B}`, 'Content-Type: image/png; name="radar-chart.png"', "Content-Transfer-Encoding: base64", "Content-ID: <chart@radar>",
      'Content-Disposition: inline; filename="radar-chart.png"', "", wrap(b64(o.png)), ""] : []),
    `--${B}--`, "", `--${A}--`, ""].join("\r\n");
}

// ---- what Radar sent us ----
const EMAIL = /^[^@\s<>",;:()\[\]\\]+@[^@\s<>",;:()\[\]\\]+\.[^@\s<>",;:()\[\]\\]+$/;
function readBody(b: Record<string, unknown>) {
  const to = Array.isArray(b.to) ? [...new Set(b.to.map(x => String(x).trim().toLowerCase()))] : [];
  if (!to.length) throw "Pick at least one person to send to.";
  if (to.length > 100) throw "Too many recipients (100 at most).";
  const bad = to.filter(x => !EMAIL.test(x)); if (bad.length) throw `Not an email address: ${bad.join(", ")}`;
  const subject = String(b.subject ?? "").replace(/[\r\n\t]+/g, " ").trim();
  if (!subject || subject.length > 300) throw "The subject is missing or too long.";
  const html = String(b.html ?? ""), text = String(b.text ?? "");
  if (!html || html.length > 2_000_000 || text.length > 500_000) throw "The email is empty or too large.";
  let png: Uint8Array | null = null;
  if (b.png) {
    const s = String(b.png).replace(/^data:image\/png;base64,/, "");
    if (s.length > 4_000_000) throw "The chart image is too large.";
    try { png = Uint8Array.from(atob(s), c => c.charCodeAt(0)); } catch { throw "The chart image isn't readable."; }
    if (png[0] !== 0x89 || png[1] !== 0x50 || png[2] !== 0x4e || png[3] !== 0x47) throw "The chart image isn't a PNG.";
  }
  const asOf = /^\d{4}-\d{2}-\d{2}$/.test(String(b.asOf ?? "")) ? String(b.asOf) : null;
  return { to, subject, html, text, png, asOf };
}

Deno.serve(async req => {
  if (req.method === "OPTIONS") return new Response(null, { status: 204, headers: cors(req) });
  if (req.method !== "POST") return json(req, { error: "Method not allowed" }, 405);
  if (!CLIENT_ID || !CLIENT_SECRET) return json(req, { error: "GMAIL_CLIENT_ID and GMAIL_CLIENT_SECRET aren't set in Supabase's Edge Function secrets yet." }, 500);
  const who = await caller(req);
  if (!who) return json(req, { error: "Please sign in to Radar again." }, 401);
  let m: ReturnType<typeof readBody>;
  try { m = readBody(await req.json()); } catch (e) { return json(req, { error: typeof e === "string" ? e : "Radar sent something unreadable." }, 400); }

  const sql = db();
  let sender = "", by = "";
  const log = (gmailId: string | null, error: string | null) =>
    sql`select radar_private.mail_log(${who.id}::uuid, ${by || who.email}, ${sender}, ${m.to}::text[], ${m.subject}, ${m.asOf}::date, ${gmailId}, ${error})`.catch(e => console.error("log", safe(e)));
  try {
    let row;
    try { [row] = await sql`select * from radar_private.mail_for_send(${who.id}::uuid, ${m.to}::text[])`; }
    catch (e) {
      const code = (e as { code?: string }).code ?? "";
      if (STATUS[code]) return json(req, { error: (e as Error).message }, STATUS[code]);
      console.error(safe(e)); return json(req, { error: "Radar couldn't check the send. Has SQL step 21 been run in Supabase?" }, 500);
    }
    sender = row.sender; by = row.sent_by_email;

    // a short-lived Gmail key from the stored refresh token
    const t = await fetch(GOOGLE_TOKEN, { method: "POST", headers: { "Content-Type": "application/x-www-form-urlencoded" },
      body: new URLSearchParams({ client_id: CLIENT_ID, client_secret: CLIENT_SECRET, refresh_token: row.refresh_token, grant_type: "refresh_token" }) });
    const tk = await t.json().catch(() => ({}));
    if (!t.ok || !tk.access_token) {
      if (tk.error === "invalid_grant") {
        await sql`select radar_private.mail_broken(${`Google refused Radar's access to ${sender} (it may have been removed, or the password changed). An admin needs to connect it again.`})`;
        await log(null, "Google refused the connection (invalid_grant)");
        return json(req, { error: `Google refused Radar's access to ${sender}. An admin needs to connect it again in Settings, Email. Nothing was sent.`, reconnect: true }, 409);
      }
      await log(null, `Google sign-in failed: ${tk.error ?? t.status}`);
      return json(req, { error: `Couldn't reach Gmail (${tk.error ?? t.status}). Nothing was sent; please try again.` }, 502);
    }

    const raw = b64(utf8(mime({ from: sender, to: m.to, replyTo: by, subject: m.subject, html: m.html, text: m.text, png: m.png })))
      .replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
    const g = await fetch(GMAIL_SEND, { method: "POST", headers: { Authorization: `Bearer ${tk.access_token}`, "Content-Type": "application/json" }, body: JSON.stringify({ raw }) });
    const gr = await g.json().catch(() => ({}));
    if (!g.ok) {
      const why = gr?.error?.message ?? String(g.status);
      await log(null, `Gmail: ${why}`);
      return json(req, { error: `Gmail didn't send it: ${why}` }, 502);
    }
    await log(gr.id ?? null, null);
    return json(req, { ok: true, id: gr.id ?? null, sender, count: m.to.length });
  } catch (e) {
    console.error(safe(e)); await log(null, "Radar error: " + String((e as Error).message ?? e).slice(0, 200));
    return json(req, { error: "Something went wrong on Radar's side. It may not have been sent; check the log before trying again." }, 500);
  } finally { await sql.end(); }
});
