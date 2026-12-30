# ADN Editions for iPhone

The native app for ADN Editions, the photo-first way to read the Anchorage Daily News. The design comes
from the mockup's final boards (Edition and StoryPlain); its log is `docs/adn-app/design-log.md`. The
plan is `docs/adn-app/ios-plan.md`.

It's built the way Deets is: no Mac. GitHub's Mac runners build it, and TestFlight delivers it.

## What's here

- **`EditionsCore/`**: a Swift package with everything that isn't screen code: the story format the story
  engine writes, photo framing (a port of the mockup's `frameFor`), the edition rules (Saved Edition,
  Clippings Edition, reading two-thirds, what leads the next edition) and story-mode measurements. Its tests
  check the framing against values computed by the mockup's own code
  (`docs/adn-app/story-engine/ios-fixtures.js`). It builds and tests on Linux too.
- **`Editions/`**: the SwiftUI app. For now it shows **made-up demo stories** with drawn stand-ins for photos
  (a dashed box marks each photo's region of interest, a dot its subject), so the framing can be checked
  before real stories arrive.
- **`EditionsUITests/`**: walks the app in the simulator and takes screenshots.
- **`project.yml`**: the XcodeGen spec. CI generates `Editions.xcodeproj` from it; the project is never
  committed.
- **`Config/Editions.xcconfig`**: the bundle ID.
- **`scripts/apple_signing.py`**: makes the signing certificate and App Store profile through Apple's API
  (from Deets).
- **`docs/APPLE_SETUP.md`**: the one-time Apple steps.

No adn.com stories, photos or bylines go in this folder: the repository is public. The app will read
adn.com's public feed on the phone.

## Builds

`.github/workflows/editions-ios.yml` runs on every push that changes `editions/`:

1. **Core tests (Linux)**: `swift test --package-path EditionsCore`.
2. **Build and UI tests (iPhone and iPad simulators)**, one after the other on one Mac, with Xcode 16 and an
   iOS 18 simulator (the pairing GitHub's Intel Macs run UI tests on reliably), then a Release build with the
   newest Xcode. Screenshots are saved with the run (*editions-screenshots*), and the iPad's are printed in
   the log.
3. **Upload to TestFlight**, beside step 2 (after step 1), only when the commit message includes
   `[testflight]` and the four Apple secrets are set, or in a manual run with "Upload to TestFlight" on. A
   manual run with "Run the UI tests" off, for a commit that already passed them, needs only the upload's
   Mac. Build numbers are 100 plus the run number. `TESTFLIGHT.md` notes what each build is for. A manual run
   with "check_build" set to a build number builds nothing: it waits until Apple has that build ready for
   testers (`scripts/testflight_status.py`), and takes a run number. One with "feedback_key" set
   collects what testers sent through TestFlight itself, encrypted to that key, since this repository is public
   (`scripts/testflight_feedback.py`); it takes a run number too. One with "photos" and "photos_key" set runs the
   phone's photo detection on those photos, encrypted the same way (`scripts/photo_detections.py`), to replay a
   framing that went wrong with no note to replay; it takes a run number as well. It gives each photo's detections
   twice, the second time on the main processor alone, as when iOS wakes the app in the background. One with
   "only_test" set to a UI test's name (`testPosts`) runs that one on the iPhone, and prints its pictures in the log.

TestFlight builds are moving to Xcode Cloud, which builds on Apple's Macs (`docs/XCODE_CLOUD.md`).

Failures show as annotations on the commit.

If a Mac job fails with "The job was not acquired by Runner … even after multiple attempts", GitHub had no
free Mac at the time (its Mac runners are sometimes short of capacity, and since Dec. 10, 2026, often). Nothing is wrong with the build: run
it again from the Actions tab (the run → **Re-run all jobs**), or push again. The Mac jobs use GitHub's
Intel Macs (`macos-15-intel`) because the Apple-chip pool was often full; `macos-15` is the other choice.
