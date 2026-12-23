// The relay's checks and issue text, on made-up notes: node --test supabase/functions/feedback/note_test.ts (Node
// 22.18 or later reads TypeScript as is; earlier, add --experimental-strip-types). Deno runs them too.
import { test } from "node:test";
import assert from "node:assert/strict";
import { body, check, encode, filed, quiet, Refused, title } from "./note.ts";

const note = (extra: Record<string, unknown> = {}) => ({
  id: "2026-12-05-233012-ab12cd34",
  date: "2026-12-05T23:30:12Z",
  local: "Dec 5, 2026 at 2:30:12 PM AKST",
  timeZone: "America/Anchorage",
  from: "Pat",
  phone: "ab12cd34",
  device: "iPhone17,1",
  system: "18.2.0",
  app: "0.1 (999)",
  note: "The photo is too low.\nMove it up.",
  context: [{ key: "Where", value: "reading a story" }, { key: "Photo", value: "1 of 2 | 1600 x 1067" }],
  ...extra,
});
const jpeg = encode(new Uint8Array([0xff, 0xd8, 0xff, 0xe0, 1, 2, 3]));
const request = (n: unknown, screenshot: unknown = jpeg) => ({ feedback: JSON.stringify(n, null, 2), screenshot });

function refused(f: () => unknown, status: number) {
  assert.throws(f, (e: unknown) => e instanceof Refused && e.status === status);
}

test("a note the app makes passes, kept as it was sent", () => {
  const r = request(note({ detections: { faces: [] }, issue: null }));
  const c = check(r);
  assert.equal(c.json, r.feedback);
  assert.equal(c.note.id, "2026-12-05-233012-ab12cd34");
  assert.deepEqual([...c.screenshot!], [0xff, 0xd8, 0xff, 0xe0, 1, 2, 3]);
  assert.equal(check(request(note(), null)).screenshot, null);
});

test("an ID the app doesn't make, or one that isn't the phone's, is refused: no paths outside notes/<id>/", () => {
  refused(() => check(request(note({ id: "../owners" }))), 400);
  refused(() => check(request(note({ id: "2026-12-05-233012-ab12cd34/../../x" }))), 400);
  refused(() => check(request(note({ phone: "ffffffff" }))), 400);
  refused(() => check(request(note({ id: "2026-12-05-233012-AB12CD34", phone: "AB12CD34" }))), 400);
});

test("what isn't a note is refused", () => {
  refused(() => check(null), 400);
  refused(() => check({ feedback: "not json" }), 400);
  refused(() => check({ feedback: "[1, 2]" }), 400);
  refused(() => check(request({ ...note(), note: undefined })), 400);
  refused(() => check(request(note({ context: "x" }))), 400);
  refused(() => check(request(note(), encode(new Uint8Array([0x89, 0x50, 0x4e, 0x47])))), 400);
  refused(() => check(request(note(), "<script>")), 400);
});

test("too much is refused", () => {
  refused(() => check(request(note({ note: "x".repeat(20_001) }))), 413);
  refused(() => check(request(note({ context: [{ key: "k", value: "v".repeat(20_001) }] }))), 413);
  refused(() => check(request(note({ context: Array(501).fill({ key: "k", value: "v" }) }))), 400);
});

test("the issue: the note quoted, who, when, the screenshot, where the app was, the reader", () => {
  const n = check(request(note({ detections: {} }))).note;
  const md = body(n, "someone/editions-feedback", true, "1b4e28ba-2fa1-11d2-883f-0016d3cca427");
  assert.ok(md.startsWith("> The photo is too low.\n> Move it up.\n"));
  assert.ok(md.includes("**From:** Pat (phone `ab12cd34`)"));
  assert.ok(md.includes("**Reader:** `1b4e28ba-2fa1-11d2-883f-0016d3cca427`"));
  assert.ok(md.includes("notes/2026-12-05-233012-ab12cd34/screen.jpg?raw=true"));
  assert.ok(md.includes("| Photo | 1 of 2 \\| 1600 x 1067 |"), md);
  assert.ok(md.includes("`detections`"));
  assert.ok(!body(check(request(note(), null)).note, "someone/editions-feedback", false, "r").includes("<img"));
  assert.equal(title(n), "Pat: The photo is too low.");
  assert.equal(title({ ...n, note: "y".repeat(80) }), "Pat: " + "y".repeat(69) + "…");
});

test("a note sent again is the issue it already has", () => {
  const n = check(request(note())).note;
  const other = check(request(note({ id: "2026-12-05-233013-ab12cd34" }))).note;
  // Another note that names this one's folder in its text isn't it.
  const naming = check(request(note({ id: "2026-12-05-233014-ab12cd34", note: `See\nFiles: [notes/${n.id}](x)` }))).note;
  const issue = (number: number, m: typeof n) => ({ number, body: body(m, "a/b", false, "r") });
  assert.equal(filed(n.id, [issue(9, naming), issue(8, other), issue(7, n)]), 7);
  assert.equal(filed(n.id, [issue(9, naming), issue(8, other), { number: 6, body: null }]), null);
  assert.equal(filed(n.id, { message: "Not Found" }), null);
});

test("a note can't mention anyone on GitHub", () => {
  const n = check(request(note({ from: "@someone", note: "cc @owner please" }))).note;
  assert.ok(!title(n).includes("@"));
  assert.ok(!body(n, "a/b", false, "r").includes("@"));
  assert.equal(quiet("a@b"), "a＠b");
});
