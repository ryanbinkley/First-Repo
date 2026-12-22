import test from "node:test";
import assert from "node:assert/strict";
import { parse, subsections } from "./parse.mjs";

const item = (path, body) => `<item><title><![CDATA[A & B]]></title><link>https://www.adn.com/${path}</link>` +
  `<pubDate>Sat, 05 Dec 2026 01:38:22 +0000</pubDate><content:encoded><![CDATA[${body}]]></content:encoded></item>`;
const rss = (items) => `<?xml version="1.0"?><rss version="2.0"><channel><title>T</title>` +
  `<lastBuildDate>Thu, 17 Dec 2026 06:30:08 +0000</lastBuildDate>${items.join("")}</channel></rss>`;

test("stories in order, with the item as it came", () => {
  const f = parse(rss([item("sports/hockey/2026/12/04/a/", "<p>One</p>"), item("sports/2026/12/04/b/", "Two")]));
  assert.equal(f.built, "2026-12-17T06:30:08.000Z");
  assert.deepEqual(f.items.map((i) => i.link.slice(20)), ["sports/hockey/2026/12/04/a/", "sports/2026/12/04/b/"]);
  assert.equal(f.items[0].title, "A & B");
  assert.equal(f.items[0].published, "2026-12-05T01:38:22.000Z");
  assert.match(f.items[0].item, /<p>One<\/p>/);
  assert.deepEqual(subsections("sports", f.items), ["sports/hockey"]);
});

test("an item's end inside a story's HTML doesn't cut it short", () => {
  const f = parse(rss([item("a/2026/12/04/a/", "before </item> after")]));
  assert.equal(f.items.length, 1);
  assert.match(f.items[0].item, /after/);
});

test("a cut-off feed or an error page is refused; an empty feed isn't", () => {
  assert.throws(() => parse(rss([item("a/2026/12/04/a/", "x")]).slice(0, -20)));
  assert.throws(() => parse("<html>Sorry</html>"));
  assert.equal(parse(rss([])).items.length, 0);
});
