# TestFlight builds with Xcode Cloud

Since Dec. 10, 2026, GitHub's Macs have often had no machine for our jobs. A job waits 15 minutes and GitHub gives up
("The job was not acquired by Runner of type hosted even after multiple attempts"). On Dec. 14 and 15, GitHub's
Apple-chip macOS 15 Macs took none of our 112 jobs, its macOS 26 Macs about 5 of 59, and its Intel Macs 2 of 18.
Other projects have reported the same thing since early December. Asking for one Mac instead of three didn't help.

Xcode Cloud is Apple's own build service. It builds the app on Apple's Macs, signs it with Apple's cloud signing
(no certificates or profiles to keep), uploads it to TestFlight and gives it to the internal testers. The Apple
Developer Program includes 25 hours of it a month. A TestFlight build takes about 15 to 25 minutes of that.

GitHub keeps what doesn't need a Mac: the core tests on Linux and the story service's tests, on every push, and the
UI tests on its Macs when it has one. Its TestFlight job stays too, in case Xcode Cloud is ever down.

## What each Xcode Cloud build does

1. Clones the branch.
2. Runs `ci_scripts/ci_post_clone.sh`, which:
   - makes the Xcode project from `project.yml` with XcodeGen, as GitHub does;
   - sets the build number to Xcode Cloud's;
   - sets the signing team to Xcode Cloud's;
   - writes the Feedback button's key from the workflow's `FEEDBACK_TOKEN`, after checking that it reaches the
     feedback repo.
3. Archives the app, uploads it to TestFlight and gives it to the internal testers.

## Once, on a Mac (about 20 minutes, plus Xcode's download)

Apple needs Xcode on a Mac to make the first workflow. This step links the app and the GitHub repository to Xcode
Cloud, and Apple's API can't do it. After this, everything happens in App Store Connect (an iPad is fine) or from
here, through Apple's API.

Any Mac with Xcode 16 or later will do (the project is in Xcode 16's format), including a borrowed one or a
cloud Mac rented by the hour. On Dec. 15, 2026, the owner chose a rented one: MacinCloud's Pay-As-You-Go plan
(30 hours of credit paid up front, at about $1 an hour) gives a user account on a Mac mini with Xcode, reached by
remote desktop, from an iPad too. No administrator rights are needed: the setup script installs nothing.

Nothing stays on the Mac but the folder the repository is cloned into. On a rented or borrowed Mac, finish by
removing the Apple ID from Xcode (Settings > Apple Accounts), signing out of GitHub in Safari, and deleting the
`First-Repo` folder.

1. **Xcode.** Install Xcode from the App Store and open it once, so it finishes installing. In Xcode > Settings >
   Apple Accounts, sign in with the Apple ID of the developer account.
2. **The project.** In Terminal:

   ```
   git clone -b claude/friendly-brown-9bgw1x https://github.com/ryanbinkley/First-Repo.git
   sh First-Repo/editions/scripts/xcode-cloud-setup.sh
   ```

   The script brings the project up to date with `project.yml` and opens it in Xcode.
3. **The workflow.** In Xcode, choose Integrate > Create Workflow… (on older Xcodes, Product > Xcode Cloud >
   Create Workflow…). Pick the Editions app. Xcode finds the app already in App Store Connect
   (`com.ryanbinkley.adneditions`). Before saving, click Edit Workflow and set:
   - **General:** name it `TestFlight`.
   - **Environment:** Xcode "Latest Release". Add two environment variables:
     - `FEEDBACK_REPO`: `ryanbinkley/editions-feedback`.
     - `FEEDBACK_TOKEN`, with Secret checked: a GitHub key for the feedback repo, made as `FEEDBACK.md`
       describes (a fine-grained token with only that repo, and Contents and Issues: read and write). This can
       also be added later in App Store Connect.
   - **Start Conditions:** builds start by hand or from here, not on every push. That keeps them inside the 25
     hours, and TestFlight gets a build when there's something to test. Remove "Branch Changes" and add "Manual
     Start" for the branch `claude/friendly-brown-9bgw1x`. If Xcode doesn't offer Manual Start, keep Branch
     Changes for that branch only. A commit with `[ci skip]` in its message then makes no build.
   - **Actions:** one Archive action for iOS, with Deployment Preparation "TestFlight (Internal Testing Only)".
     Remove any Test or Analyze action: the UI tests stay on GitHub, so Xcode Cloud's hours go to TestFlight
     builds.
   - **Post-Actions:** add TestFlight Internal Testing, with the internal group the builds go to now.
4. **GitHub access.** When asked, let Xcode Cloud reach the repository. The link installs Apple's Xcode Cloud app
   on GitHub: choose "Only select repositories" and pick `First-Repo`.
5. **The first build.** Choose Start Build, branch `claude/friendly-brown-9bgw1x`. It shows in Xcode and in App
   Store Connect, under the app's Xcode Cloud tab, and lands in TestFlight about 30 minutes later.

## Once, in App Store Connect (any browser)

- **Build number.** Under the app's Xcode Cloud settings, set the next build number to 300. A TestFlight upload
  needs a higher build number than any before it, and GitHub's builds are in the 240s. Xcode Cloud counts up from
  there.
- **The feedback key**, if it wasn't added in step 3: in the TestFlight workflow, under Environment.

## After that

A TestFlight build is a Start Build in App Store Connect, on the branch. Or I start one from here, through Apple's
API, from a GitHub job on Linux, which never waits for a Mac.
