#!/bin/sh
# Xcode Cloud runs this right after it clones the repository (it looks for ci_scripts/ beside the project,
# editions/Editions.xcodeproj). XcodeGen makes the project again from project.yml, as the GitHub workflow does
# (the committed copy is only there for Xcode Cloud to find, and needn't be current). Then the settings that are
# never committed go in Config/Secrets.xcconfig, as the GitHub workflow's TestFlight job writes them:
#   - DEVELOPMENT_TEAM, from Xcode Cloud's own CI_TEAM_ID;
#   - FEEDBACK_UPLOAD = relay, so the Feedback button sends notes through the feedback relay (supabase/functions/
#     feedback), which holds the GitHub key: the app has none. A note waits on the phone until the relay takes it.
# The build number: Xcode Cloud numbers its builds (CI_BUILD_NUMBER; the next number is set in App Store Connect,
# Xcode Cloud > Settings), and the project takes it, as the GitHub workflow passes 100 + its run number.
set -eu

cd "${CI_PRIMARY_REPOSITORY_PATH:?not in Xcode Cloud}/editions"

if [ -n "${CI_BUILD_NUMBER:-}" ]; then
  sed -i '' "s/^    CURRENT_PROJECT_VERSION: .*/    CURRENT_PROJECT_VERSION: \"$CI_BUILD_NUMBER\"/" project.yml
  echo "Build number $CI_BUILD_NUMBER"
fi

brew install xcodegen
xcodegen generate

: > Config/Secrets.xcconfig
if [ -n "${CI_TEAM_ID:-}" ]; then
  printf 'DEVELOPMENT_TEAM = %s\n' "$CI_TEAM_ID" >> Config/Secrets.xcconfig
fi
printf 'FEEDBACK_UPLOAD = relay\n' >> Config/Secrets.xcconfig
# Whether the relay is ready (its GitHub key set and reaching the repo); a build made before then sends its notes
# once it is.
RELAY=$(sed -n 's/^CDP_URL = //p' Config/Editions.xcconfig | sed 's#/\$()/#//#')
if curl -s --max-time 20 "$RELAY/functions/v1/feedback" | grep -q '"ready":true'; then
  echo "Feedback notes from this build go through the relay to the private feedback repo."
else
  echo "warning: the feedback relay isn't ready (its GitHub key isn't set, or doesn't reach the repo): notes wait on the phone until it is."
fi
