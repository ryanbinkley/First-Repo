// The feedback relay: the Feedback button's notes, from the phone to the private feedback repo on GitHub. The
// GitHub key stays here, among the function's secrets, so it's no longer inside the app, where a tester who dug it
// out could have read every note and changed the repo (docs/FEEDBACK.md). This can only add a note: its two files
// in notes/<id>/, never over one that's there, and an issue labeled "new". Nothing a phone sends sets labels,
// paths or who the note is from beyond what the note itself says; the reader ID of the guest sign-in it came with
// goes in the issue, checked here.
//
// POST {"feedback": the text of feedback.json, "screenshot": base64 JPEG or null}, signed in as the phone's guest
// (the same sign-in as its events). Answers {"issue": number}.
// GET: {"ready": true} once the secrets are set and the key reaches the repo (CI's TestFlight build asks).
//
// Settings (the function's secrets): FEEDBACK_GITHUB_TOKEN, a fine-grained GitHub key for the feedback repo alone
// (Contents and Issues, read and write); FEEDBACK_REPO, only to use another repo than ryanbinkley/editions-feedback.
// SUPABASE_URL is the project's own.

import { body, check, encode, filed, Refused, title } from "./note.ts";

const timeout = 15000;
const github = "https://api.github.com";

/** The reader ID of the phone's guest sign-in, checked with the project's sign-in service; null if it isn't one. */
async function reader(req: Request): Promise<string | null> {
  const auth = req.headers.get("authorization") ?? "";
  const key = req.headers.get("apikey") ?? "";
  if (!auth.startsWith("Bearer ") || !key) return null;
  const r = await fetch(`${Deno.env.get("SUPABASE_URL")}/auth/v1/user`, {
    headers: { authorization: auth, apikey: key },
    signal: AbortSignal.timeout(timeout),
  }).catch(() => null);
  if (!r?.ok) {
    await r?.body?.cancel();
    return null;
  }
  const user = await r.json().catch(() => null) as { id?: unknown } | null;
  return typeof user?.id === "string" ? user.id : null;
}

function settings(): { token: string; repo: string } | null {
  const token = (Deno.env.get("FEEDBACK_GITHUB_TOKEN") ?? "").trim();
  const repo = (Deno.env.get("FEEDBACK_REPO") || "ryanbinkley/editions-feedback").trim();
  return token && /^[\w.-]+\/[\w.-]+$/.test(repo) ? { token, repo } : null;
}

async function call(token: string, path: string, method: string, payload?: unknown): Promise<Response | null> {
  return await fetch(`${github}/${path}`, {
    method,
    headers: {
      authorization: `Bearer ${token}`,
      accept: "application/vnd.github+json",
      "x-github-api-version": "2022-11-28",
      "user-agent": "adn-editions-feedback-relay",
      ...(payload === undefined ? {} : { "content-type": "application/json" }),
    },
    body: payload === undefined ? undefined : JSON.stringify(payload),
    signal: AbortSignal.timeout(timeout),
  }).catch(() => null);
}

/** One file of the note. True if it was there already, from an earlier try that got this far (422; never replaced). */
async function put(token: string, repo: string, path: string, content: string, message: string): Promise<boolean> {
  const r = await call(token, `repos/${repo}/contents/${path}`, "PUT", { message, content });
  await r?.body?.cancel();
  if (!r || ![200, 201, 422].includes(r.status)) throw new Refused(502, `GitHub answered ${r?.status ?? 0} for ${path}`);
  return r.status === 422;
}

/** The issue of a note sent before, among the 100 newest; null if that try never got to filing one. */
async function already(token: string, repo: string, id: string): Promise<number | null> {
  const r = await call(token, `repos/${repo}/issues?state=all&sort=created&direction=desc&per_page=100`, "GET");
  if (r?.status !== 200) {
    await r?.body?.cancel();
    throw new Refused(502, `GitHub answered ${r?.status ?? 0} for the issues`);
  }
  return filed(id, await r.json());
}

/** Whether the key reaches the repo: asked at most every ten minutes per instance. */
let checked: { at: number; ready: boolean } | null = null;
async function ready(): Promise<boolean> {
  if (checked && Date.now() - checked.at < 600_000) return checked.ready;
  const s = settings();
  let ok = false;
  if (s) {
    const r = await call(s.token, `repos/${s.repo}`, "GET");
    await r?.body?.cancel();
    ok = r?.status === 200;
  }
  checked = { at: Date.now(), ready: ok };
  return ok;
}

function answer(status: number, payload: unknown): Response {
  return new Response(JSON.stringify(payload), { status, headers: { "content-type": "application/json" } });
}

Deno.serve(async (req) => {
  if (req.method === "GET") return answer(200, { ready: await ready() });
  if (req.method !== "POST") return answer(405, { error: "POST a note" });
  const who = await reader(req);
  if (!who) return answer(401, { error: "not signed in" });
  const s = settings();
  if (!s) return answer(503, { error: "the relay isn't set up" });
  try {
    const { note, json, screenshot } = check(await req.json().catch(() => null));
    const folder = `notes/${note.id}`;
    if (screenshot) await put(s.token, s.repo, `${folder}/screen.jpg`, encode(screenshot), `Screenshot for ${note.id}`);
    const by = note.from ? note.from : `phone ${note.phone}`;
    const again = await put(s.token, s.repo, `${folder}/feedback.json`, encode(new TextEncoder().encode(json)),
      `Note ${note.id} from ${by}`);
    const before = again ? await already(s.token, s.repo, note.id) : null;
    if (before !== null) return answer(201, { issue: before });
    const r = await call(s.token, `repos/${s.repo}/issues`, "POST", {
      title: title(note),
      body: body(note, s.repo, screenshot !== null, who),
      labels: ["new"],
    });
    const issue = r?.status === 201 ? await r.json().catch(() => null) as { number?: unknown } | null : null;
    if (!r || typeof issue?.number !== "number") {
      await r?.body?.cancel().catch(() => {});
      throw new Refused(502, `GitHub answered ${r?.status ?? 0} for the issue`);
    }
    return answer(201, { issue: issue.number });
  } catch (e) {
    if (e instanceof Refused) return answer(e.status, { error: e.message });
    console.error(e);
    return answer(500, { error: "the relay failed" });
  }
});
