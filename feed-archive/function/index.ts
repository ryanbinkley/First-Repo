// The feed archive: saves adn.com's RSS feeds once a day (sql/archive.sql schedules it). It answers only to a
// caller with the key kept in the project's vault. It returns counts, never story text.

import postgres from "npm:postgres@3.4.5";
import { always, cap, parse, section, subsections } from "./parse.mjs";

type Item = { link: string; title: string; published: string | null; item: string };
type Feed = { name: string; built: string | null; items: Item[] };

const sql = postgres(Deno.env.get("SUPABASE_DB_URL") ?? "", { prepare: false, max: 1, idle_timeout: 20 });

async function read(f: { name: string; url: string }): Promise<Feed> {
  for (let attempt = 1; ; attempt++) {
    try {
      const r = await fetch(f.url, { signal: AbortSignal.timeout(20000) });
      if (!r.ok) {
        await r.body?.cancel();
        throw new Error(`HTTP ${r.status}`);
      }
      return { name: f.name, ...parse(await r.text()) };
    } catch (e) {
      if (attempt === 2) throw new Error(`${f.name}: ${e instanceof Error ? e.message : e}`);
    }
  }
}

/** A few at a time, to go easy on adn.com. */
async function readAll(list: { name: string; url: string }[], errors: string[]): Promise<Feed[]> {
  const out: Feed[] = [];
  for (let i = 0; i < list.length; i += 4) {
    for (const r of await Promise.allSettled(list.slice(i, i + 4).map(read))) {
      if (r.status === "fulfilled") out.push(r.value);
      else errors.push(r.reason.message);
    }
  }
  return out;
}

async function save(): Promise<Record<string, unknown>> {
  const [run] = await sql`insert into feed_archive.runs default values returning id`;
  const errors: string[] = [];
  try {
    const feeds = await readAll(always, errors);
    const more = feeds.filter((f) => f.items.length >= cap).flatMap((f) => subsections(f.name, f.items));
    feeds.push(...await readAll([...new Set(more)].map(section), errors));

    let added = 0;
    for (const f of feeds) {
      const [r] = await sql`select feed_archive.save_feed(${run.id}, ${f.name}, ${f.built}, ${sql.json(f.items)}) as n`;
      added += r.n;
    }
    await sql`update feed_archive.runs set finished_at = now(), feeds = ${feeds.length}, new_versions = ${added},
      errors = ${errors} where id = ${run.id}`;
    return { run: run.id, feeds: feeds.length, new_versions: added, errors };
  } catch (e) {
    errors.push(e instanceof Error ? e.message : String(e));
    await sql`update feed_archive.runs set errors = ${errors} where id = ${run.id}`;
    throw e;
  }
}

Deno.serve(async (req) => {
  if (req.method !== "POST") return new Response("POST only", { status: 405 });
  const [key] = await sql`select decrypted_secret as s from vault.decrypted_secrets where name = 'feed_archive_key'`;
  if (!key?.s || req.headers.get("x-archive-key") !== key.s) return new Response("Not allowed", { status: 401 });
  try {
    return Response.json(await save());
  } catch (e) {
    console.error(e);
    return new Response("The save failed; see feed_archive.runs", { status: 500 });
  }
});
