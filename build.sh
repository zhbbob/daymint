#!/bin/bash
set -eu
if [ "$#" -eq 0 ]; then
  bundle="$(mktemp -d)/日进.app"
  create_zip=true
elif [ "$#" -eq 2 ] && [ "$1" = "--app-only" ]; then
  bundle="$2"
  case "$bundle" in /*.app) ;; *) bundle="$PWD/$bundle" ;; esac
  create_zip=false
else
  printf '%s\n' 'Usage: bash build.sh [--app-only PATH]' >&2
  exit 2
fi
cd "$(dirname "$0")"
cache="$(mktemp -d)"
trap 'rm -rf -- "$cache"' EXIT
out="$bundle/Contents"
mkdir -p "$out/MacOS" "$out/Resources"
xcrun swiftc -module-cache-path "$cache" -target arm64-apple-macosx14.0 Pay.swift Views.swift Extras.swift Moments.swift Journal.swift Studio.swift Reports.swift Palette.swift main.swift -o "$out/MacOS/Daymint"
cat > "$out/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleName</key><string>日进</string>
<key>CFBundleIdentifier</key><string>in.huib.daymint</string>
<key>CFBundleExecutable</key><string>Daymint</string>
<key>CFBundleIconFile</key><string>Daymint.icns</string>
<key>CFBundleVersion</key><string>8</string>
<key>CFBundleShortVersionString</key><string>1.1</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>LSUIElement</key><true/>
</dict></plist>
PLIST
cp Daymint.icns "$out/Resources/"
if [ -f LICENSE ]; then
  cp LICENSE "$out/Resources/LICENSE"
fi
codesign --force --sign - "$bundle"
codesign --verify --strict "$bundle"
echo "$bundle"
if "$create_zip"; then
  ditto -c -k --keepParent "$bundle" 日进.zip
fi
