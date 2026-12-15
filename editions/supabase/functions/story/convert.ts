// Turns a story from ADN's content API (Arc's story format, "ANS") into an RSS item shaped like the items in
// adn.com's section feeds, so the app reads it with the same code and it looks like every other story:
// EditionsCore's ADNFeed takes the photos, paragraphs and subheads from `content:encoded`.
//
// Plain functions with no Deno in them: the tests run them with Node (`node --test`), the function with Deno.

// deno-lint-ignore no-explicit-any
export type Ans = Record<string, any>;

export const site = "https://www.adn.com";

/** A story's address on adn.com, as the app writes it (`https://www.adn.com/<section>/…/2026/12/09/<slug>/`),
 *  from any way of writing it: http or https, with or without www, a query or fragment, the last slash. Only
 *  dated story addresses: nothing else on adn.com, and nothing anywhere else. */
export function storyAddress(raw: string): string | null {
  let url: URL;
  try {
    url = new URL(raw.trim());
  } catch {
    return null;
  }
  if (url.protocol !== "https:" && url.protocol !== "http:") return null;
  if (url.hostname !== "www.adn.com" && url.hostname !== "adn.com") return null;
  if (url.username || url.password || (url.port && url.port !== "443" && url.port !== "80")) return null;
  let path = url.pathname;
  if (!path.endsWith("/")) path += "/";
  if (path.length > 300) return null;
  if (!/^\/[a-z0-9-]+(\/[a-z0-9-]+)*\/\d{4}\/\d{2}\/\d{2}\/[a-z0-9-]+\/$/.test(path)) return null;
  return site + path;
}

/** The day in a story's address (…/2026/12/09/slug/), at midnight UTC in milliseconds; null if it has none. */
export function addressDay(address: string): number | null {
  const m = /\/(\d{4})\/(\d{2})\/(\d{2})\//.exec(address);
  if (!m) return null;
  const t = Date.UTC(Number(m[1]), Number(m[2]) - 1, Number(m[3]));
  return isNaN(t) ? null : t;
}

const day = 24 * 3600 * 1000;

/** How long a copy is used before it's fetched again: a month, wire stories too (the owner, Dec. 10, 2026: "It's
 *  ok to keep wire stories longer under our terms, let's make it a month"). A day for a story from the last
 *  month, which may still be updated or corrected, and for an address the content API didn't have. */
export function keepFor(address: string, status: string, now: number): number {
  if (status !== "ok") return day;
  const published = addressDay(address);
  return published !== null && now - published < 30 * day ? day : 30 * day;
}
/** The path the content API looks a story up by: `/politics/2026/12/09/<slug>/`. */
export function pathOf(address: string): string {
  return address.slice(site.length);
}

/** Text inside an element or attribute: `&`, `<`, `>` and `"` written as entities. Story text keeps its own
 *  markup this way, as in the feeds (`<p>Who &lt;a href=…&gt;`), and the app decodes it. */
export function escape(s: string): string {
  return s.replaceAll("&", "&amp;").replaceAll("<", "&lt;").replaceAll(">", "&gt;").replaceAll('"', "&quot;");
}

/** CDATA, split where the text itself has the end marker. */
export function cdata(s: string): string {
  return "<![CDATA[" + s.replaceAll("]]>", "]]]]><![CDATA[>") + "]]>";
}

const days = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"];
const months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];

/** "2026-12-10T03:51:47.747Z" as the feeds write dates: "Thu, 10 Dec 2026 03:51:47 +0000". */
export function rfc822(iso: string): string {
  const d = new Date(iso);
  if (isNaN(d.getTime())) return "";
  const two = (n: number) => String(n).padStart(2, "0");
  return `${days[d.getUTCDay()]}, ${two(d.getUTCDate())} ${months[d.getUTCMonth()]} ${d.getUTCFullYear()} ` +
    `${two(d.getUTCHours())}:${two(d.getUTCMinutes())}:${two(d.getUTCSeconds())} +0000`;
}

export type Picture = { src: string; caption: string; credit: string; width: number; height: number };

