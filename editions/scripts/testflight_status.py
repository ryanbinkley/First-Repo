"""Waits until Apple has processed a TestFlight build, and says so (a manual run with "check_build" set).

Only reads: it asks the App Store Connect API for the build's processing state and whether internal testers can
install it, once a minute, for up to WAIT_MINUTES. Never prints the key or the IDs.

Env in: ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_P8 (as the TestFlight job has them), BUNDLE_ID, CHECK_BUILD,
WAIT_MINUTES (55 if not set).
"""

import json
import os
import re
import sys
import time
import unicodedata
import urllib.error
import urllib.parse
import urllib.request

API = "https://api.appstoreconnect.apple.com/v1"
# Apple's words for a build internal testers can install.
READY = {"READY_FOR_BETA_TESTING", "IN_BETA_TESTING"}
# Processing done, but it won't get to testers on its own.
STUCK = {"PROCESSING_EXCEPTION", "MISSING_EXPORT_COMPLIANCE", "IN_EXPORT_COMPLIANCE_REVIEW", "EXPIRED"}


def tidy(value):
    """Without spaces and invisible characters, look-alike dashes as hyphens (as the TestFlight job does)."""
    value = "".join(c for c in value if not c.isspace() and unicodedata.category(c) != "Cf")
    return re.sub("[\u2010-\u2015\u2212]", "-", value)


def pem(raw):
    body = re.sub(r"[^A-Za-z0-9+/=]", "", re.sub(r"-----(BEGIN|END)[A-Z ]*-----", "", raw))
    lines = "\n".join(body[i:i + 64] for i in range(0, len(body), 64))
    return f"-----BEGIN PRIVATE KEY-----\n{lines}\n-----END PRIVATE KEY-----\n"


def verdict(processing, internal):
    """'ready', 'stuck' or 'wait', from the build's processing state and its internal testing state."""
    if processing in ("FAILED", "INVALID") or internal in STUCK:
        return "stuck"
    if processing == "VALID" and internal in READY:
        return "ready"
    return "wait"


def states(answer):
    """The build's two states in the API's answer; None if Apple doesn't list the build yet."""
    if not answer.get("data"):
        return None
    detail = next((i for i in answer.get("included", []) if i["type"] == "buildBetaDetails"), {})
    return (answer["data"][0]["attributes"].get("processingState") or "",
            detail.get("attributes", {}).get("internalBuildState") or "")


def main():
    import jwt

    kid = tidy(os.environ["ASC_KEY_ID"])
    iss = tidy(os.environ["ASC_ISSUER_ID"])
    found = re.search(r"[0-9a-fA-F]{8}(?:-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}", iss)
    iss = found.group(0) if found else iss
    for value in (kid, iss):
        print(f"::add-mask::{value}")
    key = pem(os.environ["ASC_KEY_P8"])
    build = os.environ["CHECK_BUILD"].strip()
    if not re.fullmatch(r"[0-9]+", build):
        sys.exit("::error::check_build should be a build number.")

    def get(path, **query):
        now = int(time.time())
        token = jwt.encode({"iss": iss, "iat": now, "exp": now + 600, "aud": "appstoreconnect-v1"}, key,
                           algorithm="ES256", headers={"kid": kid, "typ": "JWT"})
        request = urllib.request.Request(f"{API}/{path}?{urllib.parse.urlencode(query)}",
                                         headers={"Authorization": f"Bearer {token}"})
        with urllib.request.urlopen(request, timeout=30) as r:
            return json.load(r)

    app = None
    last = None
    deadline = time.time() + 60 * float(os.environ.get("WAIT_MINUTES") or 55)
    while True:
        try:
            if app is None:
                wanted = os.environ["BUNDLE_ID"].strip().lower()
                apps = get("apps", **{"fields[apps]": "bundleId", "limit": 200})["data"]
                app = next((a["id"] for a in apps if a["attributes"]["bundleId"].lower() == wanted), None)
                if app is None:
                    sys.exit("::error::The app isn't in App Store Connect.")
            now = states(get("builds", **{"filter[app]": app, "filter[version]": build, "limit": 1,
                                          "include": "buildBetaDetail"}))
            if now != last:
                print(f"{time.strftime('%H:%M:%S')} UTC build {build}: "
                      + (" / ".join(s or "-" for s in now) if now else "not listed yet"), flush=True)
                last = now
            what = verdict(*now) if now else "wait"
            if what == "ready":
                print(f"::notice::Build {build} is on TestFlight.")
                return
            if what == "stuck":
                sys.exit(f"::error::Build {build} needs attention in App Store Connect ({' / '.join(now)}).")
        except urllib.error.HTTPError as e:
            if e.code in (401, 403):
                sys.exit(f"::error::App Store Connect answered HTTP {e.code}.")
            print(f"App Store Connect answered HTTP {e.code}; trying again.", flush=True)
        except (urllib.error.URLError, TimeoutError):
            print("App Store Connect didn't answer; trying again.", flush=True)
        if time.time() > deadline:
            sys.exit(f"::error::Build {build} isn't on TestFlight yet.")
        time.sleep(60)


if __name__ == "__main__":
    main()
