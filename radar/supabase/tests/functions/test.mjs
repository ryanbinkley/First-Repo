// End-to-end tests for the two email Edge Functions: each runs in Deno against a throwaway database (db.sh) and
// fake Supabase Auth / Google / Gmail endpoints (mock.mjs). Made-up people only.
//   RADAR_SUPABASE=$PWD/radar/supabase su postgres -c "bash -s" < radar/supabase/tests/functions/db.sh
//   DENO=/path/to/deno node radar/supabase/tests/functions/test.mjs
import { spawn, execFileSync } from "node:child_process";
import { start, seen, setGmailFail } from "./mock.mjs";
import { fileURLToPath } from "node:url";
const F = fileURLToPath(new URL("../../functions", import.meta.url)), DENO = process.env.DENO || "deno";
const live = new Set(); process.on("exit", () => live.forEach(p => p.kill())); process.on("uncaughtException", e => { console.error(e); process.exit(1); });
let fails = 0; const ok = (c, m) => { console.log((c ? "PASS " : "FAIL ") + m); if (!c) fails++; };
const psql = q => execFileSync("su", ["postgres", "-c", `psql -h /tmp/radar-mailtest-db -p 54331 -U postgres -d postgres -At -c "${q.replace(/"/g, '\\"')}"`]).toString().trim();
const env = { ...process.env, SUPABASE_URL: "http://127.0.0.1:9999", SUPABASE_DB_URL: "postgres://postgres@127.0.0.1:54331/postgres",
  GMAIL_CLIENT_ID: "cid", GMAIL_CLIENT_SECRET: "csecret", RADAR_SENDER: "radar@example.com",
  RADAR_TEST_GOOGLE_TOKEN_URL: "http://127.0.0.1:9999/token", RADAR_TEST_GMAIL_SEND_URL: "http://127.0.0.1:9999/gmail/send" };
async function fn(name, e = env) { const p = spawn(DENO, ["run", "--allow-net", "--allow-env", "--allow-read", "--allow-sys", F + `/${name}/index.ts`], { env: e, stdio: ["ignore", "pipe", "pipe"] });
  live.add(p); p.on("exit", () => live.delete(p));
  let log = ""; p.stdout.on("data", d => log += d); p.stderr.on("data", d => log += d);
  for (let i = 0; i < 100; i++) { try { await fetch("http://127.0.0.1:8000/", { method: "OPTIONS" }); return { p, log: () => log }; } catch { await new Promise(r => setTimeout(r, 200)); } }
  throw new Error("function didn't start: " + log); }
const stop = f => new Promise(r => { f.p.on("exit", () => setTimeout(r, 200)); f.p.kill(); });
const call = (method, path, { tok, body, headers } = {}) => fetch("http://127.0.0.1:8000" + path, { method, headers: { ...(tok ? { Authorization: "Bearer " + tok, apikey: "sb_publishable_x" } : {}), ...(body ? { "Content-Type": "application/json" } : {}), ...headers }, body: body ? JSON.stringify(body) : undefined })
  .then(async r => ({ status: r.status, type: r.headers.get("content-type"), cors: r.headers.get("access-control-allow-origin"), body: (r.headers.get("content-type") || "").includes("json") ? await r.json() : await r.text() }));

const mock = await start();
// ---------- gmail-connect ----------
let f = await fn("gmail-connect");
let r = await call("OPTIONS", "/", { headers: { "Access-Control-Request-Headers": "authorization, apikey, content-type, x-client-info, x-radar-via", Origin: "https://ryanbinkley.github.io" } });
ok(r.status === 204 && r.cors === "*", "preflight allows the browser");
r = await call("POST", "/", {}); ok(r.status === 401, "start needs a sign-in");
r = await call("POST", "/", { tok: "tok-editor" }); ok(r.status === 403 && /admin/.test(r.body.error), "editor can't connect: " + r.body.error);
r = await call("POST", "/", { tok: "tok-admin" }); ok(r.status === 200 && r.body.url.startsWith("https://accounts.google.com/o/oauth2/v2/auth?"), "admin gets a Google link");
const u = new URL(r.body.url), state = u.searchParams.get("state");
ok(u.searchParams.get("redirect_uri") === "http://127.0.0.1:9999/functions/v1/gmail-connect" && u.searchParams.get("access_type") === "offline" && u.searchParams.get("prompt") === "consent"
  && u.searchParams.get("login_hint") === "radar@example.com" && u.searchParams.get("scope").includes("gmail.send") && u.searchParams.get("client_id") === "cid", "link asks for offline gmail.send as radar@");
