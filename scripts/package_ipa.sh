#!/bin/bash
# Package the built .app into a standard (unsigned) .ipa.
# AltStore / Sideloadly will sign it with your Apple ID when you install it.
set -euo pipefail

APP="build/Build/Products/Release-iphoneos/TornFlightPlanner.app"

if [ ! -d "$APP" ]; then
  echo "ERROR: built app not found at $APP"
  exit 1
fi

rm -rf Payload TornFlightPlanner.ipa
mkdir -p Payload
cp -R "$APP" Payload/
zip -qry TornFlightPlanner.ipa Payload
rm -rf Payload

echo "Created $(pwd)/TornFlightPlanner.ipa"
