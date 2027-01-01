#!/bin/bash
# Builds FreeFlow and packages it as a .dmg. Usage: ./make_dmg.sh 1.0.0
set -euo pipefail
cd "$(dirname "$0")"
VERSION="${1:?Give a version number, for example 1.0.0}"

rm -rf build dist
xcodebuild -project Dictation.xcodeproj -scheme Dictation \
  -configuration Release -derivedDataPath build \
  -destination 'generic/platform=macOS' \
  -skipMacroValidation -skipPackagePluginValidation \
  ARCHS=arm64 MARKETING_VERSION="$VERSION" \
  CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM= \
  build

APP="build/Build/Products/Release/FreeFlow.app"
codesign --verify --deep --strict "$APP"

mkdir -p dist/dmg
cp -R "$APP" dist/dmg/
ln -s /Applications dist/dmg/Applications
hdiutil create -volname FreeFlow -srcfolder dist/dmg -ov -format UDZO \
  "dist/FreeFlow-$VERSION.dmg"
rm -rf dist/dmg
echo "Done: dist/FreeFlow-$VERSION.dmg"
