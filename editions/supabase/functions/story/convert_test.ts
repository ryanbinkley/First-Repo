// The converter's tests, on made-up stories: node --test supabase/functions/story/convert_test.ts (Node 22.18
// or later reads TypeScript as is; earlier, add --experimental-strip-types). Deno runs them too.
import { test } from "node:test";
import assert from "node:assert/strict";
import {
  addressDay, body, cdata, creator, escape, feed, format, gallery, item, keepFor, pathOf, photos, photosOf, rfc822,
  storyAddress, topics, topicsOf, video, videos, videosOf,
} from "./convert.ts";

const image = (id: string, caption: string, extra: Record<string, unknown> = {}) => ({
  type: "image",
  _id: id,
  url: `https://cloudfront-us-east-1.images.arcpublishing.com/adn/${id}.JPG`,
  caption,
  width: 3000,
  height: 2000,
  credits: { by: [{ byline: "Pat Example / ADN", name: "Pat Example / ADN" }] },
  additional_properties: { resizeUrl: `/resizer/v2/${id}.JPG?auth=abc123` },
  auth: { "1": "abc123" },
  ...extra,
});

const story = {
  type: "story",
  canonical_url: "/alaska-news/anchorage/2026/03/04/a-made-up-moose-story/",
  website_url: "/alaska-news/anchorage/2026/03/04/a-made-up-moose-story/",
  headlines: { basic: "A made-up moose & a bridge" },
  subheadlines: { basic: "It's a test." },
  description: { basic: "" },
  display_date: "2026-03-05T01:02:03.456Z",
  first_publish_date: "2026-03-04T08:00:00.000Z",
  credits: { by: [{ name: "Sam Writer" }, { name: "Lee Reporter" }] },
  promo_items: { basic: image("PROMOPHOTO000000000000000", "A moose on a bridge. (Pat Example / ADN)") },
  content_elements: [
    image("INLINEPHOTO00000000000000", "A moose on a bridge. (Pat Example / ADN)"),
    { type: "text", content: 'A moose <a href="https://www.adn.com/x/2025/01/02/y/">crossed</a> a &amp; bridge.' },
    { type: "header", level: 5, content: "<b>What's next</b>" },
    { type: "raw_html", content: '<script src="https://example.com/embed.js"></script>' },
    { type: "divider" },
    { type: "oembed_response", subtype: "youtube", raw_oembed: { html: "<iframe></iframe>" } },
    { type: "list", list_type: "unordered", items: [{ type: "text", content: "One" }, { type: "text", content: "Two" }] },
    { type: "quote", content_elements: [{ type: "text", content: "A quote." }], citation: { content: "Someone" } },
    { type: "text", content: "   " },
  ],
};

test("story addresses: adn.com stories only, written the app's way", () => {
  const a = "https://www.adn.com/alaska-news/anchorage/2026/03/04/a-made-up-moose-story/";
  assert.equal(storyAddress(a), a);
  assert.equal(storyAddress("http://adn.com/alaska-news/anchorage/2026/03/04/a-made-up-moose-story?utm=x#top"), a);
  assert.equal(storyAddress(" " + a + " "), a);
  assert.equal(pathOf(a), "/alaska-news/anchorage/2026/03/04/a-made-up-moose-story/");
  for (
    const bad of [
      "https://www.adn.com/",
      "https://www.adn.com/author/sam-writer/",
      "https://www.adn.com/alaska-news/",
      "https://example.com/alaska-news/2026/03/04/story/",
      "https://www.adn.com.example.com/alaska-news/2026/03/04/story/",
      "https://user:pw@www.adn.com/alaska-news/2026/03/04/story/",
      "https://www.adn.com:8443/alaska-news/2026/03/04/story/",
      "https://www.adn.com/alaska-news/2026/03/04/../../etc/",
      "ftp://www.adn.com/alaska-news/2026/03/04/story/",
      "not a link",
    ]
  ) {
    assert.equal(storyAddress(bad), null, bad);
  }
});

test("the day in a story's address", () => {
  assert.equal(addressDay("https://www.adn.com/politics/2026/12/09/a-made-up-vote/"), Date.UTC(2026, 11, 9));
  assert.equal(addressDay("https://www.adn.com/author/pat-example/"), null);
});

