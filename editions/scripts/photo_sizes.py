#!/usr/bin/env python3
"""How big the homepage's lead photos are, and how long they take to come: the originals the feeds link, and the same
photos from adn.com's resizer at the sizes the app asks for (EditionsCore's `PhotoAddress`), each twice, because the
resizer makes a size the first time it's asked for.

Prints numbers only: no photo, address, story or caption (the repo's logs are public).

    python3 scripts/photo_sizes.py [how many, 12]
"""
import json
import re
import statistics
import sys
import time
import urllib.request

FEED = "https://pub.adn.news/mobile/adn-current-homepage.xml"
HOME = "https://www.adn.com/"
AGENT = {"User-Agent": "Mozilla/5.0"}


def get(url):
    """The bytes at `url`, and the seconds they took; None if it doesn't answer."""
    began = time.monotonic()
    try:
        with urllib.request.urlopen(urllib.request.Request(url, headers=AGENT), timeout=60) as r:
            return r.read(), time.monotonic() - began
    except OSError as e:
        print("  refused by", url.split("/")[2] + ":", getattr(e, "code", None) or getattr(e, "reason", type(e).__name__))
        return None


def signatures(page):
    """The signed photos in the page's data, by file name."""
    found = {}

    def walk(o):
        if isinstance(o, dict):
            auth, url = o.get("auth"), o.get("url")
            if isinstance(auth, dict) and auth and isinstance(url, str):
                found[url.split("/")[-1]] = auth[max(auth, key=int)]
            for v in o.values():
                walk(v)
        elif isinstance(o, list):
            for v in o:
                walk(v)

    for m in re.finditer(r"Fusion\.(?:contentCache|globalContent)=(?=\{)", page):
        walk(json.JSONDecoder().raw_decode(page[m.end():])[0])
    return found


def main():
    most = int(sys.argv[1]) if len(sys.argv) > 1 else 12
    feed, page = get(FEED), get(HOME)
    if not feed or not page:
        sys.exit("no feed or no homepage")
    signed = signatures(page[0].decode("utf-8", "replace"))
    leads = []
    for item in re.findall(r"<item>.*?</item>", feed[0].decode("utf-8", "replace"), re.S):
        u = re.search(r"https://[^\"\s]+arcpublishing\.com/adn/([A-Z0-9]{20,}\.[A-Za-z]+)", item)
        if u:
            leads.append((u[0], u[1]))
    print(f"{len(leads)} lead photos in the feed, {sum(n in signed for _, n in leads)} signed on the homepage")
    rows = []
    for url, name in [p for p in leads if p[1] in signed][:most]:
        sized = f"https://www.adn.com/resizer/v2/{name}?auth={signed[name]}&width="
        got = [get(url), get(url), get(sized + "2600"), get(sized + "2600"), get(sized + "640"), get(sized + "640")]
        if all(got):
            rows.append([x for data, seconds in got for x in (len(data) / 1024, seconds)])
    print("KB and seconds: original, again | 2600 wide, again | 640 wide, again")
    for r in rows:
        print("  ".join(f"{r[i]:7.0f} KB {r[i + 1]:5.2f} s" for i in range(0, 12, 2)))
    if rows:
        print("median")
        print("  ".join(f"{statistics.median(r[i] for r in rows):7.0f} KB {statistics.median(r[i + 1] for r in rows):5.2f} s"
                        for i in range(0, 12, 2)))


main()
