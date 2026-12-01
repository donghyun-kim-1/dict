#!/bin/bash
# Builds the executable and wraps it into <OUTPUT>/NaverDict.app.
#
#   CONFIG         debug | release                  (default: release)
#   ARCHS          architectures to build, e.g. "arm64" (default: this Mac's)
#   OUTPUT         directory that receives the app  (default: build)
#   SIGN_IDENTITY  codesign identity, "-" = ad hoc  (default: -)
#   SANDBOX        1 = sign with the App Sandbox entitlements, 0 = without (default: 1)
set -euo pipefail
cd "$(dirname "$0")/.."

config="${CONFIG:-release}"
identity="${SIGN_IDENTITY:--}"
sandbox="${SANDBOX:-1}"
app="${OUTPUT:-build}/NaverDict.app"

build_options=(--configuration "$config")
for arch in ${ARCHS:-}; do
    build_options+=(--arch "$arch")
done

swift build "${build_options[@]}" --product NaverDict
binaries="$(swift build "${build_options[@]}" --show-bin-path)"

rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$binaries/NaverDict" "$app/Contents/MacOS/NaverDict"
cp Bundle/Info.plist "$app/Contents/Info.plist"
cp Bundle/AppIcon.icns "$app/Contents/Resources/AppIcon.icns"
cp -R Bundle/en.lproj Bundle/ko.lproj "$app/Contents/Resources/"

if [ "$sandbox" = "1" ]; then
    codesign --force --sign "$identity" --entitlements Bundle/NaverDict.entitlements "$app"
else
    codesign --force --sign "$identity" "$app"
fi

echo "$app"