test("a copy is used for a month; a day for a story from the last month or an address not found", () => {
  const now = Date.UTC(2026, 11, 10, 12);
  const day = 24 * 3600 * 1000;
  assert.equal(keepFor("https://www.adn.com/politics/2025/03/04/a-made-up-vote/", "ok", now), 30 * day);
  assert.equal(keepFor("https://www.adn.com/politics/2026/12/01/a-made-up-vote/", "ok", now), day);
  assert.equal(keepFor("https://www.adn.com/politics/2025/03/04/a-made-up-vote/", "missing", now), day);
  assert.equal(keepFor("https://www.adn.com/politics/2025/03/04/a-made-up-vote/", "not_story", now), day);
});

test("dates and text as the feeds write them", () => {
  assert.equal(rfc822("2026-03-05T01:02:03.456Z"), "Thu, 05 Mar 2026 01:02:03 +0000");
  assert.equal(rfc822("not a date"), "");
  assert.equal(escape('a & <b> "c"'), "a &amp; &lt;b&gt; &quot;c&quot;");
  assert.equal(cdata("x]]>y"), "<![CDATA[x]]]]><![CDATA[>y]]>");
  assert.equal(creator(story), "Sam Writer, Lee Reporter");
  assert.equal(creator({ credits: { by: [{ byline: "The Associated Press" }, {}] } }), "The Associated Press");
});

test("the story's text: photos, paragraphs with their own markup escaped, subheads, lists and quotes", () => {
  const html = body(story.content_elements);
  assert.equal(
    html,
    '<img src="https://www.adn.com/resizer/v2/INLINEPHOTO00000000000000.JPG?auth=abc123" ' +
      'alt="A moose on a bridge. (Pat Example / ADN)" height="2000" width="3000"/>' +
      "<p>A moose &lt;a href=&quot;https://www.adn.com/x/2025/01/02/y/&quot;&gt;crossed&lt;/a&gt; a &amp;amp; bridge.</p>" +
      "<h4>&lt;b&gt;What's next&lt;/b&gt;</h4>" +
      "<p>&lt;script src=&quot;https://example.com/embed.js&quot;&gt;&lt;/script&gt;</p>" +
      "<p>One</p><p>Two</p><p>A quote.</p><p>— Someone</p>",
  );
});