/** A photo's address on adn.com's resizer (full size, as in the feeds), its caption and credit and size. */
export function picture(el: Ans | undefined): Picture | null {
  if (!el || el.type !== "image") return null;
  const props = el.additional_properties ?? {};
  const original: string = typeof el.url === "string" ? el.url : "";
  let src = "";
  const resize = props.resizeUrl ?? props.fullSizeResizeUrl;
  if (typeof resize === "string" && resize.startsWith("/resizer/")) {
    src = site + resize;
  } else if (original && el.auth?.["1"]) {
    const file = original.split("/").pop() ?? "";
    src = `${site}/resizer/v2/${file}?auth=${el.auth["1"]}`;
  } else if (/^https:\/\/[a-z0-9.-]+\.arcpublishing\.com\//.test(original)) {
    src = original;
  }
  if (!src) return null;
  const by = (el.credits?.by ?? []).map((b: Ans) => b?.byline || b?.name).filter(Boolean);
  return {
    src,
    caption: typeof el.caption === "string" ? el.caption.trim() : "",
    credit: by.join(", "),
    width: Number(el.width) || 0,
    height: Number(el.height) || 0,
  };
}

/** As in the feeds, the caption as written, credit and all ("… (Bill Roth / ADN)"): the app finds the credit
 *  in its last parentheses. */
function img(p: Picture): string {
  const size = p.width > 0 && p.height > 0 ? ` height="${p.height}" width="${p.width}"` : "";
  return `<img src="${escape(p.src)}" alt="${escape(p.caption)}"${size}/>`;
}

/** The story's text as the feeds write it: photos as `<img>`, paragraphs as `<p>`, subheads as `<h2>`–`<h4>`.
 *  Lists and quotes become paragraphs; embeds keep their code in a paragraph, as in the feeds (the app leaves
 *  them out); video, galleries, dividers and links to other stories are left out (a gallery's photos are kept
 *  apart, `photos`). */
export function body(elements: Ans[] | undefined): string {
  let out = "";
  for (const el of elements ?? []) {
    switch (el?.type) {
      case "text":
      case "raw_html":
        if (typeof el.content === "string" && el.content.trim()) out += `<p>${escape(el.content)}</p>`;
        break;
      case "header": {
        if (typeof el.content !== "string" || !el.content.trim()) break;
        const level = Math.min(4, Math.max(2, Number(el.level) || 3));
        out += `<h${level}>${escape(el.content)}</h${level}>`;
        break;
      }
      case "image": {
        const p = picture(el);
        if (p) out += img(p);
        break;
      }
      case "list":
        out += body(el.items);
        break;
      case "quote":
        out += body(el.content_elements);
        if (typeof el.citation?.content === "string" && el.citation.content.trim()) {
          out += `<p>${escape("— " + el.citation.content)}</p>`;
        }
        break;
      case "correction":
        if (typeof el.text === "string" && el.text.trim()) out += `<p>${escape(el.text)}</p>`;
        break;
    }
  }
  return out;
}

/** The writers' names as the feeds write them: "Nancy Lord, David James". */
export function creator(ans: Ans): string {
  return (ans.credits?.by ?? [])
    .map((b: Ans) => (typeof b?.name === "string" && b.name.trim()) || (typeof b?.byline === "string" && b.byline.trim()) || "")
    .filter(Boolean)
    .join(", ");
}

/** The story's main photo, for the feeds' `media:content`: the app uses it when the text has no photo. */
export function promo(ans: Ans): Picture | null {
  const basic = ans.promo_items?.basic;
  if (basic?.type === "image") return picture(basic);
  return picture(basic?.promo_items?.basic);
}

/** A video in a story, for the phone's player (the owner, Dec. 11, 2026, feedback #94: "sometimes we have video
 *  in stories. Can you build a video player that pops up over top of the app to view it?"): its adaptive stream
 *  (`hls`), an MP4 of at most 720 lines for when that can't play, the picture shown before it plays, and how long
 *  it is. The feeds leave videos out. */
export type Video = { title: string; hls: string; mp4: string; poster: string; seconds: number; caption: string };

function secure(u: unknown): string {
  return typeof u === "string" && u.startsWith("https://") ? u : "";
}

