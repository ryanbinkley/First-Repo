# The reader's devices

The owner, Dec. 18, 2026: "Does my edition progress sync between devices? If i start an edition on the phone,
does it pick up at the same place on the iPad? If not can we build that?"

The reader's phone and iPad share their edition and their place in it, so the next device they pick up starts
where they left off.

## How

Through iCloud's key-value store (`NSUbiquitousKeyValueStore`, `Editions/App/DeviceSync.swift`). It needs no
sign-in in the app and nothing on our servers. iOS keeps the values with the reader's Apple Account and passes
them to their other devices signed in to the same account, usually within seconds to a minute (iOS decides when).
The store holds 1 MB in all for the app. Each value is compressed JSON:

| Key | What | When two devices differ |
| --- | --- | --- |
| `sync.edition.v1` | The reader's edition (its stories, why each is there), their place in it (`ReadingPlace`: the card in front or the story open and how far into its text, and when), and how far into each of its stories they got (`Reading`) | The later place wins, with its edition |
| `sync.reader.v1` | What they've read, been to the end of, opened, swiped past, saved and clipped (`Reader`) | Merged (`Reader.merge`): a story read, opened or swiped past on either counts on both. For a story saved or unsaved, clipped or unclipped on both, the later change wins |
| `sync.kept.v1` | Their saved and clipped stories, newest first, as many as fit, so the other device has them after they've left the feed | Each device adds the stories it doesn't have |
| `sync.schedule.v1` | Their editions, times and reminders, and when they were set | The later setting wins. Each device sets its own reminders |

The rules are in EditionsCore (`Reader.merge`, `Reading.merge`, `ReadingPlace`) and are tested on Linux
(`DeviceSyncTests`).

## Picking up

A place from another device takes over when the reader moved there after their last move on this device (a
second's leeway for the clocks), and it's in the edition due now. A place in an earlier edition is behind. The
device then:

- shows that edition instead of its own (its own, made for the same time, gives way: its saved stories get
  their turn later);
- leaves out the stories read, except the one the reader is in;
- turns to the card the reader was on (or the edition's end);
- if they were in a story, opens it and scrolls to the same share of its text. The phone and the iPad lay the
  text out differently, so the place is a share of the text, not a scroll position. Both measure it from the top
  of the first text card to the bottom of the last.

This happens when the app opens or comes back, and when another device's values arrive while it's open. After
the app closes and opens again, one device also picks up its own place.

Only the reader's moves count as a place: a card turned, a story opened, scrolled or closed. Not the edition
made when its time comes, and not the edition or story opening where the app picked up a place (for four
seconds after). A device shares again only what the other doesn't have yet, so two devices never answer each
other without end.

The Saved Edition, the Clippings Edition and More of Today don't move the place. The reader's place stays in their
edition.

## What it needs

- **The App ID has iCloud.** CI's TestFlight build turns it on through the App Store Connect API
  (`scripts/apple_signing.py`, `ensure_icloud`). It then signs with `Config/Editions.entitlements` (the key-value
  store) when the new App Store profile has it. If Apple won't turn it on, the build goes out without the
  entitlement, and without sharing, with a warning in the run. In that case, turn on iCloud for the App ID in
  Certificates, Identifiers & Profiles → Identifiers, and build again.
- **The reader is signed in to iCloud on both devices, with the same Apple Account.** If they aren't, each
  device keeps its own, as before.
- Builds without the entitlement (the simulator tests, a Mac without the capability) build and run as before.
  The store then keeps the values only on the device. The UI tests (the demo stories) don't share or pick up.

Feedback notes carry a "Sync" line: where the reader's place came from (this device or another, how long ago),
where it is, and how big each shared value is.

## Not yet

- Events still come from each device's own reader in our CDP: the phone and the iPad count as two readers.
- The end card's reading days and streak are counted on each device.
- Onboarding answers aren't shared: a new device asks again. The edition it shows still comes from the other
  device once the reader moves there.
