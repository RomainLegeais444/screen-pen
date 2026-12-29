#!/bin/bash
# Compile Screen Pen, assemble l'appli, la signe et l'installe dans /Applications.
# Usage : ./build.sh            (construit et installe)
#         ./build.sh --no-install
set -euo pipefail
cd "$(dirname "$0")"

APP_NAME="Screen Pen"
BUNDLE_ID="studio.liberum.screenpen"
VERSION="1.0.0"
# Assemblage hors du Bureau : iCloud y colle des attributs Finder que codesign refuse.
STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT
APP="$STAGE/$APP_NAME.app"

echo "1/4 Compilation…"
swift build -c release

echo "2/4 Assemblage de l'appli…"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp ".build/release/ScreenPen" "$APP/Contents/MacOS/ScreenPen"
# Icône Icon Composer (S blanc sur rouge, en mode clair comme en mode sombre) compilée en Assets.car + AppIcon.icns de secours.
xcrun actool Resources/AppIcon.icon --compile "$APP/Contents/Resources" --platform macosx \
    --minimum-deployment-target 26.0 --app-icon AppIcon --output-partial-info-plist "$STAGE/icone-partiel.plist" >/dev/null
[ -f "$APP/Contents/Resources/Assets.car" ] || { echo "Erreur : l'icône n'a pas été compilée."; exit 1; }

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key><string>$APP_NAME</string>
    <key>CFBundleDisplayName</key><string>$APP_NAME</string>
    <key>CFBundleIdentifier</key><string>$BUNDLE_ID</string>
    <key>CFBundleExecutable</key><string>ScreenPen</string>
    <key>CFBundleIconFile</key><string>AppIcon</string>
    <key>CFBundleIconName</key><string>AppIcon</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>$VERSION</string>
    <key>CFBundleVersion</key><string>$VERSION</string>
    <key>LSMinimumSystemVersion</key><string>15.0</string>
    <key>LSUIElement</key><true/>
    <key>NSHighResolutionCapable</key><true/>
    <key>NSMicrophoneUsageDescription</key><string>Screen Pen enregistre ta voix dans les vidéos d'écran quand le micro est allumé.</string>
</dict>
</plist>
PLIST

echo "3/4 Signature…"
# Certificat local stable s'il existe (macOS garde alors les autorisations d'une version à l'autre), sinon signature ad hoc.
SIGN_ID="Screen Pen Local Signing"
if ! security find-identity -p codesigning | grep -q "$SIGN_ID"; then
    echo "   Certificat « $SIGN_ID » absent : signature ad hoc (autorisations à redonner après chaque build)."
    SIGN_ID="-"
fi
xattr -cr "$APP"
# Protection renforcée (hardened runtime) : aucun autre programme ne peut injecter son code dans l'appli.
codesign --force --sign "$SIGN_ID" --identifier "$BUNDLE_ID" --options runtime \
    --entitlements Resources/ScreenPen.entitlements "$APP"
codesign --verify --strict "$APP"

if [ "${1:-}" = "--no-install" ]; then
    rm -rf "build/$APP_NAME.app"
    mkdir -p build
    cp -R "$APP" "build/$APP_NAME.app"
    echo "4/4 Installation ignorée. Appli : build/$APP_NAME.app"
    exit 0
fi

echo "4/4 Installation dans /Applications…"
pkill -x ScreenPen 2>/dev/null || true
sleep 0.5
rm -rf "/Applications/$APP_NAME.app"
cp -R "$APP" "/Applications/$APP_NAME.app"
echo "Terminé : /Applications/$APP_NAME.app"
