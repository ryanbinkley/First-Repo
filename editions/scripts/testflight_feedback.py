"""Collects what testers sent through TestFlight itself (screenshots with comments, and crash reports), encrypted.

Only reads. This repository is public, and so are its logs and files, so nothing from the feedback is printed (only
how many there are) and the rest goes to the log encrypted: only whoever made FEEDBACK_KEY can open it, the public
half of an X25519 key pair, in base64, whose private half never leaves their machine. "open" does, from the log.
(The log, not a file kept with the run: a cloud session can read logs, but not the host GitHub keeps the files on.)
Delete the run's log afterwards.

Run by a manual run with "feedback_key" set. Env in: ASC_KEY_ID, ASC_ISSUER_ID, ASC_KEY_P8, BUNDLE_ID, FEEDBACK_KEY.
  testflight_feedback.py collect
  testflight_feedback.py open PRIVATE.key RUN.log OUT.zip
"""

import base64
import io
import json
import os
import re
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
import zipfile

from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.asymmetric.x25519 import X25519PrivateKey, X25519PublicKey
from cryptography.hazmat.primitives.ciphers.aead import AESGCM
from cryptography.hazmat.primitives.kdf.hkdf import HKDF

from testflight_status import API, pem, tidy

INFO = b"editions testflight feedback 1"
MARK = "sealed:"
WIDE = 4000
TALLEST = 1600
KINDS = {"screenshots": "betaFeedbackScreenshotSubmissions", "crashes": "betaFeedbackCrashSubmissions"}


def raw(public):
    return public.public_bytes(serialization.Encoding.Raw, serialization.PublicFormat.Raw)


def secret(private, public, salt):
    return HKDF(hashes.SHA256(), 32, salt, INFO).derive(private.exchange(public))


def seal(data, public):
    """A one-time public key (32 bytes), a nonce (12), then the data, encrypted to `public`."""
    once = X25519PrivateKey.generate()
    head = raw(once.public_key())
    nonce = os.urandom(12)
    return head + nonce + AESGCM(secret(once, public, head + raw(public))).encrypt(nonce, data, INFO)


def unseal(sealed, private):
    head, nonce, body = sealed[:32], sealed[32:44], sealed[44:]
    key = secret(private, X25519PublicKey.from_public_bytes(head), head + raw(private.public_key()))
    return AESGCM(key).decrypt(nonce, body, INFO)


def lines(sealed):
    """For the log: the sealed data in base64, in lines of WIDE characters that start with MARK."""
    text = base64.b64encode(sealed).decode()
    return [MARK + text[i:i + WIDE] for i in range(0, len(text), WIDE)]


def unlines(log):
    return base64.b64decode("".join(re.findall(rf"(?m)\b{MARK}([A-Za-z0-9+/=]+)", log)), validate=True)


def smaller(picture):
    """The picture as a JPEG at most TALLEST pixels high, to keep the log short."""
    from PIL import Image

    image = Image.open(io.BytesIO(picture)).convert("RGB")
    image.thumbnail((TALLEST, TALLEST))
    out = io.BytesIO()
    image.save(out, "JPEG", quality=80)
    return out.getvalue()


def everything(get, app, kind):
    """Every submission of a kind, all pages, and the testers and builds they're from."""
    url = f"{API}/apps/{app}/{kind}?" + urllib.parse.urlencode({"include": "tester,build", "limit": 200})
    data, included = [], {}
    while url:
        page = json.loads(get(url))
        data += page["data"]
        included.update({f"{i['type']}/{i['id']}": i for i in page.get("included", [])})
        url = page.get("links", {}).get("next")
    return {"data": data, "included": list(included.values())}


def pack(get, download, app):
    """A zip of the answers, the screenshots and the crash logs, and how many of each there are."""
    counts = {}
    out = io.BytesIO()
    with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
        for name, kind in KINDS.items():
            found = everything(get, app, kind)
            z.writestr(f"{name}.json", json.dumps(found, indent=1))
            counts[name] = len(found["data"])
            for item in found["data"]:
                for n, shot in enumerate(item["attributes"].get("screenshots") or []):
                    try:
                        z.writestr(f"screenshots/{item['id']}-{n + 1}.jpg", download(shot["url"]))
                    except (OSError, KeyError):  # not there, or not a picture
                        counts["pictures missing"] = counts.get("pictures missing", 0) + 1
                if name == "crashes":
                    try:
                        z.writestr(f"crashes/{item['id']}.json", get(f"{API}/{kind}/{item['id']}/crashLog"))
                    except (urllib.error.URLError, TimeoutError):
                        counts["crash logs missing"] = counts.get("crash logs missing", 0) + 1
    return out.getvalue(), counts


def collect():
    import jwt

    public = X25519PublicKey.from_public_bytes(base64.b64decode(os.environ["FEEDBACK_KEY"].strip(), validate=True))
    kid, iss = tidy(os.environ["ASC_KEY_ID"]), tidy(os.environ["ASC_ISSUER_ID"])
    found = re.search(r"[0-9a-fA-F]{8}(?:-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}", iss)
    iss = found.group(0) if found else iss
    for value in (kid, iss):
        print(f"::add-mask::{value}")
    key = pem(os.environ["ASC_KEY_P8"])

    def get(url):
        now = int(time.time())
        token = jwt.encode({"iss": iss, "iat": now, "exp": now + 600, "aud": "appstoreconnect-v1"}, key,
                           algorithm="ES256", headers={"kid": kid, "typ": "JWT"})
        with urllib.request.urlopen(urllib.request.Request(url, headers={"Authorization": f"Bearer {token}"}),
                                    timeout=60) as r:
            return r.read()

    def download(url):
        # Apple's address for a picture is signed already: no key is sent with it.
        with urllib.request.urlopen(url, timeout=60) as r:
            return smaller(r.read())

    wanted = os.environ["BUNDLE_ID"].strip().lower()
    apps = json.loads(get(f"{API}/apps?" + urllib.parse.urlencode({"fields[apps]": "bundleId", "limit": 200})))["data"]
    app = next((a["id"] for a in apps if a["attributes"]["bundleId"].lower() == wanted), None)
    if app is None:
        sys.exit("::error::The app isn't in App Store Connect.")
    data, counts = pack(get, download, app)
    print("\n".join(lines(seal(data, public))))
    print("::notice::TestFlight feedback, encrypted: " + ", ".join(f"{n} {what}" for what, n in counts.items()))


def main():
    if sys.argv[1] == "open":
        with open(sys.argv[2], "rb") as k, open(sys.argv[3]) as f:
            data = unseal(unlines(f.read()), X25519PrivateKey.from_private_bytes(k.read()))
        with open(sys.argv[4], "wb") as f:
            f.write(data)
        return
    try:
        collect()
    except urllib.error.HTTPError as e:
        sys.exit(f"::error::App Store Connect answered HTTP {e.code}.")
    except Exception as e:  # its text could quote the feedback
        sys.exit(f"::error::Couldn't collect the feedback ({type(e).__name__}).")


if __name__ == "__main__":
    main()
