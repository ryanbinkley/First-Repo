# The Feedback button (for testing)

A small button in the bottom-right corner of every screen. Tapping it takes a screenshot (without the
button), asks for the tester's name the first time, and asks what should change. Each note records:

- **who:** the name given, and an ID made up once for the phone (the same phone always has the same ID);
- **when:** the tester's local time and time zone, and the same moment in UTC;
- **which app:** the version and build, the iPhone model, the iOS version;
- **where:** the edition, the story, the photo, how it was framed and what part of it was on screen, the
  scroll position, gallery mode's zoom.

TestFlight builds send each note as soon as it's saved to a **private** repository, `editions-feedback`, in
the same GitHub account as this one: the screenshot and the details as files, and an issue to track it. A note
that can't be sent (no connection) is sent the next time the app opens. Builds without the upload key (the
simulator, the UI tests) keep notes on the phone; the sheet can share them as pictures.

How notes are sorted and handled, and who reviews which, is in that repository's README. Nothing from the
notes is ever copied into this public repository.

## The upload key (once, from an iPad or a computer)

The key lets the app add notes to the feedback repository and nothing else. It goes into a GitHub secret, and
CI puts it into TestFlight builds only. Never paste it anywhere else.

1. On github.com: your picture → **Settings** → **Developer settings** → **Personal access tokens** →
   **Fine-grained tokens** → **Generate new token**.
2. **Token name:** ADN Editions feedback. **Expiration:** 90 days (a new one is needed after that).
3. **Repository access:** Only select repositories → **editions-feedback**.
4. **Permissions** → Repository permissions: **Contents: Read and write** and **Issues: Read and write**.
5. **Generate token**, and copy it.
6. In this repository: **Settings** → **Secrets and variables** → **Actions** → **New repository secret**.
   Name: `FEEDBACK_TOKEN`. Paste the key as the secret. **Add secret**.

The next TestFlight build checks the key with GitHub before using it: its summary says either "Feedback notes
from build N go to the private feedback repo" or why not (an expired key, or one without that repository).

## Before outside testers

The key is inside the app, so a tester who dug it out could read the other notes in the feedback repository.
With only the owner testing that's fine. Before others join, the upload should go through a small relay that
can only add notes.