/** One of the content API's videos, or null when it has nothing the phone can play. */
export function video(el: Ans | undefined): Video | null {
  if (el?.type !== "video") return null;
  const streams: Ans[] = Array.isArray(el.streams) ? el.streams : [];
  const bitrate = (s: Ans) => Number(s?.bitrate) || 0;
  const lines = (s: Ans) => Number(s?.height) || 0;
  const hls = streams.filter((s) => s?.stream_type === "ts" && /\.m3u8(\?|$)/.test(secure(s?.url)));
  // A master playlist (every size, the player picks), the biggest first; else the biggest playlist.
  const master = hls.filter((s) => /master\.m3u8/.test(s.url)).sort((a, b) => bitrate(b) - bitrate(a))[0];
  const best = master ?? [...hls].sort((a, b) => bitrate(b) - bitrate(a))[0];
  const mp4s = streams.filter((s) => s?.stream_type === "mp4" && secure(s?.url)).sort((a, b) => lines(b) - lines(a));
  const mp4 = mp4s.find((s) => lines(s) <= 720) ?? mp4s[mp4s.length - 1];
  const out: Video = {
    title: typeof el.headlines?.basic === "string" ? el.headlines.basic.trim() : "",
    hls: secure(best?.url),
    mp4: secure(mp4?.url),
    poster: secure(el.promo_image?.url) || secure(el.promo_items?.basic?.url),
    seconds: Math.round((Number(el.duration) || 0) / 1000),
    caption: typeof el.description?.basic === "string" ? el.description.basic.trim() : "",
  };
  return out.hls || out.mp4 ? out : null;
}

/** The story's videos: its lead video first, then those in its text, each once. */
export function videos(ans: Ans): Video[] {
  const els: Ans[] = [ans?.promo_items?.lead_art, ans?.promo_items?.basic,
    ...(Array.isArray(ans?.content_elements) ? ans.content_elements : [])];
  const seen = new Set<string>();
  const out: Video[] = [];
  for (const el of els) {
    const v = video(el);
    if (!v) continue;
    const key = typeof el._id === "string" ? el._id : v.hls || v.mp4;
    if (seen.has(key)) continue;
    seen.add(key);
    out.push(v);
  }
  return out;
}

/** A gallery's photos, in its order; none for anything else. */
export function gallery(el: Ans | undefined): Picture[] {
  if (el?.type !== "gallery" || !Array.isArray(el.content_elements)) return [];
  return el.content_elements.map(picture).filter((p: Picture | null): p is Picture => p !== null);
}

/** The photos of the story's galleries, which the feeds leave out (the owner, Dec. 12, 2026, feedback #100: "We
 *  need a way to view photo galleries like this"): its lead gallery first, then those in its text, each photo
 *  once. A gallery page is its own gallery. Fewer than two is no gallery. */
export function photos(ans: Ans): Picture[] {
  const els: Ans[] = [ans?.type === "gallery" ? ans : undefined, ans?.promo_items?.lead_art, ans?.promo_items?.basic,
    ...(Array.isArray(ans?.content_elements) ? ans.content_elements : [])];
  const seen = new Set<string>();
  const out: Picture[] = [];
  for (const el of els) {
    for (const p of gallery(el)) {
      if (seen.has(p.src)) continue;
      seen.add(p.src);
      out.push(p);
    }
  }
  return out.length >= 2 ? out : [];
}

/** What every item made since sections and tags came says at its end: a copy without it was made before, and is
 *  made again. */
export const format = "<!--editions:4-->";

/** A story's sections and tags, which adn.com's feeds leave out. `sections`: every section it's published to on
 *  adn.com, as paths ("/sports/high-school-sports"), its own section first; a story is often in more than the one
 *  its address names. `tags`: the editors' tags, which mark running events and series ("2026 elections"), not
 *  topics, and only some stories have (ADN, Dec. 15, 2026). */
export type Topics = { sections: string[]; tags: string[] };

export function topics(ans: Ans): Topics {
  const sections: string[] = [];
  const add = (s: Ans | undefined) => {
    const id = s?._id;
    if (typeof id !== "string" || !id.startsWith("/")) return;
    if (typeof s?._website === "string" && s._website !== "adn") return;
    const path = id.replace(/\/+$/, "");
    if (path && !sections.includes(path)) sections.push(path);
  };
  add(ans?.websites?.adn?.website_section);
  add(ans?.taxonomy?.primary_section);
  for (const s of Array.isArray(ans?.taxonomy?.sections) ? ans.taxonomy.sections : []) add(s);
  const tags: string[] = [];
  for (const t of Array.isArray(ans?.taxonomy?.tags) ? ans.taxonomy.tags : []) {
    const text = (typeof t?.text === "string" ? t.text : "").replace(/\s+/g, " ").trim();
    if (text && !tags.includes(text)) tags.push(text);
  }
  return { sections: sections.slice(0, 12), tags: tags.slice(0, 20) };
}

