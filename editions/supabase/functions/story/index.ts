// The story service: adn.com stories a story links to that the phone doesn't have (older than the section
// feeds' four weeks, or in a section it didn't fetch), from ADN's content API, as RSS items shaped like the
// feeds' (convert.ts). The phone asks while the reader is in the story that links to them, so a tap on the
// link opens the story in the app, in the app's own format (the owner, Dec. 10, 2026: "I like on the fly …
// Especially if we load the stories while the user is reading, that will cover the processing time").
//
// POST {"urls": ["https://www.adn.com/…/2026/12/09/…/", …]}, signed in as the phone's guest (the same sign-in
// as its events). Answers an RSS feed with the stories it found; one it can't find, or that isn't a story, is
// left out. Each story is kept (stories.copies) and fetched again when the copy is a day old.
//
// Settings (the function's secrets): ARC_CONTENT_API, the content API's story address (".../content/v4/"), and
// ARC_API_TOKEN, its read-only key, both from ADN. SUPABASE_URL and SUPABASE_DB_URL are the project's own.

import postgres from "npm:postgres@3.4.5";
import { feed, item, pathOf, storyAddress } from "./convert.ts";

/** At most this many stories in one request: a story's links. */
const most = 12;
/** A copy is fetched again when it's older than this. */
const freshFor = 24 * 3600 * 1000;
/** The content API's answer, at most (ms). */
const timeout = 8000;

const sql = postgres(Deno.env.get("SUPABASE_DB_URL") ?? "", { prepare: false, max: 3, idle_timeout: 20 });

type Copy = { address: string; status: string; item: string | null; fetched_at: Date };
type Found = { address: string; status: "ok" | "missing" | "not_story"; item: string | null };

/** The phone's guest sign-in, checked with the project's sign-in service (the key and token it sent). */
async function signedIn(req: Request): Promise<boolean> {
  const auth = req.headers.get("authorization") ?? "";
  const key = req.headers.get("apikey") ?? "";
  if (!auth.startsWith("Bearer ") || !key) return false;
  const r = await fetch(`${Deno.env.get("SUPABASE_URL")}/auth/v1/user`, {
    headers: { authorization: auth, apikey: key },
    signal: AbortSignal.timeout(timeout),
  }).catch(() => null);
  await r?.body?.cancel();
  return r?.ok ?? false;
}

/** One story from the content API; null when it doesn't answer (tried again next time). */
async function fetchStory(address: string, contentAPI: string, token: string): Promise<Found | null> {
  const url = new URL(contentAPI);
  url.searchParams.set("website", "adn");
  url.searchParams.set("website_url", pathOf(address));
  const r = await fetch(url, {
    headers: { authorization: `Bearer ${token}` },
    signal: AbortSignal.timeout(timeout),
  }).catch(() => null);
  if (!r) return null;
  if (r.status === 404) {
    await r.body?.cancel();
    return { address, status: "missing", item: null };
  }
  if (!r.ok) {
    await r.body?.cancel();
    return null;
  }
  const ans = await r.json().catch(() => null);
  const it = ans ? item(ans) : null;
  // A story the content API knows under another address (moved) is left to the browser.
  const same = it !== null && it.includes(`<link>${address}</link>`);
  return same ? { address, status: "ok", item: it } : { address, status: "not_story", item: null };
}

function answer(status: number, body: string, type = "text/plain; charset=utf-8"): Response {
  return new Response(body, { status, headers: { "content-type": type, "cache-control": "private, no-store" } });
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return answer(405, "POST only");
  if (!(await signedIn(req))) return answer(401, "Sign in first");
  const contentAPI = Deno.env.get("ARC_CONTENT_API");
  const token = Deno.env.get("ARC_API_TOKEN");
  if (!contentAPI?.startsWith("https://") || !token) return answer(503, "The story service isn't set up yet");

  const asked = await req.json().then((b) => (Array.isArray(b?.urls) ? b.urls : [])).catch(() => []);
  const addresses = [...new Set(asked.filter((u: unknown) => typeof u === "string").map(storyAddress))]
    .filter((a): a is string => a !== null)
    .slice(0, most);
  if (addresses.length === 0) return answer(400, "No adn.com story addresses");

  const kept: Copy[] = await sql`
    select address, status, item, fetched_at from stories.copies where address in ${sql(addresses)}`;
  const now = Date.now();
  const fresh = new Map(kept.filter((c) => now - c.fetched_at.getTime() < freshFor).map((c) => [c.address, c]));
  const stale = new Map(kept.map((c) => [c.address, c]));

  // The rest from the content API, all at once (a story's links, at most 12).
  const fetched = (await Promise.all(addresses.filter((a) => !fresh.has(a)).map((a) => fetchStory(a, contentAPI, token))))
    .filter((f): f is Found => f !== null);
  if (fetched.length > 0) {
    await sql`
      insert into stories.copies ${sql(fetched, "address", "status", "item")}
      on conflict (address) do update
        set status = excluded.status, item = excluded.item, fetched_at = now()`;
  }
  await sql`
    update stories.copies set asked_at = now(), asks = asks + 1 where address in ${sql(addresses)}`;
  // Copies no one has asked for in 30 days go, now and then.
  if (Math.random() < 0.02) await sql`delete from stories.copies where asked_at < now() - interval '30 days'`;

  const found = new Map<string, string | null>();
  for (const f of fetched) found.set(f.address, f.item);
  const items = addresses
    .map((a) => (found.has(a) ? found.get(a) : (fresh.get(a) ?? stale.get(a))?.item) ?? null)
    .filter((it): it is string => it !== null);
  return answer(200, feed(items), "application/rss+xml; charset=utf-8");
});
