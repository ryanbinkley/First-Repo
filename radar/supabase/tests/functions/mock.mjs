// Fake Supabase Auth + Google token endpoint + Gmail send, on port 9999. Records what it received.
import http from "node:http";
const users = { "tok-admin": ["00000000-0000-0000-0000-00000000000a", "admin@example.com"], "tok-editor": ["00000000-0000-0000-0000-00000000000e", "editor@example.com"],
  "tok-viewer": ["00000000-0000-0000-0000-00000000000f", "viewer@example.com"], "tok-stranger": ["00000000-0000-0000-0000-00000000000b", "stranger@example.com"] };
const b64u = o => Buffer.from(JSON.stringify(o)).toString("base64url");
const idt = c => `${b64u({ alg: "RS256" })}.${b64u(c)}.sig`;
export const seen = { token: [], sent: [], auth: [] };
export let gmailFail = false; export const setGmailFail = v => { gmailFail = v; };
export function start() { return new Promise(res => { const s = http.createServer((req, rsp) => { let body = ""; req.on("data", d => body += d); req.on("end", () => {
  const send = (code, obj) => { rsp.writeHead(code, { "Content-Type": "application/json" }); rsp.end(JSON.stringify(obj)); };
  if (req.url === "/auth/v1/user") { const t = (req.headers.authorization || "").replace(/^Bearer /, ""); seen.auth.push(req.headers.apikey);
    return users[t] ? send(200, { id: users[t][0], email: users[t][1] }) : send(401, { msg: "bad jwt" }); }
  if (req.url === "/token") { const p = Object.fromEntries(new URLSearchParams(body)); seen.token.push(p);
    if (p.client_id !== "cid" || p.client_secret !== "csecret") return send(401, { error: "invalid_client" });
    if (p.grant_type === "authorization_code") {
      if (p.redirect_uri !== "http://127.0.0.1:9999/functions/v1/gmail-connect") return send(400, { error: "redirect_uri_mismatch" });
      const email = { "code-ok": "radar@example.com", "code-wrong": "someone@gmail.com", "code-noscope": "radar@example.com", "code-norefresh": "radar@example.com", "code-aud": "radar@example.com" }[p.code];
      if (!email) return send(400, { error: "invalid_grant" });
      return send(200, { access_token: "at", id_token: idt({ iss: "https://accounts.google.com", aud: p.code === "code-aud" ? "other" : "cid", email, email_verified: true }),
        scope: p.code === "code-noscope" ? "openid https://www.googleapis.com/auth/userinfo.email" : "openid https://www.googleapis.com/auth/userinfo.email https://www.googleapis.com/auth/gmail.send",
        ...(p.code === "code-norefresh" ? {} : { refresh_token: "rt-" + p.code }) }); }
    if (p.grant_type === "refresh_token") return p.refresh_token === "rt-code-ok" ? send(200, { access_token: "gmail-at" }) : send(400, { error: "invalid_grant" });
    return send(400, { error: "unsupported_grant_type" }); }
  if (req.url === "/gmail/send") { if (req.headers.authorization !== "Bearer gmail-at") return send(401, { error: { message: "bad token" } });
    if (gmailFail) return send(400, { error: { message: "Invalid To header" } });
    seen.sent.push(JSON.parse(body).raw); return send(200, { id: "msg-" + seen.sent.length }); }
  send(404, {}); }); }); s.listen(9999, "127.0.0.1", () => res(s)); }); }
