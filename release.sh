#!/usr/bin/env bash
# Build the release downloads into dist/. Needs macOS with the Xcode command line tools.
set -euo pipefail
cd "$(dirname "$0")"
version=${1:-0.0.0}
version=${version#v}

rm -rf dist
app=dist/Ambidex.app
mkdir -p "$app/Contents/MacOS"
for arch in arm64 x86_64; do
  swiftc -O -suppress-warnings -target "$arch-apple-macos13.0" macos/ambidex.swift -o "dist/$arch"
done
lipo -create dist/arm64 dist/x86_64 -output "$app/Contents/MacOS/Ambidex"
rm dist/arm64 dist/x86_64
sed "s/VERSION/$version/" macos/Info.plist > "$app/Contents/Info.plist"
codesign --force --sign - "$app"
ditto -c -k --keepParent "$app" dist/ambidex-macos.zip

linux=dist/ambidex-linux
mkdir "$linux"
cp -R ambidex ambidex.desktop install.sh gnome-extension gnome-extension-legacy LICENSE README.md "$linux"
COPYFILE_DISABLE=1 tar -C dist -czf dist/ambidex-linux.tar.gz ambidex-linux
rm -r "$linux"
ls -lh dist
