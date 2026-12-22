// Reads adn.com's RSS feeds for the archive. Plain functions, so Node can test them (parse.test.mjs).

export const base = "https://www.adn.com/arc/outboundfeeds/";
/** The feeds read every time. Each section's feed includes its subsections. */
export const sections = [
  "alaska-news", "politics", "business-economy", "nation-world", "sports", "opinions",
  "outdoors-adventure", "arts", "alaska-life", "visual", "alaska-journal",
];
/** A feed holds at most this many stories; a full one is hiding older stories its subsections still have. */
export const cap = 100;

export const always = [
  { name: "homepage", url: "https://pub.adn.news/mobile/adn-current-homepage.xml" },
  { name: "latest", url: `${base}rss/?outputType=xml` },
  ...sections.map(section),
];

export function section(path) {
  return { name: path, url: `${base}editions/${path}/` };
}

function tag(xml, name) {
  const m = xml.match(new RegExp(`<${name}(?:\\s[^>]*)?>([\\s\\S]*?)</${name}>`));
  if (!m) return null;
  const raw = m[1].trim();
  const cd = raw.match(/^<!\[CDATA\[([\s\S]*)\]\]>$/);
  return (cd ? cd[1] : raw).trim();
}

function date(s) {
  const t = s ? Date.parse(s) : NaN;
  return Number.isNaN(t) ? null : new Date(t).toISOString();
}

/** A feed: when it was built and its stories in order, each with its RSS item exactly as it came. */
export function parse(xml) {
  if (!/<rss[\s>]/.test(xml) || !/<\/rss>\s*$/.test(xml)) throw new Error("not a complete RSS feed");
  const items = [];
  // A story's HTML is inside CDATA, so skip over CDATA when looking for the item's end.
  for (const m of xml.matchAll(/<item>((?:<!\[CDATA\[[\s\S]*?\]\]>|[\s\S])*?)<\/item>/g)) {
    const item = m[1];
    const link = tag(item, "link");
    if (!link) continue;
    items.push({ link, title: tag(item, "title") ?? "", published: date(tag(item, "pubDate")), item });
  }
  return { built: date(tag(xml.split("<item>")[0], "lastBuildDate")), items };
}

/** The subsections of a section among its stories' addresses: "sports/hockey". */
export function subsections(path, items) {
  const out = new Set();
  for (const { link } of items) {
    const m = link.match(/^https:\/\/www\.adn\.com\/([a-z0-9-]+\/[a-z0-9-]+)\/\d{4}\/\d{2}\/\d{2}\//);
    if (m && m[1].startsWith(`${path}/`)) out.add(m[1]);
  }
  return [...out].sort();
}
