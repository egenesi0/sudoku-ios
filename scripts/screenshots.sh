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

# the newest iOS runtime's iPhone, preferring a plain "Pro" model
udid=$(xcrun simctl list devices available -j | python3 -c '
import json, sys
best = None
for runtime, devices in json.load(sys.stdin)["devices"].items():
    if ".iOS-" not in runtime:
        continue
    version = tuple(int(x) for x in runtime.rsplit("iOS-", 1)[1].split("-"))
    for d in devices:
        name = d["name"]
        if not d.get("isAvailable", True) or not name.startswith("iPhone"):
            continue
        score = (version, "Pro" in name and "Max" not in name, name)
        if best is None or score > best[0]:
            best = (score, d["udid"])
print(best[1])
')
echo "Simulator: $(xcrun simctl list devices | grep "$udid")"

xcrun simctl boot "$udid" 2>/dev/null || true
xcrun simctl bootstatus "$udid" -b
xcrun simctl status_bar "$udid" override --time "9:41" --batteryState charged --batteryLevel 100 --wifiBars 3 --cellularBars 4
xcrun simctl install "$udid" "$app"

shots=(
  "1-play|-tab play -level medium -seed 7 -demoMoves 14"
  "2-new-game|-tab play -level hard -seed 3"
  "3-daily|-tab daily"
  "4-me|-tab me"
)

for appearance in light dark; do
  xcrun simctl ui "$udid" appearance "$appearance"
  for shot in "${shots[@]}"; do
    name="${shot%%|*}"
    args="${shot#*|}"
    xcrun simctl terminate "$udid" "$bundle_id" 2>/dev/null || true
    # shellcheck disable=SC2086
    xcrun simctl launch "$udid" "$bundle_id" $args >/dev/null
    sleep 4
    xcrun simctl io "$udid" screenshot "$out/$appearance-$name.png" >/dev/null
    echo "$out/$appearance-$name.png"
  done
done

xcrun simctl shutdown "$udid" || true