test("a photo without the resizer's address: made from its key, or the original, or left out", () => {
  const keyed = image("KEYEDPHOTO000000000000000", "c", { additional_properties: {} });
  assert.match(body([keyed]), /src="https:\/\/www\.adn\.com\/resizer\/v2\/KEYEDPHOTO000000000000000\.JPG\?auth=abc123"/);
  const plain = image("PLAINPHOTO000000000000000", "c", { additional_properties: {}, auth: undefined });
  assert.match(body([plain]), /src="https:\/\/cloudfront-us-east-1\.images\.arcpublishing\.com\/adn\/PLAINPHOTO/);
  const elsewhere = image("X", "c", { additional_properties: {}, auth: undefined, url: "https://example.com/x.jpg" });
  assert.equal(body([elsewhere]), "");
  const unsized = image("UNSIZED0000000000000000000", "c", { width: undefined, height: undefined });
  assert.doesNotMatch(body([unsized]), /height=/);
});

test("a whole story as an item, and the feed around it", () => {
  const it = item(story)!;
  assert.ok(it.startsWith("<item><title><![CDATA[A made-up moose & a bridge]]></title>"));
  assert.ok(it.includes("<link>https://www.adn.com/alaska-news/anchorage/2026/03/04/a-made-up-moose-story/</link>"));
  assert.ok(it.includes("<dc:creator><![CDATA[Sam Writer, Lee Reporter]]></dc:creator>"));
  assert.ok(it.includes("<description><![CDATA[It's a test.]]></description>"));
  assert.ok(it.includes("<pubDate>Thu, 05 Mar 2026 01:02:03 +0000</pubDate>"));
  assert.ok(it.includes('<media:content type="image/jpeg" url="https://www.adn.com/resizer/v2/PROMOPHOTO000000000000000.JPG?auth=abc123">'));
  assert.ok(it.includes('<media:credit role="author" scheme="urn:ebu">Pat Example / ADN</media:credit>'));
  assert.ok(it.endsWith("</media:content><!--editions:4--></item>"), "the format it was made in, last");
  assert.ok(it.includes(format));
  assert.deepEqual(videosOf(it), [], "no videos");
  const rss = feed([it]);
  assert.ok(rss.startsWith('<?xml version="1.0" encoding="UTF-8"?><rss version="2.0"'));
  assert.ok(rss.includes("<channel>") && rss.endsWith("</channel></rss>"));
});

test("not a story, or not one the app can open", () => {
  assert.equal(item({ ...story, type: "video" }), null);
  assert.equal(item({ ...story, headlines: { basic: " " } }), null);
  assert.equal(item({ ...story, canonical_url: "/about/", website_url: "/about/" }), null);
  assert.equal(item({}), null);
  // No dek: the description; no date: none.
  const plain = item({ ...story, subheadlines: {}, description: { basic: "From the description." }, display_date: undefined,
    first_publish_date: undefined, promo_items: {} })!;
  assert.ok(plain.includes("<description><![CDATA[From the description.]]></description>"));
  assert.ok(!plain.includes("<pubDate>") && !plain.includes("<media:content"));
});

// Made-up videos, shaped like the content API's.
const clip = (id: string, extra: Record<string, unknown> = {}) => ({
  type: "video",
  _id: id,
  headlines: { basic: "A made-up clip " },
  description: { basic: "Watch above: a made-up moose -- on a bridge." },
  duration: 125_400,
  promo_image: { url: `https://example.com/posters/${id}.jpg` },
  streams: [
    { stream_type: "ts", height: 360, bitrate: 600, url: `https://example.com/${id}/mobile.m3u8` },
    { stream_type: "ts", height: 480, bitrate: 1200, url: `https://example.com/${id}/master.m3u8` },
    { stream_type: "ts", height: 1080, bitrate: 5400, url: `https://example.com/${id}/hlsv4_master.m3u8` },
    { stream_type: "mp4", height: 360, bitrate: 600, url: `https://example.com/${id}/file_640x360.mp4` },
    { stream_type: "mp4", height: 720, bitrate: 2000, url: `https://example.com/${id}/file_1280x720.mp4` },
    { stream_type: "mp4", height: 1080, bitrate: 5400, url: `https://example.com/${id}/file_1920x1080.mp4` },
  ],
  ...extra,
});

test("a video: the adaptive stream, an MP4 of at most 720 lines, its picture and length", () => {
  assert.deepEqual(video(clip("v1")), {
    title: "A made-up clip",
    hls: "https://example.com/v1/hlsv4_master.m3u8",
    mp4: "https://example.com/v1/file_1280x720.mp4",
    poster: "https://example.com/posters/v1.jpg",
    seconds: 125,
    caption: "Watch above: a made-up moose -- on a bridge.",
  });
  // Only MP4s, all bigger than 720 lines: the smallest. Nothing on https: nothing to play.
  const big = video(clip("v2", { streams: [{ stream_type: "mp4", height: 1080, url: "https://example.com/big.mp4" }] }))!;
  assert.equal(big.hls, "");
  assert.equal(big.mp4, "https://example.com/big.mp4");
  assert.equal(video(clip("v3", { streams: [{ stream_type: "mp4", height: 360, url: "http://example.com/a.mp4" }] })), null);
  assert.equal(video(image("NOTAVIDEO", "A photo.")), null);
});

test("a story's videos: the lead first, then the text's, each once; kept with its item", () => {
  const withVideos = {
    ...story,
    promo_items: { ...story.promo_items, lead_art: clip("lead") },
    content_elements: [clip("lead"), { type: "text", content: "Made-up words." }, clip("later")],
  };
  assert.deepEqual(videos(withVideos).map((v) => v.hls), [
    "https://example.com/lead/hlsv4_master.m3u8", "https://example.com/later/hlsv4_master.m3u8",
  ]);
  const it = item(withVideos)!;
  const start = it.indexOf("<!--videos:") + "<!--videos:".length;
  const note = it.slice(start, it.indexOf("-->", start));
  assert.ok(note.includes("-\\u002d") && !note.includes("--"), "the caption's -- isn't in the comment as is");
  assert.ok(it.includes("a made-up moose -\\u002d on a bridge"));
  assert.deepEqual(videosOf(it), videos(withVideos));
  assert.ok(it.endsWith(format + "</item>"));
  assert.deepEqual(videosOf("<item></item>"), []);
  assert.deepEqual(videosOf("<item><!--videos:not json--></item>"), []);
});

// A made-up gallery, shaped like the content API's.
const album = (id: string, n: number) => ({
  type: "gallery",
  _id: id,
  headlines: { basic: "A made-up album" },
  content_elements: Array.from({ length: n }, (_, k) =>
    image(`${id}PHOTO${String(k).padStart(2, "0")}`, `Made-up photo ${k + 1} of the day. (Pat Example / ADN)`)),
});

test("a story's galleries: the lead first, then the text's, each photo once; kept with its item", () => {
  assert.deepEqual(gallery({ type: "image" }), []);
  assert.equal(gallery(album("A", 3)).length, 3);
  const withGallery = {
    ...story,
    promo_items: { ...story.promo_items, lead_art: album("LEAD", 3) },
    content_elements: [{ type: "text", content: "Made-up words." }, album("LEAD", 3), album("LATER", 2)],
  };
  const list = photos(withGallery);
  assert.deepEqual(list.map((p) => p.src.split("/").pop()!.split(".")[0]),
    ["LEADPHOTO00", "LEADPHOTO01", "LEADPHOTO02", "LATERPHOTO00", "LATERPHOTO01"]);
  assert.equal(list[0].caption, "Made-up photo 1 of the day. (Pat Example / ADN)");
  assert.equal(list[0].width, 3000);
  const it = item(withGallery)!;
  assert.deepEqual(photosOf(it), list);
  assert.ok(!body(withGallery.content_elements).includes("PHOTO"), "the text leaves the galleries out");
  assert.ok(it.endsWith(format + "</item>"));
  // One photo is no gallery.
  assert.deepEqual(photos({ ...story, content_elements: [album("ONE", 1)] }), []);
  assert.deepEqual(photosOf("<item></item>"), []);
});

test("a gallery page is a story of its photos", () => {
  const page = {
    ...album("PAGE", 4),
    canonical_url: "/visual/photos/2026/03/04/in-photos-a-made-up-day/",
    website_url: "/visual/photos/2026/03/04/in-photos-a-made-up-day/",
    headlines: { basic: "In photos: a made-up day" },
    description: { basic: "Scenes from a made-up day." },
    display_date: "2026-03-05T01:02:03.456Z",
    credits: { by: [{ name: "Pat Example" }] },
  };
  const it = item(page)!;
  assert.ok(it.includes("<link>https://www.adn.com/visual/photos/2026/03/04/in-photos-a-made-up-day/</link>"));
  assert.ok(it.includes("<content:encoded><![CDATA[]]></content:encoded>"));
  assert.ok(it.includes('url="https://www.adn.com/resizer/v2/PAGEPHOTO00.JPG?auth=abc123"'), "its first photo as the lead");
  assert.equal(photosOf(it).length, 4);
});

test("a story's sections and tags: its own section first, each once, adn.com's only; kept with its item", () => {
  const filed = {
    ...story,
    websites: { adn: { website_section: { _id: "/alaska-news/anchorage", _website: "adn" } } },
    taxonomy: {
      primary_section: { _id: "/alaska-news/anchorage", _website: "adn" },
      sections: [
        { _id: "/alaska-news/anchorage", _website: "adn" },
        { _id: "/alaska-news/education/", _website: "adn" },
        { _id: "/politics", _website: "adn" },
        { _id: "/news", _website: "another-site" },
        { _id: "not-a-path", _website: "adn" },
        { name: "No id" },
      ],
      tags: [{ text: "2026 elections", slug: "2026-elections" }, { text: " Open  & shut " }, { text: "2026 elections" },
        { slug: "no-text" }],
    },
  };
  const t = topics(filed);
  assert.deepEqual(t.sections, ["/alaska-news/anchorage", "/alaska-news/education", "/politics"]);
  assert.deepEqual(t.tags, ["2026 elections", "Open & shut"]);
  const it = item(filed)!;
  assert.ok(it.includes('<category domain="section">/politics</category>'));
  assert.ok(it.includes('<category domain="tag">Open &amp; shut</category>'));
  assert.deepEqual(topicsOf(it), t);
  assert.ok(it.endsWith(format + "</item>"));
  // A story with neither has no categories.
  assert.deepEqual(topics(story), { sections: [], tags: [] });
  assert.ok(!item(story)!.includes("<category"));
});
