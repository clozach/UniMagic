#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<'TEXT'
Record one scripted take of the real UniMagic iPhone app in a temporary simulator.

  shoot.sh <take>     runs scripts/<take>.json; writes take.mp4, take.json and sheet.png
                      into $TMPDIR/unimagic-showcase/<take>/

Environment:
  SHOWCASE_APP     the Unimagic.app the take installs, built for the simulator. Default:
                   $TMPDIR/unimagic-reel/build/DerivedData/Build/Products/Debug-iphonesimulator/Unimagic.app,
                   which this makes, run from the top of the source:
                   UNIMAGIC_BUILD_ROOT="$TMPDIR/unimagic-reel/build" bash ios/build.sh simulator
  SHOWCASE_DEVICE  simulator device type (default: "iPhone 17 Pro")
TEXT
}

if [[ "${1:-}" == "" || "${1:-}" == "--help" || "${1:-}" == "-h" ]]; then usage; exit 0; fi

take="$1"
here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source_root="$(cd "$here/../../.." && pwd)"
script="$here/scripts/$take.json"
temp="${TMPDIR:-/tmp}"
work="${temp%/}/unimagic-showcase/$take"
reel_build="${temp%/}/unimagic-reel/build"
app="${SHOWCASE_APP:-$reel_build/DerivedData/Build/Products/Debug-iphonesimulator/Unimagic.app}"
device_type="${SHOWCASE_DEVICE:-iPhone 17 Pro}"
device_name="UniMagic showcase $take $$ (temporary)"
keyboard_id="com.clozach.unimagic.keyboard"
status_time="9:41"
status_battery_percent=100
status_cellular_bars=4
status_wifi_bars=3
calm_percent=60
calm_polls=5
calm_poll_seconds=2
calm_timeout_seconds=300
udid=""
recorder=""

[[ -f "$script" ]] || { echo "no take script at $script" >&2; exit 2; }
if [[ ! -d "$app" ]]; then
  echo "no UniMagic app build at $app" >&2
  if [[ -n "${SHOWCASE_APP:-}" ]]; then
    echo "SHOWCASE_APP must name a Unimagic.app built for the iOS simulator" >&2
  else
    echo "make it with:" >&2
    echo "  UNIMAGIC_BUILD_ROOT=\"$reel_build\" bash \"$source_root/ios/build.sh\" simulator" >&2
    echo "or set SHOWCASE_APP to another simulator build of Unimagic.app" >&2
  fi
  exit 2
fi

cleanup() {
  if [[ -n "$recorder" ]] && kill -0 "$recorder" 2>/dev/null; then kill -INT "$recorder" 2>/dev/null || true; wait "$recorder" 2>/dev/null || true; fi
  if [[ -n "$udid" ]]; then
    xcrun simctl shutdown "$udid" >/dev/null 2>&1 || true
    xcrun simctl delete "$udid" >/dev/null 2>&1 || true
  fi
}
trap cleanup EXIT INT TERM

epoch() { if [[ -n "${EPOCHREALTIME:-}" ]]; then echo "$EPOCHREALTIME"; else node -p 'Date.now() / 1000'; fi; }

build_runner() {
  rm -rf "$work/runner"
  mkdir -p "$work/runner"
  cp "$here/runner/project.yml" "$here/runner/"*.swift "$here/runner/"*.h "$work/runner/"
  (cd "$work/runner" && xcodegen generate >/dev/null)
  xcodebuild -project "$work/runner/ShowcaseTake.xcodeproj" -scheme ShowcaseTake \
    -destination "generic/platform=iOS Simulator" -derivedDataPath "$work/runner-build" \
    build-for-testing > "$work/runner-build.log" 2>&1 || { tail -20 "$work/runner-build.log" >&2; exit 1; }
}

make_simulator() {
  udid="$(xcrun simctl create "$device_name" "$device_type")"
  xcrun simctl boot "$udid"
  xcrun simctl bootstatus "$udid" -b >/dev/null
  xcrun simctl spawn "$udid" defaults write -g AppleKeyboards -array "en_US@sw=QWERTY;hw=Automatic" "$keyboard_id"
  xcrun simctl spawn "$udid" defaults write -g AppleKeyboardsExpanded -int 1
  xcrun simctl shutdown "$udid"
  xcrun simctl boot "$udid"
  xcrun simctl bootstatus "$udid" -b >/dev/null
  xcrun simctl ui "$udid" appearance light
  xcrun simctl status_bar "$udid" override --time "$status_time" --batteryState charged --batteryLevel "$status_battery_percent" --cellularBars "$status_cellular_bars" --wifiBars "$status_wifi_bars"
  xcrun simctl install "$udid" "$app"
}

simulator_cpu() {
  local root
  root="$(pgrep -f "launchd_sim .*/$udid/" | head -n 1 || true)"
  ps -Ao ppid=,pcpu= | awk -v root="${root:-none}" '$1 == root { sum += $2 } END { printf "%d\n", sum }'
}

wait_for_calm() {
  local calm=0 waited=0
  while (( calm < calm_polls )); do
    if (( waited >= calm_timeout_seconds )); then echo "the simulator is still busy after $calm_timeout_seconds s; recording anyway" >&2; return; fi
    if (( $(simulator_cpu) < calm_percent )); then calm=$((calm + 1)); else calm=0; fi
    sleep "$calm_poll_seconds"
    waited=$((waited + calm_poll_seconds))
  done
  echo "the simulator went quiet after $waited s"
}

record_take() {
  xcrun simctl io "$udid" recordVideo --codec h264 --force "$work/raw.mov" 2> "$work/recorder.log" &
  recorder=$!
  until grep -q "Recording started" "$work/recorder.log"; do
    kill -0 "$recorder" 2>/dev/null || { cat "$work/recorder.log" >&2; exit 1; }
    sleep 0.01
  done
  local started
  started="$(epoch)"
  local runner_failed=0
  TEST_RUNNER_SHOWCASE_SCRIPT="$work/script.json" TEST_RUNNER_SHOWCASE_OUT="$work" \
    xcodebuild -project "$work/runner/ShowcaseTake.xcodeproj" -scheme ShowcaseTake \
    -destination "platform=iOS Simulator,id=$udid" -derivedDataPath "$work/runner-build" \
    -collect-test-diagnostics never -parallel-testing-enabled NO \
    test-without-building > "$work/runner-test.log" 2>&1 || runner_failed=1
  local stopped
  stopped="$(epoch)"
  kill -INT "$recorder"
  wait "$recorder" || true
  recorder=""
  if (( runner_failed )); then grep -E "error:|XCTAssert|failed|not on screen" "$work/runner-test.log" >&2 || true; exit 1; fi

  local runtime version
  runtime="$(xcrun simctl list devices | awk -v id="$udid" '/^-- /{r=$0} index($0,id){print r}' | sed 's/^-- //; s/ --$//')"
  version="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$app/Info.plist") ($(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$app/Info.plist"))"
  printf '{"device": "%s", "runtime": "%s", "app": "UniMagic %s", "recordingStarted": %s, "recordingStopped": %s}\n' \
    "$device_type" "$runtime" "$version" "$started" "$stopped" > "$work/recording.json"
}

rm -rf "$work"
mkdir -p "$work"
cp "$script" "$work/script.json"
build_runner
make_simulator
wait_for_calm
record_take
cleanup
udid=""
node "$here/take.mjs" "$work"
echo "$work"
