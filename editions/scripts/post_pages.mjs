// Whether X's and Instagram's scripts draw a post in the page the app shows it in (SocialPost.page), in WebKit, the
// iPhone's browser engine, without a Mac: a manual run of the workflow with "post_pages" set to
// [{"name": "x", "html": "<the page>"}]. For each it prints what loaded, the post's height over time and a picture.
//
//   POST_PAGES='[…]' node scripts/post_pages.mjs   (needs playwright with its WebKit)
import { webkit, devices } from "playwright";

const pages = JSON.parse(process.env.POST_PAGES);
const browser = await webkit.launch();
for (const { name, html } of pages) {
  const context = await browser.newContext({ ...devices["iPhone 15"], viewport: { width: 321, height: 700 } });
  const page = await context.newPage();
  const began = Date.now();
  const say = (...a) => console.log(`PAGE ${name} ${((Date.now() - began) / 1000).toFixed(1)}s`, ...a);
  page.on("console", (m) => say("console", m.type(), m.text().slice(0, 300)));
  page.on("pageerror", (e) => say("error", String(e).slice(0, 300)));
  page.on("requestfailed", (r) => say("failed", r.url().slice(0, 160), r.failure()?.errorText));
  page.on("response", (r) => {
    if (r.status() >= 400 || /html|script/.test(r.headers()["content-type"] ?? "")) say(r.status(), r.url().slice(0, 160));
  });
  // The app's side of it.
  await page.addInitScript(() => {
    if (window.top !== window) return;
    window.told = [];
    window.webkit = { messageHandlers: new Proxy({}, { get: () => ({ postMessage: (h) => window.told.push(h) }) }) };
  });
  await page.route("https://www.adn.com/", (r) => r.fulfill({ contentType: "text/html", body: html }));
  await page.goto("https://www.adn.com/", { waitUntil: "commit" });
  for (const s of [2, 5, 10, 20]) {
    await page.waitForTimeout(Math.max(0, s * 1000 - (Date.now() - began)));
    say("told", JSON.stringify(await page.evaluate(() => window.told)), "frames", JSON.stringify(await page.evaluate(() =>
      [...document.querySelectorAll("iframe")].map((f) => {
        const c = getComputedStyle(f);
        return [f.src.slice(0, 60), f.offsetWidth, f.offsetHeight, c.visibility, c.position];
      }))));
  }
  const shot = await page.screenshot({ type: "jpeg", quality: 60, scale: "css" });
  console.log(`SHOT-BEGIN ${name}\n${shot.toString("base64").replace(/.{1,2000}/g, "$&\n")}SHOT-END`);
  await context.close();
}
await browser.close();
