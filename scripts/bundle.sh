#!/bin/sh
# Assemble MacStetho.app in .build/app. Argument: a signing certificate name; ad hoc without one.
set -e
cd "$(dirname "$0")/.."
# SWIFT_FLAGS is split on purpose.
swift build -c release --product MacStethoApp ${SWIFT_FLAGS:-}
app=.build/app/MacStetho.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$(swift build -c release --show-bin-path ${SWIFT_FLAGS:-})/MacStethoApp" "$app/Contents/MacOS/MacStetho"
cp Resources/Info.plist "$app/Contents/Info.plist"
cp -R Resources/Fonts Resources/AppIcon.icns LICENSE "$app/Contents/Resources/"
codesign --force --sign "${1:--}" "$app"
echo "Built $app"
