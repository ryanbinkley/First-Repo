#!/bin/sh
# Xcode Cloud runs this right after it clones the repository (it looks for ci_scripts/ beside the project,
# editions/Editions.xcodeproj). XcodeGen makes the project again from project.yml, as the GitHub workflow does
# (the committed copy is only there for Xcode Cloud to find, and needn't be current). Then the settings that are
# never committed go in Config/Secrets.xcconfig, as the GitHub workflow's TestFlight job writes them:
#   - DEVELOPMENT_TEAM, from Xcode Cloud's own CI_TEAM_ID;
#   - FEEDBACK_TOKEN and FEEDBACK_REPO, from the workflow's environment variables (FEEDBACK_TOKEN a secret one),
#     so the Feedback button sends notes to the private feedback repo. Without them notes stay on the phone.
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
TOKEN=$(printf %s "${FEEDBACK_TOKEN:-}" | tr -d '[:space:]')
if [ -n "$TOKEN" ]; then
  REPO="${FEEDBACK_REPO:-ryanbinkley/editions-feedback}"
  # Checked with GitHub first (never printed); a key that can't reach the repo would lose notes. Up to three tries:
  # GitHub answered 503 once (build 232), and that build kept its notes on the phone.
  for TRY in 1 2 3; do
    CODE=$(curl -s -o /dev/null -w "%{http_code}" -H "Authorization: Bearer $TOKEN" \
      -H "Accept: application/vnd.github+json" "https://api.github.com/repos/$REPO" || true)
    case "$CODE" in 5*|000) sleep 10 ;; *) break ;; esac
  done
  if [ "$CODE" = "200" ]; then
    printf 'FEEDBACK_TOKEN = %s\nFEEDBACK_REPO = %s\n' "$TOKEN" "$REPO" >> Config/Secrets.xcconfig
    echo "Feedback notes from this build go to the private feedback repo."
  else
    echo "warning: FEEDBACK_TOKEN can't reach $REPO (GitHub answered $CODE): this build keeps feedback notes on the phone."
  fi
else
  echo "No FEEDBACK_TOKEN: this build keeps feedback notes on the phone."
fi
unset TOKEN