/** The sections and tags as RSS categories, which the phone's reader takes from any feed. */
function categories(t: Topics): string {
  return t.sections.map((s) => `<category domain="section">${escape(s)}</category>`).join("") +
    t.tags.map((s) => `<category domain="tag">${escape(s)}</category>`).join("");
}

/** The text of `escape`. */
function unescape(s: string): string {
  return s.replaceAll("&quot;", '"').replaceAll("&gt;", ">").replaceAll("&lt;", "<").replaceAll("&amp;", "&");
}

/** The sections and tags kept in an item (`item`). */
export function topicsOf(it: string): Topics {
  const of = (domain: string) =>
    [...it.matchAll(new RegExp(`<category domain="${domain}">([^<]*)</category>`, "g"))].map((m) => unescape(m[1]));
  return { sections: of("section"), tags: of("tag") };
}

/** The videos, kept with the item in a comment the phone's reader passes over. */
function videoNote(list: Video[]): string {
  if (list.length === 0) return "";
  // "--" can't be in a comment; JSON reads "-\u002d" as the same two characters.
  return `<!--videos:${JSON.stringify(list).replaceAll("--", "-\\u002d")}-->`;
}

/** A gallery's photos, kept with the item the same way. */
function photoNote(list: Picture[]): string {
  if (list.length === 0) return "";
  return `<!--photos:${JSON.stringify(list).replaceAll("--", "-\\u002d")}-->`;
}

function noted(it: string, name: string): any[] {
  const m = new RegExp(`<!--${name}:([\\s\\S]*?)-->`).exec(it);
  if (!m) return [];
  try {
    const list = JSON.parse(m[1]);
    return Array.isArray(list) ? list : [];
  } catch {
    return [];
  }
}

/** The videos kept in an item (`item`). */
export function videosOf(it: string): Video[] {
  return noted(it, "videos");
}

/** The gallery photos kept in an item (`item`). */
export function photosOf(it: string): Picture[] {
  return noted(it, "photos");
}

/** One story as an RSS item, or null for anything that isn't a published story or gallery (a video, a page). A
 *  gallery page is a story of its photos. */
export function item(ans: Ans): string | null {
  if (ans?.type !== "story" && ans?.type !== "gallery") return null;
  const path = ans.canonical_url || ans.website_url;
  if (typeof path !== "string") return null;
  const link = storyAddress(site + path);
  const title = ans.headlines?.basic;
  if (!link || typeof title !== "string" || !title.trim()) return null;
  const dek = ans.subheadlines?.basic || ans.description?.basic || "";
  const pics = photos(ans);
  const when = rfc822(ans.display_date || ans.first_publish_date || ans.publish_date || "");
  let out = `<item><title>${cdata(title)}</title><link>${escape(link)}</link>` +
    `<guid isPermaLink="true">${escape(link)}</guid><dc:creator>${cdata(creator(ans))}</dc:creator>` +
    `<description>${cdata(dek)}</description>`;
  if (when) out += `<pubDate>${when}</pubDate>`;
  out += categories(topics(ans));
  const text = ans.type === "gallery" ? "" : body(ans.content_elements);
  out += `<content:encoded>${cdata(text)}</content:encoded>`;
  const p = promo(ans) ?? pics[0] ?? null;
  if (p) {
    out += `<media:content type="image/jpeg" url="${escape(p.src)}">` +
      `<media:description type="plain">${cdata(p.caption)}</media:description>` +
      (p.credit ? `<media:credit role="author" scheme="urn:ebu">${escape(p.credit)}</media:credit>` : "") +
      `</media:content>`;
  }
  return out + videoNote(videos(ans)) + photoNote(pics) + format + "</item>";
}

/** Items in a feed the app's reader takes, like adn.com's own. */
export function feed(items: string[]): string {
  return `<?xml version="1.0" encoding="UTF-8"?><rss version="2.0" ` +
    `xmlns:content="http://purl.org/rss/1.0/modules/content/" xmlns:dc="http://purl.org/dc/elements/1.1/" ` +
    `xmlns:media="http://search.yahoo.com/mrss/"><channel><title>Anchorage Daily News</title>` +
    `<link>${site}</link>${items.join("")}</channel></rss>`;
}
