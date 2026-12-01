#!/bin/bash
# Builds the app for Apple silicon and packs it into a disk image:
# build/NaverDict-<version>.dmg, holding the app and a link to Applications.
# Intel Macs are not supported.
#
# SIGN_IDENTITY and SANDBOX are passed on to Tools/assemble-app.sh.
set -euo pipefail
cd "$(dirname "$0")/.."

version="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Bundle/Info.plist)"
staging="build/dist"
image="build/NaverDict-$version.dmg"

rm -rf "$staging"
mkdir -p "$staging"
ARCHS=arm64 OUTPUT="$staging" Tools/assemble-app.sh > /dev/null
ln -s /Applications "$staging/Applications"

rm -f "$image"
hdiutil create -quiet -volname "네이버사전" -srcfolder "$staging" -fs HFS+ -format UDZO "$image"
hdiutil verify -quiet "$image"

echo "$image"
