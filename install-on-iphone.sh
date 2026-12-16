#!/bin/zsh
# One-step installer for Stardive on Scott's iPhone.
# Plug in your iPhone via USB cable, unlock it, sign into Xcode -> Settings -> Accounts once, then run this script
# (or tell Antigravity "my iPhone is plugged in, install Stardive now").
set -euo pipefail

cd "$(dirname "$0")"
PREFIX="com.ghostlab.stardive"

echo "1. Checking for a connected iPhone..."
DEVICE_ID=$(xcrun devicectl list devices --columns Identifier,Name,State 2>/dev/null | awk 'NR>2 && /connected|available/ {print $1; exit}')
if [ -z "${DEVICE_ID:-}" ]; then
  echo "No iPhone detected. Plug your iPhone into the Mac Mini with a USB cable, unlock it, and tap Trust This Computer."
  exit 1
fi
echo "   Found iPhone: $DEVICE_ID"

echo "2. Building and installing the on-phone touch runner (iCTRL)..."
(
  cd vendor/iCTRL
  ICTRL_BUNDLE_PREFIX="$PREFIX" make ipa
  xcrun devicectl device install app --device "$DEVICE_ID" iCTRLUITests-Runner.ipa
  xcrun devicectl device process launch --device "$DEVICE_ID" "${PREFIX}.ictrl.uitests.xctrunner" || true
)

echo "3. Opening USB tunnels (ports 8200 and 8201)..."
pkill -f "iproxy 8200:8200" 2>/dev/null || true
pkill -f "iproxy 8201:8201" 2>/dev/null || true
/opt/homebrew/bin/iproxy 8200:8200 -u "$DEVICE_ID" >/tmp/stardive-iproxy-8200.log 2>&1 &
/opt/homebrew/bin/iproxy 8201:8201 -u "$DEVICE_ID" >/tmp/stardive-iproxy-8201.log 2>&1 &
sleep 2

echo "4. Pairing with the runner..."
echo "   Look at your iPhone: long-press the 'Authorization Request' notification and tap Allow."
/usr/bin/python3 vendor/iCTRL/Scripts/ictrl_rpc.py --host 127.0.0.1:8200 pair --name mac-mini

echo "5. Building and installing the Stardive app on your iPhone..."
STARDIVE_DEVICE="$DEVICE_ID" tools/run_on_phone.sh

echo "6. Sending your GhostLab ($0) key to Stardive's Keychain..."
tools/push_keys.sh

echo ""
echo "DONE! Open Stardive on your iPhone, tap Talk, allow the pairing popup once, then swipe home and talk!"
