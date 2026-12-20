#!/usr/bin/env bash
# Takes screenshots of the app in the iOS Simulator, in light and dark mode.
# Runs on macOS (CI: .github/workflows/app.yml).
#
#   scripts/screenshots.sh build/Build/Products/Debug-iphonesimulator/Sudoku.app screenshots
#
# The app reads launch arguments (App/Sources/Launch.swift) to open each screen
# with a fixed puzzle, so the pictures are the same on every run.
set -euo pipefail

app="$1"
out="$2"
bundle_id="com.egenesio.sudoku"
mkdir -p "$out"

# Newest iOS runtime, and a simulator for a device type on it (created if missing).
runtime=$(xcrun simctl list runtimes available -j | python3 -c '
import json, sys
rs = [r for r in json.load(sys.stdin)["runtimes"] if r["platform"] == "iOS"]
print(max(rs, key=lambda r: tuple(int(x) for x in r["version"].split(".")))["identifier"])
')
echo "Runtime: $runtime"

# $1: device type name pattern (python regex). Prints a UDID, or nothing if no such type.
simulator() {
  xcrun simctl list -j | python3 -c '
import json, re, sys, subprocess
data = json.load(sys.stdin)
pattern, runtime = sys.argv[1], sys.argv[2]
for d in data["devices"].get(runtime, []):
    if d.get("isAvailable", True) and re.fullmatch(pattern, d["name"]):
        print(d["udid"]); sys.exit()
supported = {t["identifier"] for r in data["runtimes"] if r["identifier"] == runtime for t in r.get("supportedDeviceTypes", [])}
for t in sorted(data["devicetypes"], key=lambda t: t["name"], reverse=True):
    if re.fullmatch(pattern, t["name"]) and (not supported or t["identifier"] in supported):
        print(subprocess.check_output(["xcrun", "simctl", "create", t["name"], t["identifier"], runtime], text=True).strip()); sys.exit()
' "$1" "$runtime"
}

# $1 udid, $2 label, $3 content size, $4 appearances, $5... shots ("name|args")
shoot() {
  local udid="$1" label="$2" size="$3" appearances="$4"; shift 4
  echo "== $label: $(xcrun simctl list devices | grep "$udid")"
  xcrun simctl boot "$udid" 2>/dev/null || true
  xcrun simctl bootstatus "$udid" -b >/dev/null
  xcrun simctl status_bar "$udid" override --time "9:41" --batteryState charged --batteryLevel 100 --wifiBars 3 --cellularBars 4
  xcrun simctl ui "$udid" content_size "$size"
  xcrun simctl install "$udid" "$app"
  # The first launch on a fresh simulator can take longer than the wait below.
  xcrun simctl launch "$udid" "$bundle_id" >/dev/null
  sleep 10
  for appearance in $appearances; do
    xcrun simctl ui "$udid" appearance "$appearance"
    for shot in "$@"; do
      local name="${shot%%|*}" args="${shot#*|}"
      xcrun simctl terminate "$udid" "$bundle_id" 2>/dev/null || true
      # shellcheck disable=SC2086
      xcrun simctl launch "$udid" "$bundle_id" $args >/dev/null
      sleep 4
      xcrun simctl io "$udid" screenshot "$out/$label-$appearance-$name.png" >/dev/null
      echo "$out/$label-$appearance-$name.png"
    done
  done
  xcrun simctl shutdown "$udid" || true
}

play="2-play|-screen play -level hard -seed 3 -demoMoves 30"
home="1-home|-screen home -level medium -seed 7 -demoMoves 20"
shots=(
  "$home"
  "$play"
  "3-hint|-screen hint -level easy -seed 8 -demoMoves 12"
  "3b-videohint|-screen videohint -level easy -seed 8 -demoMoves 12"
  "4-win|-screen win -level hard -seed 3"
  "5-over|-screen over -level hard -seed 3 -demoMoves 40"
  "5b-continue|-screen continue -level hard -seed 3 -demoMoves 40"
  "6-daily|-screen daily"
  "7-me|-screen me -level hard"
  "7b-stats|-screen stats -level hard"
  "7c-trophies|-screen trophies"
  "8-settings|-screen settings"
  "9-onboarding|-screen onboarding"
  "9b-onboarding-rule|-screen onboarding -obPage 1 -obWalk 1"
  "9c-onboarding-play|-screen onboarding -obPage 2 -obWalk 1"
  "9d-onboarding-tools|-screen onboarding -obPage 3"
  "10-tips|-screen tips"
  "11-unlock|-screen unlock"
  "12-widgets|-screen widgets"
)

# The main set on a 6.3" Pro, light and dark.
shoot "$(simulator 'iPhone \d+ Pro')" pro large "light dark" "${shots[@]}"
# Dark mode with Settings > Pure black on (OLED).
shoot "$(simulator 'iPhone \d+ Pro')" pro-black large dark \
  "${home} -pureBlack YES" "${play} -pureBlack YES" \
  "6-daily|-screen daily -pureBlack YES" "7-me|-screen me -level hard -pureBlack YES" \
  "8-settings|-screen settings -pureBlack YES" "12-widgets|-screen widgets -pureBlack YES"
# Smallest and largest screens.
small=$(simulator 'iPhone SE.*' || true)
[ -n "$small" ] || small=$(simulator 'iPhone \d+e')
shoot "$small" small large dark "$home" "$play" "9c-onboarding-play|-screen onboarding -obPage 2"
shoot "$(simulator 'iPhone \d+ Pro Max')" max large dark "$play"
# Largest accessibility text size.
shoot "$(simulator 'iPhone \d+ Pro')" a11y-text accessibility-extra-extra-extra-large dark "$home" "$play"
# Other languages: German has the longest words, Japanese the other script.
shoot "$(simulator 'iPhone \d+ Pro')" lang large light \
  "it-home|-screen home -level medium -seed 7 -demoMoves 20 -AppleLanguages (it) -AppleLocale it_IT" \
  "de-play|-screen play -level hard -seed 3 -demoMoves 30 -AppleLanguages (de) -AppleLocale de_DE" \
  "de-settings|-screen settings -AppleLanguages (de) -AppleLocale de_DE" \
  "ja-hint|-screen hint -level easy -seed 8 -demoMoves 12 -AppleLanguages (ja) -AppleLocale ja_JP" \
  "fr-me|-screen me -level hard -AppleLanguages (fr) -AppleLocale fr_FR" \
  "de-onboarding|-screen onboarding -obPage 1 -AppleLanguages (de) -AppleLocale de_DE" \
  "ja-onboarding|-screen onboarding -AppleLanguages (ja) -AppleLocale ja_JP" \
  "es-daily|-screen daily -AppleLanguages (es) -AppleLocale es_ES"
