# The Feedback button (for testing)

A small button in the bottom-right corner of every screen. Tapping it takes a screenshot (without the
button), asks for the tester's name the first time, and asks what should change. Each note records:

- **who:** the name given, and an ID made up once for the phone (the same phone always has the same ID);
- **when:** the tester's local time and time zone, and the same moment in UTC;
- **which app:** the version and build, the iPhone model, the iOS version;
- **where:** the edition, the story, the photo, how it was framed and what part of it was on screen, the
  scroll position, gallery mode's zoom.

TestFlight builds send each note as soon as it's saved to a **private** repository, `editions-feedback`, in
the same GitHub account as this one: the screenshot and the details as files, and an issue to track it. They go
through the **feedback relay** (`supabase/functions/feedback`, on the Editions Supabase project), signed in as the
phone's guest, as its reading data is. The relay holds the GitHub key; the app has none. A note that can't be sent
(no connection, or the relay not set up yet) waits on the phone and goes the next time the app opens. Other
builds (the simulator, the UI tests) keep notes on the phone; the sheet can share them as pictures.

How notes are sorted and handled, and who reviews which, is in that repository's README. Nothing from the
notes is ever copied into this public repository.

## The relay (from Dec. 16, 2026)

Before Dec. 16, 2026, the GitHub key was inside the app, so a tester who dug it out could have read every note and
changed the feedback repository, even the list of the owner's phones. Before other testers joined, the key moved
to the relay, which can only add a note: its two files in `notes/<id>/` (never over files already there) and an
issue labeled **new**. It sets no other labels and writes nowhere else. Each issue also names the reader ID of
the guest sign-in the note came with, which the relay checks.

`GET …/functions/v1/feedback` answers `{"ready": true}` once its key is set and reaches the repository; the
TestFlight build says in its summary whether it was.

## The relay's key (once, from an iPad or a computer)

1. On github.com: your picture → **Settings** → **Developer settings** → **Personal access tokens** →
   **Fine-grained tokens** → **Generate new token**.
2. **Token name:** ADN Editions feedback relay. **Expiration:** 90 days (a new one is needed after that).
3. **Repository access:** Only select repositories → **editions-feedback**.
4. **Permissions** → Repository permissions: **Contents: Read and write** and **Issues: Read and write**.
5. **Generate token**, and copy it.
6. On supabase.com: the **Editions** project → **Edge Functions** → **Secrets** → add a secret named
   `FEEDBACK_GITHUB_TOKEN`, with the key as its value. Save.

Never paste it anywhere else. Once every phone has a build with the relay, delete the old key (the one in this
repository's `FEEDBACK_TOKEN` secret, inside builds before the relay) on github.com, and the secret here.
