// The story service: adn.com stories a story links to that the phone doesn't have (older than the section
// feeds' four weeks, or in a section it didn't fetch), from ADN's content API, as RSS items shaped like the
// feeds' (convert.ts). The phone asks while the reader is in the story that links to them, so a tap on the
// link opens the story in the app, in the app's own format (the owner, Dec. 10, 2026: "I like on the fly …
// Especially if we load the stories while the user is reading, that will cover the processing time").
//
// POST {"urls": ["https://www.adn.com/…/2026/12/09/…/", …]}, signed in as the phone's guest (the same sign-in
// as its events). Answers an RSS feed with the stories it found; one it can't find, or that isn't a story, is
// left out. Each story is kept (stories.copies) and used for a month (`keepFor`).
//
// POST {"videos": [addresses]}: the videos in those stories, which the feeds leave out, for the phone's player
// (the owner, Dec. 11, 2026, feedback #94). Answers {"videos": {address: [video, …]}} with the stories that have
// any (convert.ts's `Video`). The phone asks for its edition's stories when it makes the edition, and for a story
// it opens. The same copies: one made before videos came is made again (`format`). The answer also carries the
// photos of each story's galleries, which the feeds leave out too (feedback #100): {"videos": {…}, "photos":
// {address: [photo, …]}} (convert.ts's `Picture`), for the stories that have a gallery, and each story's sections and
// tags (convert.ts's `Topics`), which the feeds leave out as well: "topics": {address: {"sections": […], "tags":
// […]}}. The phone asks about the stories in its feed, so it knows them before it makes an edition.
//
// Settings (the function's secrets): ARC_CONTENT_API, the content API's story address (".../content/v4/"), and
// ARC_API_TOKEN, its read-only key, both from ADN. SUPABASE_URL and SUPABASE_DB_URL are the project's own.

import postgres from "npm:postgres@3.4.5";
import { feed, format, item, keepFor, pathOf, photosOf, storyAddress, topicsOf, videosOf } from "./convert.ts";

/** At most this many stories in one request: a story's links, or an edition's stories (a Daily Edition's 16). */
const most = 12;
const mostVideos = 20;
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

  const body = await req.json().catch(() => null);
  const forVideos = Array.isArray(body?.videos);
  const asked: unknown[] = forVideos ? body.videos : Array.isArray(body?.urls) ? body.urls : [];
  const addresses = [...new Set(asked.filter((u): u is string => typeof u === "string").map(storyAddress))]
    .filter((a): a is string => a !== null)
    .slice(0, forVideos ? mostVideos : most);
  if (addresses.length === 0) return answer(400, "No adn.com story addresses");

  const kept: Copy[] = await sql`
    select address, status, item, fetched_at from stories.copies where address in ${sql(addresses)}`;
  const now = Date.now();
  const current = (c: Copy) =>
    now - c.fetched_at.getTime() < keepFor(c.address, c.status, now) && (c.item === null || c.item.includes(format));
  const fresh = new Map(kept.filter(current).map((c) => [c.address, c]));
  const stale = new Map(kept.map((c) => [c.address, c]));

  // The rest from the content API, all at once (at most 12 links, or an edition of 20 for videos).
  const fetched = (await Promise.all(addresses.filter((a) => !fresh.has(a)).map((a) => fetchStory(a, contentAPI, token))))
    .filter((f): f is Found => f !== null);
  if (fetched.length > 0) {
    await sql`
      insert into stories.copies ${sql(fetched, "address", "status", "item")}
      on conflict (address) do update
        set status = excluded.status, item = excluded.item, fetched_at = now()`;
  }
  // `asks` counts the times a story was wanted to read; asking for videos only keeps the copy.
  if (forVideos) {
    await sql`update stories.copies set asked_at = now() where address in ${sql(addresses)}`;
  } else {
    await sql`update stories.copies set asked_at = now(), asks = asks + 1 where address in ${sql(addresses)}`;
  }
  // Copies no one has asked for in 30 days go, now and then.
  if (Math.random() < 0.02) await sql`delete from stories.copies where asked_at < now() - interval '30 days'`;

  const found = new Map<string, string | null>();
  for (const f of fetched) found.set(f.address, f.item);
  const itemOf = (a: string) => (found.has(a) ? found.get(a) : (fresh.get(a) ?? stale.get(a))?.item) ?? null;
  if (forVideos) {
    const videos: Record<string, unknown> = {};
    const photos: Record<string, unknown> = {};
    const topics: Record<string, unknown> = {};
    for (const a of addresses) {
      const it = itemOf(a) ?? "";
      const list = videosOf(it);
      if (list.length > 0) videos[a] = list;
      const pics = photosOf(it);
      if (pics.length > 0) photos[a] = pics;
      const t = topicsOf(it);
      if (t.sections.length > 0 || t.tags.length > 0) topics[a] = t;
    }
    return answer(200, JSON.stringify({ videos, photos, topics }), "application/json; charset=utf-8");
  }
  const items = addresses.map(itemOf).filter((it): it is string => it !== null);
  return answer(200, feed(items), "application/rss+xml; charset=utf-8");
});
