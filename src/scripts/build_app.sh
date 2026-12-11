#!/bin/zsh
# Build LazyDock.app (release, ad-hoc signed) into build/.
# --install: also replace /Applications/LazyDock.app and launch it.
set -euo pipefail

root=${0:A:h:h:h}
cd "$root"

swift run -c release LazyDockChecks
swift build -c release --product LazyDock
bin="$(swift build -c release --show-bin-path)/LazyDock"

app="$root/build/LazyDock.app"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$bin" "$app/Contents/MacOS/LazyDock"

cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleIdentifier</key><string>io.github.jankylewis.lazydock</string>
    <key>CFBundleName</key><string>LazyDock</string>
    <key>CFBundleDisplayName</key><string>LazyDock</string>
    <key>CFBundleExecutable</key><string>LazyDock</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>0.1.0</string>
    <key>CFBundleVersion</key><string>1</string>
    <key>LSMinimumSystemVersion</key><string>14.0</string>
    <key>LSUIElement</key><true/>
    <key>NSHighResolutionCapable</key><true/>
    <key>UTExportedTypeDeclarations</key>
    <array><dict>
        <key>UTTypeIdentifier</key><string>io.github.jankylewis.lazydock.item</string>
        <key>UTTypeDescription</key><string>LazyDock dock tile</string>
        <key>UTTypeConformsTo</key><array><string>public.data</string></array>
    </dict></array>
    <key>NSAppleEventsUsageDescription</key><string>LazyDock asks Finder to empty the Trash when you choose Empty Trash.</string>
</dict>
</plist>
PLIST

# Sign with a stable identity when one exists, so macOS keeps the Accessibility permission
# across rebuilds (an ad-hoc signature changes every build and resets it).
# Override with LAZYDOCK_SIGN_IDENTITY="<name>" or "-" for ad-hoc.
identity=${LAZYDOCK_SIGN_IDENTITY:-$(security find-identity -v -p codesigning | awk -F'"' 'NR==1 && /"/ {print $2}')}
codesign --force --sign "${identity:--}" "$app"
echo "signed with: ${identity:-ad-hoc}"
echo "built: $app"

if [[ ${1:-} == "--install" ]]; then
    pkill -x LazyDock && sleep 1 || true
    ditto "$app" /Applications/LazyDock.app
    open -a /Applications/LazyDock.app
    echo "installed and launched: /Applications/LazyDock.app"
fi
