# Apple setup for ADN Editions (from an iPad, no Mac needed)

One-time steps that let GitHub build ADN Editions and send it to TestFlight on your iPhone. They're
the Deets steps, shorter: you already have the Apple Developer Program and your Team ID, and this app
needs no iCloud or push capabilities. Do them in Safari on the iPad; allow about 15 minutes.

The app ships under your own developer account for now, like Radar and Flight Plan.

You'll need these four values for GitHub in step 4:

| Secret name     | What it is                                  |
|-----------------|---------------------------------------------|
| `APPLE_TEAM_ID` | Your 10-character Team ID (the same as for Deets) |
| `ASC_KEY_ID`    | An App Store Connect API key's ID           |
| `ASC_ISSUER_ID` | The issuer ID shown above your keys         |
| `ASC_KEY_P8`    | The full text of that key's `.p8` file      |

---

## 1. Your Team ID

[developer.apple.com/account](https://developer.apple.com/account) → **Membership details** → **Team ID**.
This is `APPLE_TEAM_ID`.

## 2. Register the app's bundle ID

ADN Editions uses the bundle ID **`com.ryanbinkley.adneditions`**, registered all lowercase. (Unlike
Deets, whose ID starts with a capital C. If Safari capitalizes it, that still works: the build uses the
bundle ID exactly as Apple has it.)

1. [developer.apple.com/account/resources/identifiers](https://developer.apple.com/account/resources/identifiers/list) → **+**.
2. Choose **App IDs** → **App** → Continue.
3. Description: `ADN Editions`. Bundle ID: **Explicit**, `com.ryanbinkley.adneditions`.
4. Leave every capability unticked.
5. Continue → Register.

## 3. Create the app in App Store Connect

1. [appstoreconnect.apple.com](https://appstoreconnect.apple.com) → **Apps** → **+** → **New App**.
2. Platform **iOS**. Name: `ADN Editions`. App Store names are unique, so if it's taken, use something like
   `ADN Editions Beta`. Only testers see it in TestFlight, and you can change it before any release.
3. Primary language: English (U.S.). Bundle ID: pick **com.ryanbinkley.adneditions**. SKU: `adneditions`.
   User access: Full Access.
4. Create. Nothing else on that page is needed for TestFlight.

## 4. The App Store Connect API key, into GitHub

The key belongs to your whole developer team, so the one you made for Deets works for ADN Editions too.
GitHub can't copy secrets between repositories, though, so the values have to be entered again here.

- **If you still have the Deets key's `.p8` text** (and its Key ID and Issuer ID), reuse them.
- **If not** (Apple lets you download a key only once): App Store Connect → **Users and Access** →
  **Integrations** → **App Store Connect API** → **Team Keys** → **+**. Name it `GitHub First-Repo`, Access
  **Admin** → Generate. Copy the **Issuer ID** and the new **Key ID**, then **Download** the key. To copy
  its text on an iPad: in **Files**, long-press the file → **Rename** → change `.p8` to `.txt` → open it
  → select all → Copy.

An API key comes in two pieces, and they go in different secrets: its **Key ID** (about 10 letters and
digits, shown in the Team Keys list) goes in `ASC_KEY_ID`; the **contents of its downloaded `.p8` file**
(several lines between `-----BEGIN PRIVATE KEY-----` and `-----END PRIVATE KEY-----`) go in `ASC_KEY_P8`.
Both must come from the same key. The Team ID and Issuer ID are the same for every key on the account.

Then, at [github.com/ryanbinkley/first-repo/settings/secrets/actions](https://github.com/ryanbinkley/first-repo/settings/secrets/actions)
→ **New repository secret**, once for each (if one already exists, tap its pencil and enter the new value):

- `APPLE_TEAM_ID`
- `ASC_KEY_ID`
- `ASC_ISSUER_ID`
- `ASC_KEY_P8` (the whole text, including the BEGIN and END lines)

Secrets are encrypted. Nobody can read them back, Claude included. First-Repo is public, but its secrets
aren't: GitHub never shows them, and this workflow runs only on your own pushes, never on other people's
pull requests.

The build makes or reuses an *Apple Distribution* certificate and makes a profile named
*ADN Editions App Store CI*. With the Deets key, it reuses the certificate Deets made. Leave them in place.

## 5. Get the build on your iPhone

1. Tell Claude the secrets are in. Claude pushes a commit marked `[testflight]`, and GitHub archives the
   app and uploads it.
2. Apple processes the build for 5 to 30 minutes. Then in App Store Connect → **ADN Editions** →
   **TestFlight** → **Internal Testing** → **+** → make a group (for example `ADN`) → add yourself →
   choose the build.
3. On the iPhone, open the invite email → **View in TestFlight** → **Install**.

After that, each new TestFlight build shows up on its own; tap **Update**. To add colleagues before the
app goes to the App Store, add them as internal testers (they need App Store Connect access on your
account), or set up an external group, which Apple reviews once.

---

### If something fails

The build's errors appear on the commit in GitHub (the red ✗ → **Details**), and Claude can read them.

- **"No app with bundle ID … in App Store Connect"**: step 3 isn't done yet, or the app was made with a different bundle ID.
- **"ASC_ISSUER_ID should be 36 characters …"**: the Issuer ID picked up an extra or wrong character. Copy it
  with the **Copy** button next to Issuer ID in App Store Connect (not by selecting the text) and paste it
  into the secret without typing anything.
- **"Apple rejected the key (401)"**: the Key ID, Issuer ID and `.p8` text must all come from the same Team Key.
- **"lacks permission (403)"** or **"Cloud signing permission error"**: the key needs **Admin** access.
- **"won't issue another distribution certificate"**: revoke an old *Apple Distribution* certificate you no longer use under Certificates, then build again.