ok(!r.body.url.includes("csecret"), "link doesn't contain the client secret");
r = await call("GET", "/"); ok(r.status === 400 && r.type.startsWith("text/plain") && /Settings, Email/.test(r.body), "bare GET explains where to go");
r = await call("GET", "/?error=access_denied&state=" + state); ok(r.status === 400 && /access_denied/.test(r.body), "Cancel on Google: not connected");
r = await call("GET", `/?code=code-ok&state=bogus`); ok(r.status === 400 && /expired or was already used/.test(r.body), "unknown state refused");
r = await call("GET", `/?code=code-wrong&state=${state}`); ok(r.status === 400 && /someone@gmail.com/.test(r.body) && /radar@example.com/.test(r.body), "wrong Google account refused: " + r.body.split("\n")[2]);
r = await call("GET", `/?code=code-aud&state=${state}`); ok(r.status === 400 && /wasn't for Radar/.test(r.body), "token for another app refused");
r = await call("GET", `/?code=code-noscope&state=${state}`); ok(r.status === 400 && /Send email on your behalf/.test(r.body), "missing send permission refused");
r = await call("GET", `/?code=code-norefresh&state=${state}`); ok(r.status === 400 && /myaccount.google.com\/permissions/.test(r.body), "no refresh token explained");
ok(psql("select count(*) from radar_private.mail_sender") === "0", "nothing saved by failed attempts");
r = await call("GET", `/?code=code-ok&state=${state}`); ok(r.status === 200 && /^Radar\n\nConnected/.test(r.body), "right account: connected");
ok(psql("select email || '|' || refresh_token || '|' || connected_by_email from radar_private.mail_sender") === "radar@example.com|rt-code-ok|admin@example.com", "token saved with who connected it");
r = await call("GET", `/?code=code-ok&state=${state}`); ok(r.status === 400 && /already used/.test(r.body), "link works once");
ok(seen.auth.every(k => k === "sb_publishable_x"), "sign-in check passes the caller's API key through");
await stop(f);

// ---------- radar-send ----------
f = await fn("radar-send");
const png = "data:image/png;base64," + Buffer.from([0x89, 0x50, 0x4e, 0x47, 13, 10, 26, 10, 1, 2, 3]).toString("base64");
const mail = (to, extra = {}) => ({ to, subject: "Radar · week ending Dec 11: cash $731k", html: "<p>Héllo <img src=\"cid:chart@radar\"></p>", text: "Héllo", png, asOf: "2026-12-11", ...extra });
r = await call("POST", "/", { body: mail(["viewer@example.com"]) }); ok(r.status === 401, "send needs a sign-in");
r = await call("POST", "/", { tok: "tok-viewer", body: mail(["viewer@example.com"]) }); ok(r.status === 403, "viewer can't send");
r = await call("POST", "/", { tok: "tok-stranger", body: mail(["viewer@example.com"]) }); ok(r.status === 403, "non-member can't send");
r = await call("POST", "/", { tok: "tok-editor", body: mail(["viewer@example.com", "outsider@evil.example"]) }); ok(r.status === 400 && /outsider@evil.example/.test(r.body.error), "recipient outside Radar's list refused: " + r.body.error);
r = await call("POST", "/", { tok: "tok-editor", body: mail(["viewer@example.com>\r\nBcc: x@evil.example"]) }); ok(r.status === 400 && /Not an email address/.test(r.body.error), "header injection in an address refused");
r = await call("POST", "/", { tok: "tok-editor", body: mail(["viewer@example.com"], { png: "data:image/png;base64," + btoa("GIF89a....") }) }); ok(r.status === 400 && /PNG/.test(r.body.error), "non-PNG image refused");
r = await call("POST", "/", { tok: "tok-editor", body: mail([]) }); ok(r.status === 400, "no recipients refused");
ok(seen.sent.length === 0, "nothing sent so far");
r = await call("POST", "/", { tok: "tok-editor", body: mail(["Viewer@Example.com", "reader@example.org", "admin@example.com"], { subject: "Radar · week\r\nBcc: x@evil.example" }) });
ok(r.status === 200 && r.body.ok && r.body.id === "msg-1" && r.body.count === 3 && r.body.sender === "radar@example.com", "editor sends to Radar users + the list: " + JSON.stringify(r.body));
const raw = Buffer.from(seen.sent[0], "base64url").toString("utf8"), head = raw.split("\r\n\r\n")[0];
console.log(head.split("\r\n").map(l => "      " + l).join("\n"));
ok(/^From: "ADN Radar" <radar@example.com>$/m.test(head), "From is ADN Radar <radar@>");
ok(/^To: viewer@example.com, reader@example.org, admin@example.com$/m.test(head), "To lists the recipients (lower case)");
ok(/^Reply-To: editor@example.com$/m.test(head), "Reply-To is the person who sent it");
ok(!/^Bcc:/mi.test(head) && /^Subject: Radar \xc2?·? ?|^Subject: =\?UTF-8\?B\?/m.test(head), "subject can't add headers");
const subj = head.match(/^Subject: =\?UTF-8\?B\?(.+)\?=$/m); ok(subj && Buffer.from(subj[1], "base64").toString() === "Radar · week Bcc: x@evil.example", "subject encoded, line breaks removed");
ok(raw.includes("Content-ID: <chart@radar>") && raw.includes("multipart/related") && raw.includes("Content-Type: text/plain; charset=UTF-8"), "HTML, text and inline chart parts");
const htmlPart = raw.split("Content-Type: text/html; charset=UTF-8\r\nContent-Transfer-Encoding: base64\r\n\r\n")[1].split("\r\n\r\n")[0];
ok(Buffer.from(htmlPart.replace(/\r\n/g, ""), "base64").toString() === "<p>Héllo <img src=\"cid:chart@radar\"></p>", "HTML survives intact (UTF-8)");
ok(psql("select sent_by_email || '|' || sender || '|' || array_to_string(recipients, ',') || '|' || gmail_id || '|' || as_of || '|' || coalesce(error, 'ok') from public.email_sends") === "editor@example.com|radar@example.com|viewer@example.com,reader@example.org,admin@example.com|msg-1|2026-12-11|ok", "send logged");
const tokCall = seen.token[seen.token.length - 1]; ok(tokCall.grant_type === "refresh_token" && tokCall.refresh_token === "rt-code-ok", "used the stored refresh token");
setGmailFail(true); r = await call("POST", "/", { tok: "tok-admin", body: mail(["viewer@example.com"]) }); setGmailFail(false);
ok(r.status === 502 && /Invalid To header/.test(r.body.error), "Gmail error passed on: " + r.body.error);
ok(psql("select error from public.email_sends where error is not null") === "Gmail: Invalid To header", "Gmail failure logged");
// Google revoked the token: sending stops, status says reconnect
psql("update radar_private.mail_sender set refresh_token = 'rt-revoked'");
r = await call("POST", "/", { tok: "tok-editor", body: mail(["viewer@example.com"]) }); ok(r.status === 409 && r.body.reconnect && /connect it again/.test(r.body.error), "revoked token: asks for reconnect");
ok(psql("select coalesce(refresh_token, 'null') || '|' || problem from radar_private.mail_sender").startsWith("null|Google refused"), "token dropped, problem recorded");
r = await call("POST", "/", { tok: "tok-editor", body: mail(["viewer@example.com"]) }); ok(r.status === 409 && /isn't connected/.test(r.body.error), "then: not connected");
await stop(f);

// missing secrets: clear message
f = await fn("radar-send", { ...env, GMAIL_CLIENT_ID: "" });
r = await call("POST", "/", { tok: "tok-editor", body: mail(["viewer@example.com"]) }); ok(r.status === 500 && /GMAIL_CLIENT_ID/.test(r.body.error), "missing secret explained");
await stop(f);
mock.close(); console.log(fails ? `${fails} FAILED` : "ALL PASSED"); process.exit(fails ? 1 : 0);
