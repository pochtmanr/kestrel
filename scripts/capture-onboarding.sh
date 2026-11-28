#!/bin/zsh
# Screenshots of every first-run state, for design review (not App Store shots).
#
#   scripts/capture-onboarding.sh                     # everything: 2 devices, 2 appearances, 3 languages, 2 text sizes
#   DEVICES=iphone LANGS=en MODES=light SIZES=3 scripts/capture-onboarding.sh
#   STATES="restore-unknown pin-saving" scripts/capture-onboarding.sh
#
# Uses `-welcome -onboarding <state>`: a throwaway Keychain, no network, so the
# wallet saved on the simulator is left alone. Output: build/onboarding-shots/.
set -e
cd "$(dirname "$0")/.."

APP=build/Build/Products/Debug-iphonesimulator/Kestrel.app
BUNDLE=com.simnetiq.kestrel
OUT=${OUT:-build/onboarding-shots}
WAIT=${WAIT:-2.5}

typeset -A SIMS
SIMS=(iphone "iPhone 18 Pro Max" ipad "iPad Pro 13-inch (M5)")

DEVICES=(${=DEVICES:-iphone ipad})
MODES=(${=MODES:-light dark})
LANGS=(${=LANGS:-en ru zh-Hans})
# 3 follows the system size (the default); 6 is the largest the app offers.
SIZES=(${=SIZES:-3 6})
STATES=(${=STATES:-welcome create create-loading create-failed confirm confirm-wrong confirm-saving confirm-failed \
  restore restore-partial restore-unknown restore-count restore-ready restore-checksum restore-failed restoring \
  pin pin-confirm pin-mismatch pin-saving pin-failed faceid faceid-declined ready home-empty \
  change-pin change-pin-done reinstall reinstall-remove})

if [[ -z "$SKIP_BUILD" ]]; then
  xcodebuild -project Kestrel.xcodeproj -scheme Kestrel -destination "platform=iOS Simulator,name=${SIMS[iphone]}" \
    -derivedDataPath build build -quiet
fi

for device in $DEVICES; do
  name=${SIMS[$device]}
  xcrun simctl boot "$name" 2>/dev/null || true
  xcrun simctl bootstatus "$name" >/dev/null
  xcrun simctl install "$name" "$APP"
  # A first launch after an install is slow enough to be caught mid-splash: spend it here.
  xcrun simctl launch --terminate-running-process "$name" $BUNDLE -welcome >/dev/null
  sleep 6
  # A first launch after an install is slow enough to be caught mid-splash: spend it here.
  xcrun simctl launch --terminate-running-process "$name" $BUNDLE -welcome >/dev/null
  sleep 6
  xcrun simctl status_bar "$name" override --time "9:41" --batteryState charged --batteryLevel 100 2>/dev/null || true
  for mode in $MODES; do
    for lang in $LANGS; do
      for size in $SIZES; do
        dir="$OUT/$device/$mode/$lang/size$size"
        mkdir -p "$dir"
        for state in $STATES; do
          args=(-welcome -app.language $lang -appearance $mode -app.textSize $size)
          [[ $state != welcome ]] && args+=(-onboarding $state)
          xcrun simctl launch --terminate-running-process "$name" $BUNDLE $args >/dev/null
          # The welcome screen waits out the splash and its staggered entrance.
          sleep $([[ $state == welcome ]] && echo 7 || echo $WAIT)
          xcrun simctl io "$name" screenshot "$dir/$state.png" >/dev/null 2>&1
        done
      done
    done
  done
  xcrun simctl terminate "$name" $BUNDLE 2>/dev/null || true
done
echo "Saved to $OUT"
