"""What the phone's detection finds in a photo, run on a Mac: for a photo whose framing went wrong with no note to replay.

It builds the app's own detection (Editions/Photos/PhotoDetector.swift) as a command, runs it on the photos the run was
given, and puts the result in the log encrypted, as testflight_feedback.py does (its "open" reads it back): this
repository is public, and photos and what's found in them stay out of it. The photos' addresses and captions come from
the run's own input file, so they aren't in the log either.

Run by a manual run with "photos" (a JSON list of {"name", "src", "caption"}) and "photos_key" set.
"""

import base64
import json
import os
import pathlib
import shutil
import subprocess
import sys
import tempfile
import urllib.request

from cryptography.hazmat.primitives.asymmetric.x25519 import X25519PublicKey

from testflight_feedback import lines, seal

HERE = pathlib.Path(__file__).resolve().parent.parent

PACKAGE = """// swift-tools-version:5.9
import PackageDescription
let package = Package(name: "photos", platforms: [.macOS(.v14)],
    dependencies: [.package(path: "%s")],
    targets: [.executableTarget(name: "photos", dependencies: [.product(name: "EditionsCore", package: "EditionsCore")])])
"""

MAIN = """import EditionsCore
import Foundation
import ImageIO
import Vision

/// What the app finds in a photo, and the outline of the people in it (`PhotoDetector.outline`), 256 columns wide, a bit
/// for each point: to see why a head's width came out as it did.
/// And what it finds without the graphics chip, as in the background, with the seconds each took.
struct Found: Encodable {
    var detections: Detections?; var columns = 0; var rows = 0; var outline = Data()
    var onCPU: Detections?; var seconds: [Double] = []
}
struct Ask: Decodable { let name: String; let file: String; let caption: String }
let asks = try JSONDecoder().decode([Ask].self, from: Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1])))
var out: [String: Found] = [:]
for a in asks {
    guard let source = CGImageSourceCreateWithURL(URL(fileURLWithPath: a.file) as CFURL, nil),
          let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { continue }
    let crowd: Bool = PhotoAnalysis.captionCrowd(a.caption) != nil
    let began = Date()
    var found = Found(detections: PhotoDetector.detect(image, crowd: crowd))
    let then = Date()
    found.onCPU = PhotoDetector.detect(image, crowd: crowd, onCPU: true)
    found.seconds = [then.timeIntervalSince(began), Date().timeIntervalSince(then)]
    if let o = PhotoDetector.outline(VNImageRequestHandler(cgImage: image, orientation: .up, options: [:])) {
        let w = 256, h = max(1, 256 * image.height / image.width)
        var bits = [UInt8](repeating: 0, count: (w * h + 7) / 8)
        for y in 0..<h {
            for x in 0..<w where o.values[y * o.rows / h * o.columns + x * o.columns / w] >= 128 {
                bits[(y * w + x) / 8] |= 1 << UInt8((y * w + x) % 8)
            }
        }
        found.columns = w
        found.rows = h
        found.outline = Data(bits)
    }
    out[a.name] = found
}
try JSONEncoder().encode(out).write(to: URL(fileURLWithPath: CommandLine.arguments[2]))
"""


def main():
    with open(os.environ["GITHUB_EVENT_PATH"]) as f:
        inputs = json.load(f)["inputs"]
    public = X25519PublicKey.from_public_bytes(base64.b64decode(inputs["photos_key"].strip(), validate=True))
    photos = json.loads(inputs["photos"])
    work = pathlib.Path(tempfile.mkdtemp())
    for k, p in enumerate(photos):
        p["file"] = str(work / f"photo-{k}")
        request = urllib.request.Request(p["src"], headers={"User-Agent": "Mozilla/5.0"})
        with urllib.request.urlopen(request, timeout=60) as r, open(p["file"], "wb") as f:
            shutil.copyfileobj(r, f)
        p.setdefault("caption", "")
    (work / "asks.json").write_text(json.dumps(photos))
    source = work / "tool" / "Sources" / "photos"
    source.mkdir(parents=True)
    (work / "tool" / "Package.swift").write_text(PACKAGE % (HERE / "EditionsCore"))
    (source / "main.swift").write_text(MAIN)
    shutil.copy(HERE / "Editions" / "Photos" / "PhotoDetector.swift", source)
    built = subprocess.run(["swift", "build", "--package-path", str(work / "tool")], capture_output=True, text=True)
    if built.returncode:
        wrong = [x.split("/")[-1] for x in built.stdout.splitlines() if "error:" in x][:10]
        sys.exit("::error::The detection didn't build: " + "; ".join(wrong or [built.stderr[-500:]]))
    subprocess.run([str(work / "tool" / ".build" / "debug" / "photos"), str(work / "asks.json"), str(work / "out.json")],
                   check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=300)
    found = (work / "out.json").read_bytes()
    print("\n".join(lines(seal(found, public))))
    print(f"::notice::Photos looked at: {len(json.loads(found))} of {len(photos)}")


if __name__ == "__main__":
    try:
        main()
    except Exception as e:  # its text could quote a photo's address
        sys.exit(f"::error::Couldn't look at the photos ({type(e).__name__}).")
