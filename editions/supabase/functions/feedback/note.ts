// The feedback relay's checks and the issue's text (index.ts sends them on). Pure, so Node can test them
// (note_test.ts).

/** A note's ID: when (UTC) and the phone's ID, "2026-12-05-233012-ab12cd34". Also its folder's name. */
export const noteID = /^\d{4}-\d{2}-\d{2}-\d{6}-[0-9a-f]{8}$/;

/** The most a note may hold: its details (feedback.json, with what the phone found in the photo) and its
 * screenshot (a JPEG). */
export const most = { json: 3_000_000, screenshot: 6_000_000, note: 20_000, line: 20_000, lines: 500 };

export type Line = { key: string; value: string };

/** The fields of feedback.json the relay reads (the app's `FeedbackItem`); the rest are kept as they are. */
export type Note = {
  id: string;
  date: string;
  local: string;
  timeZone: string;
  from: string;
  phone: string;
  device: string;
  system: string;
  app: string;
  note: string;
  context: Line[];
  detections?: unknown;
};

export type Checked = { note: Note; json: string; screenshot: Uint8Array | null };

export class Refused extends Error {
  status: number;
  constructor(status: number, message: string) {
    super(message);
    this.status = status;
  }
}

function text(v: unknown, field: string, max: number): string {
  if (typeof v !== "string") throw new Refused(400, `${field} is missing`);
  if (v.length > max) throw new Refused(413, `${field} is too long`);
  return v;
}

/** The request's note, checked: {"feedback": the text of feedback.json, "screenshot": base64 JPEG or null}. */
export function check(body: unknown): Checked {
  if (typeof body !== "object" || body === null) throw new Refused(400, "not a note");
  const b = body as Record<string, unknown>;
  const json = text(b.feedback, "feedback", most.json);
  let parsed: unknown;
  try {
    parsed = JSON.parse(json);
  } catch {
    throw new Refused(400, "feedback isn't JSON");
  }
  if (typeof parsed !== "object" || parsed === null || Array.isArray(parsed)) throw new Refused(400, "not a note");
  const n = parsed as Record<string, unknown>;
  const id = text(n.id, "id", 40);
  if (!noteID.test(id)) throw new Refused(400, "the note's ID isn't one the app makes");
  const phone = text(n.phone, "phone", 8);
  if (!id.endsWith("-" + phone)) throw new Refused(400, "the note's ID and phone don't match");
  if (!Array.isArray(n.context) || n.context.length > most.lines) throw new Refused(400, "context is missing");
  const context: Line[] = n.context.map((l, k) => {
    const line = (l ?? {}) as Record<string, unknown>;
    return { key: text(line.key, `context ${k}`, 200), value: text(line.value, `context ${k}`, most.line) };
  });
  const note: Note = {
    id,
    date: text(n.date, "date", 40),
    local: text(n.local, "local", 100),
    timeZone: text(n.timeZone, "timeZone", 64),
    from: text(n.from, "from", 100),
    phone,
    device: text(n.device, "device", 64),
    system: text(n.system, "system", 32),
    app: text(n.app, "app", 64),
    note: text(n.note, "note", most.note),
    context,
    detections: n.detections,
  };
  let screenshot: Uint8Array | null = null;
  if (b.screenshot != null) {
    const s = text(b.screenshot, "screenshot", Math.ceil(most.screenshot * 4 / 3) + 4);
    screenshot = decode(s);
    if (screenshot.length < 3 || screenshot[0] !== 0xff || screenshot[1] !== 0xd8 || screenshot[2] !== 0xff) {
      throw new Refused(400, "the screenshot isn't a JPEG");
    }
  }
  return { note, json, screenshot };
}

function decode(base64: string): Uint8Array {
  if (!/^[A-Za-z0-9+/]*={0,2}$/.test(base64)) throw new Refused(400, "the screenshot isn't base64");
  const raw = atob(base64);
  const out = new Uint8Array(raw.length);
  for (let i = 0; i < raw.length; i++) out[i] = raw.charCodeAt(i);
  return out;
}

export function encode(bytes: Uint8Array): string {
  let raw = "";
  for (let i = 0; i < bytes.length; i += 0x8000) raw += String.fromCharCode(...bytes.subarray(i, i + 0x8000));
  return btoa(raw);
}

/** A note's words can't mention anyone on GitHub (an "@name" would notify them): the at sign is shown full width. */
export function quiet(s: string): string {
  return s.replace(/@/g, "＠");
}

function cell(s: string): string {
  return quiet(s).replace(/\|/g, "\\|").replace(/\r?\n/g, " ");
}

/** The issue's title: who, and the note's first words (as the app wrote it before the relay). */
export function title(n: Note): string {
  const first = n.note.split("\n")[0] ?? n.note;
  const short = [...first].length > 70 ? [...first].slice(0, 69).join("") + "…" : first;
  return quiet(`${n.from}: ${short}`);
}

/** The issue a note already has, among the repo's issues; null if none. A phone sends a note again when it never
 * got the answer to the first try (the app closed while sending): the note was filed twice then (feedback #169). */
export function filed(id: string, issues: unknown): number | null {
  if (!Array.isArray(issues)) return null;
  for (const i of issues as { number?: unknown; body?: unknown }[]) {
    if (typeof i?.number === "number" && typeof i.body === "string" && i.body.includes(`\nFiles: [notes/${id}](`)) {
      return i.number;
    }
  }
  return null;
}

/** The issue's text: the note, who, when and on what, the screenshot, where the app was, and the guest sign-in
 * it came with (`reader`: the reader ID in the Editions database, which the relay checked). */
export function body(n: Note, repo: string, hasScreenshot: boolean, reader: string): string {
  const folder = `notes/${n.id}`;
  let md = "";
  for (const line of n.note.split("\n")) md += `> ${quiet(line)}\n`;
  md += `\n**From:** ${quiet(n.from)} (phone \`${n.phone}\`)  \n`;
  md += `**When:** ${quiet(n.local)} (${quiet(n.date)})  \n`;
  md += `**App:** ${quiet(n.app)} on ${quiet(n.device)}, iOS ${quiet(n.system)}  \n`;
  md += `**Reader:** \`${reader}\` (the guest sign-in it was sent with)\n\n`;
  if (hasScreenshot) {
    md += `<img src="https://github.com/${repo}/blob/main/${folder}/screen.jpg?raw=true" width="320">\n\n`;
  }
  md += "<details><summary>Where the app was</summary>\n\n| | |\n|---|---|\n";
  for (const line of n.context) md += `| ${cell(line.key)} | ${cell(line.value)} |\n`;
  md += `\n</details>\n\nFiles: [${folder}](https://github.com/${repo}/tree/main/${folder})\n`;
  if (n.detections != null) {
    md += "\nWhat the phone found in the photo is in feedback.json (`detections`), to replay the analysis.\n";
  }
  return md;
}
