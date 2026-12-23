#!/usr/bin/env bash
set -euo pipefail

if [ "$#" -lt 2 ]; then
  echo "Usage: $0 <app-path> <out-dir>" >&2
  exit 1
fi

APP_PATH="$1"
OUT_DIR="$2"
BUNDLE_ID="com.emirhansonmez.pinone"

if [ ! -d "$APP_PATH" ]; then
  echo "App bundle not found: $APP_PATH" >&2
  exit 1
fi

mkdir -p "$OUT_DIR"

DEVICES_JSON="$(xcrun simctl list devices available -j)"

IPHONE_UDID="$(
  printf '%s' "$DEVICES_JSON" | python3 -c '
import json, re, sys

data = json.load(sys.stdin)
devices_by_runtime = data.get("devices", {})

def runtime_key(rid):
    if "SimRuntime.iOS-" not in rid:
        return None
    return tuple(int(x) for x in re.findall(r"\d+", rid))

def natural_key(name):
    parts = re.split(r"(\d+)", name)
    return tuple((0, int(p)) if p.isdigit() else (1, p) for p in parts)

ios_runtimes = []
for rid, devs in devices_by_runtime.items():
    rk = runtime_key(rid)
    avail = [d for d in devs if d.get("isAvailable", False) and "iPhone" in d.get("name", "")]
    if rk is not None and avail:
        ios_runtimes.append((rk, avail))

ios_runtimes.sort(key=lambda x: x[0], reverse=True)
if not ios_runtimes:
    sys.stderr.write("Could not find an available iPhone simulator.\n")
    sys.exit(1)

pool = ios_runtimes[0][1]
pref = [d for d in pool if "Pro Max" in d.get("name", "")]
chosen = sorted(pref if pref else pool, key=lambda d: natural_key(d.get("name", "")), reverse=True)[0]
print(chosen["udid"])
'
)"

xcrun simctl boot "$IPHONE_UDID" >/dev/null 2>&1 || true
xcrun simctl bootstatus "$IPHONE_UDID" -b
xcrun simctl status_bar "$IPHONE_UDID" override --time 9:41 --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3
xcrun simctl ui "$IPHONE_UDID" appearance dark
xcrun simctl install "$IPHONE_UDID" "$APP_PATH"

capture() {
  local name="$1"
  shift
  local marker="${name}-$$-${RANDOM}"
  xcrun simctl launch --terminate-running-process "$IPHONE_UDID" "$BUNDLE_ID" -demo -ready-marker "$marker" "$@" >/dev/null ||
    { sleep 5; xcrun simctl launch --terminate-running-process "$IPHONE_UDID" "$BUNDLE_ID" -demo -ready-marker "$marker" "$@" >/dev/null; }
  local deadline=$((SECONDS + 20))
  local ready_file=""
  while [ "$SECONDS" -lt "$deadline" ]; do
    if [ -z "$ready_file" ]; then
      local data_dir
      data_dir="$(xcrun simctl get_app_container "$IPHONE_UDID" "$BUNDLE_ID" data 2>/dev/null || true)"
      if [ -n "$data_dir" ]; then
        ready_file="${data_dir}/tmp/pinone-ready-${marker}"
      fi
    fi
    if [ -n "$ready_file" ] && [ -f "$ready_file" ]; then
      break
    fi
    sleep 0.2
  done
  sleep 0.5
  xcrun simctl io "$IPHONE_UDID" screenshot --type=png "$OUT_DIR/${name}.png" >/dev/null 2>&1 ||
    xcrun simctl io "$IPHONE_UDID" screenshot --type=png --display=1 "$OUT_DIR/${name}.png" >/dev/null
}

capture "search-ap3248" -screen search -query ap3248
capture "search-lm3" -screen search -query lm3
capture "search-l2j" -screen search -query l2j
capture "search-atmega" -screen search -query atmega
capture "search-empty" -screen search
capture "detail-ap3428-fb" -screen detail -part ap3428 -pin FB
capture "detail-ap3428-a-tsot25" -screen detail -part ap3428 -variant a-tsot25
capture "detail-atmega328p-tqfp32" -screen detail -part atmega328p -variant tqfp-32
capture "detail-stm32f103c8" -screen detail -part stm32f103c8
capture "detail-lm317-to220" -screen detail -part lm317 -variant to220
capture "detail-ne555" -screen detail -part ne555
capture "detail-ap3428-calculator" -screen detail -part ap3428 -scroll calculator
capture "detail-status-ai" -screen detail -part ne555
capture "detail-status-crosschecked" -screen detail -part lm317 -variant to220
capture "detail-stm32-fullscreen-zoom" -screen detail -part stm32f103c8 -fullscreen -zoom 3 -pin PA9
capture "detail-stm32-find-pa9" -screen detail -part stm32f103c8 -find PA9
capture "detail-ap3428-package-trap" -screen detail -part ap3428 -variant tsot25
capture "detail-ap3428-comparison-sheet" -screen detail -part ap3428 -variant tsot25 -compare
capture "detail-ap3428-source-page" -screen detail -part ap3428 -variant tsot25 -page 2 -scroll datasheet-source
capture "search-l2j-candidates" -screen search -query l2j -demo-marking L2J
capture "pdf-card-ap3428" -screen pdfcard -part ap3428 -variant tsot25 -page 2
capture "explore-grid" -screen explore
capture "explore-group-power" -screen group -group power-supply
capture "explore-category-ldo-filtered" -screen category -category ldo -manufacturer "Texas Instruments"
capture "settings" -screen settings

xcrun simctl shutdown "$IPHONE_UDID" >/dev/null 2>&1 || true
