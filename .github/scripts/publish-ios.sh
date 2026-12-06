#!/usr/bin/env bash
set -euo pipefail

distribution=$1
tag="ios-$GITHUB_RUN_NUMBER"
releases=$(gh release list --limit 100 --json tagName,isDraft,isLatest)
state=$(jq -r --arg tag "$tag" '.[] | select(.tagName == $tag) | .isDraft' <<< "$releases")
if [[ $state == false ]]; then
  echo "Release $tag is already published."
  exit 0
fi

latest=true
previous=$(jq -r '.[] | select(.isLatest and (.tagName | test("^ios-[0-9]+$"))) | .tagName' <<< "$releases")
if [[ -n $previous ]]; then
  if (( GITHUB_RUN_NUMBER < ${previous#ios-} )); then
    # A retry of an older run must not change the feed for existing installations.
    latest=false
  else
    previous_source=$(mktemp)
    trap 'rm -f "$previous_source"' EXIT
    gh release download "$previous" --pattern source.json --output "$previous_source" --clobber
    python3 .github/scripts/sidestore.py check-newer "$previous_source" "$distribution/source.json"
  fi
fi

version=$(jq -er '.apps[0].versions[0].version' "$distribution/source.json")
build=$(jq -er '.apps[0].versions[0].buildVersion' "$distribution/source.json")
if [[ $state != true ]]; then
  # Create the tag at the commit that actually produced the IPA.
  gh release create "$tag" --target "$GITHUB_SHA" --draft \
    --title "Tachošmírák $version ($build)" --generate-notes
fi
gh release upload "$tag" "$distribution/Tachosmirak.ipa" \
  "$distribution/source.json" "$distribution/icon.png" --clobber
gh release edit "$tag" --draft=false --latest="$latest"
