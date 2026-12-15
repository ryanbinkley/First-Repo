#!/bin/sh
# Xcode Cloud's one step on a Mac (editions/docs/XCODE_CLOUD.md): opens the app's Xcode project in Xcode,
# up to date with project.yml, where the first Xcode Cloud workflow is made. Run it in Terminal:
#
#   git clone -b claude/friendly-brown-9bgw1x https://github.com/ryanbinkley/First-Repo.git
#   sh First-Repo/editions/scripts/xcode-cloud-setup.sh
#
# Needs Xcode (from the App Store, opened once). Installs nothing: XcodeGen, which makes the project from
# project.yml, is downloaded to a temporary folder if the Mac doesn't have it.
set -eu
cd "$(dirname "$0")/.."

if ! xcodebuild -version >/dev/null 2>&1; then
  echo "Xcode isn't ready: install it from the App Store, open it once (it finishes installing), then run this again."
  exit 1
fi
xcodebuild -version | head -1

if command -v xcodegen >/dev/null 2>&1; then
  XCODEGEN=xcodegen
else
  TMP=$(mktemp -d)
  echo "Downloading XcodeGen…"
  curl -fsSL -o "$TMP/xcodegen.zip" https://github.com/yonaskolb/XcodeGen/releases/download/2.49.1/xcodegen.zip
  unzip -q "$TMP/xcodegen.zip" -d "$TMP"
  XCODEGEN="$TMP/xcodegen/bin/xcodegen"
fi
"$XCODEGEN" generate

echo
echo "Opening the project in Xcode. Next: Integrate > Create Workflow… (editions/docs/XCODE_CLOUD.md, step 3)."
open Editions.xcodeproj
