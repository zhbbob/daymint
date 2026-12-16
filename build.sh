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
archive="${DAYMINT_SPARKLE_ARCHIVE:-$cache/Sparkle-2.11.0.tar.xz}"
if [ ! -f "$archive" ]; then
  curl --fail --location --silent --show-error https://github.com/sparkle-project/Sparkle/releases/download/2.11.0/Sparkle-2.11.0.tar.xz -o "$archive"
fi
echo "34940e60a4f8a0b1c3bcbb8a6ecc15a0708b55d0b667e9a3bfc732df354bb89e  $archive" | shasum -a 256 -c -
tar -xf "$archive" -C "$cache"
mkdir -p "$out/Frameworks"
ditto "$cache/Sparkle.framework" "$out/Frameworks/Sparkle.framework"
cp "$cache/LICENSE" "$out/Resources/Sparkle-LICENSE"
xcrun swiftc -F "$out/Frameworks" -framework Sparkle -Xlinker -rpath -Xlinker @executable_path/../Frameworks -module-cache-path "$cache" -target arm64-apple-macosx14.0 Language.swift Pay.swift Views.swift Extras.swift Moments.swift Journal.swift Studio.swift Reports.swift Palette.swift Feedback.swift Audio.swift Motion.swift MotionViews.swift Goods.swift main.swift -o "$out/MacOS/Daymint"
cat > "$out/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleName</key><string>日进</string>
<key>CFBundleIdentifier</key><string>in.huib.daymint</string>
<key>CFBundleExecutable</key><string>Daymint</string>
<key>CFBundleIconFile</key><string>Daymint.icns</string>
<key>CFBundleVersion</key><string>19</string>
<key>CFBundleShortVersionString</key><string>1.3</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>SUFeedURL</key><string>https://daymint.huib.in/updates/preview.xml</string>
<key>SUPublicEDKey</key><string>5hUhlEIPySoFjg41h8vt3lSzh7SjsyzNVxIhcJrJLgs=</string>
<key>SUEnableAutomaticChecks</key><true/>
<key>SUAutomaticallyUpdate</key><true/>
<key>SUVerifyUpdateBeforeExtraction</key><true/>
<key>SUEnableSystemProfiling</key><false/>
<key>LSUIElement</key><true/>
</dict></plist>
PLIST
if [ "${DAYMINT_HOMEBREW:-0}" = 1 ]; then
  /usr/libexec/PlistBuddy -c 'Add :DaymintHomebrewManaged bool true' "$out/Info.plist"
  /usr/libexec/PlistBuddy -c 'Set :SUEnableAutomaticChecks false' "$out/Info.plist"
  /usr/libexec/PlistBuddy -c 'Set :SUAutomaticallyUpdate false' "$out/Info.plist"
fi
mkdir -p "$out/Resources/Sounds"
cp -X Sounds/*.wav Sounds/CREDITS.txt "$out/Resources/Sounds/"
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
