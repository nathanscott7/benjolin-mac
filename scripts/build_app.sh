#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

APP_NAME="Benjolin"
BUNDLE_ID="com.benjolin.mac"
DIST_DIR="$ROOT_DIR/dist"
APP_BUNDLE="$DIST_DIR/$APP_NAME.app"
DMG_PATH="$DIST_DIR/$APP_NAME.dmg"

echo "==> Building Release binary with Swift Package Manager..."
swift build -c release

BIN_PATH="$(swift build -c release --show-bin-path)/$APP_NAME"
if [[ ! -f "$BIN_PATH" ]]; then
  echo "ERROR: Built binary not found at $BIN_PATH" >&2
  exit 1
fi

echo "==> Assembling $APP_BUNDLE..."
rm -rf "$APP_BUNDLE" "$DMG_PATH"
mkdir -p "$APP_BUNDLE/Contents/MacOS" "$APP_BUNDLE/Contents/Resources"

cp "$BIN_PATH" "$APP_BUNDLE/Contents/MacOS/$APP_NAME"
chmod +x "$APP_BUNDLE/Contents/MacOS/$APP_NAME"

# Generate cel-shaded cartoon Benjolin .icns icon using macOS CoreGraphics + iconutil
ICONSET_DIR="$DIST_DIR/$APP_NAME.iconset"
rm -rf "$ICONSET_DIR"
mkdir -p "$ICONSET_DIR"

swift - "$ICONSET_DIR" <<'SWIFT'
import AppKit
import Foundation

let outDir = CommandLine.arguments[1]
let sizes: [(Int, String)] = [
    (16, "icon_16x16.png"),
    (32, "icon_16x16@2x.png"),
    (32, "icon_32x32.png"),
    (64, "icon_32x32@2x.png"),
    (128, "icon_128x128.png"),
    (256, "icon_128x128@2x.png"),
    (256, "icon_256x256.png"),
    (512, "icon_256x256@2x.png"),
    (512, "icon_512x512.png"),
    (1024, "icon_512x512@2x.png")
]

func renderIcon(px: Int) -> Data? {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: px,
        pixelsHigh: px,
        bitsPerSample: 8,
        samplesPerPixel: 4,
        hasAlpha: true,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    )!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    guard let ctx = NSGraphicsContext.current?.cgContext else { return nil }

    let s = CGFloat(px)
    let ink = CGColor(srgbRed: 0x25/255.0, green: 0x23/255.0, blue: 0x38/255.0, alpha: 1)
    let teal = CGColor(srgbRed: 0x59/255.0, green: 0xC4/255.0, blue: 0xB6/255.0, alpha: 1)
    let yellow = CGColor(srgbRed: 0xFF/255.0, green: 0xD8/255.0, blue: 0x4D/255.0, alpha: 1)
    let pink = CGColor(srgbRed: 0xFF/255.0, green: 0x8A/255.0, blue: 0xB4/255.0, alpha: 1)
    let screen = CGColor(srgbRed: 0x17/255.0, green: 0x33/255.0, blue: 0x30/255.0, alpha: 1)
    let mint = CGColor(srgbRed: 0x7C/255.0, green: 0xFF/255.0, blue: 0xCB/255.0, alpha: 1)

    // Rounded seafoam chassis
    let inset = s * 0.08
    let rect = CGRect(x: inset, y: inset, width: s - inset * 2, height: s - inset * 2)
    let bgPath = CGPath(roundedRect: rect, cornerWidth: s * 0.22, cornerHeight: s * 0.22, transform: nil)
    ctx.setFillColor(teal)
    ctx.addPath(bgPath)
    ctx.fillPath()
    ctx.setStrokeColor(ink)
    ctx.setLineWidth(max(1.5, s * 0.045))
    ctx.addPath(bgPath)
    ctx.strokePath()

    // Phosphor oscilloscope screen in upper half
    let scrRect = CGRect(x: s * 0.20, y: s * 0.54, width: s * 0.60, height: s * 0.24)
    let scrPath = CGPath(roundedRect: scrRect, cornerWidth: s * 0.06, cornerHeight: s * 0.06, transform: nil)
    ctx.setFillColor(screen)
    ctx.addPath(scrPath)
    ctx.fillPath()
    ctx.setStrokeColor(ink)
    ctx.setLineWidth(max(1.0, s * 0.03))
    ctx.addPath(scrPath)
    ctx.strokePath()

    // Chaotic waveform zig-zag inside screen
    ctx.setStrokeColor(mint)
    ctx.setLineWidth(max(1.2, s * 0.035))
    ctx.setLineCap(.round)
    ctx.setLineJoin(.round)
    ctx.move(to: CGPoint(x: s * 0.26, y: s * 0.65))
    ctx.addLine(to: CGPoint(x: s * 0.36, y: s * 0.72))
    ctx.addLine(to: CGPoint(x: s * 0.46, y: s * 0.60))
    ctx.addLine(to: CGPoint(x: s * 0.56, y: s * 0.73))
    ctx.addLine(to: CGPoint(x: s * 0.66, y: s * 0.61))
    ctx.addLine(to: CGPoint(x: s * 0.74, y: s * 0.67))
    ctx.strokePath()

    // Two chunky cartoon knobs in lower half
    let knobR = s * 0.13
    for (cx, fill) in [(s * 0.34, yellow), (s * 0.66, pink)] {
        let cy = s * 0.31
        let kRect = CGRect(x: cx - knobR, y: cy - knobR, width: knobR * 2, height: knobR * 2)
        ctx.setFillColor(fill)
        ctx.fillEllipse(in: kRect)
        ctx.setStrokeColor(ink)
        ctx.setLineWidth(max(1.2, s * 0.032))
        ctx.strokeEllipse(in: kRect)
        ctx.move(to: CGPoint(x: cx, y: cy))
        ctx.addLine(to: CGPoint(x: cx + knobR * 0.45, y: cy + knobR * 0.55))
        ctx.strokePath()
    }

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])
}

for (px, filename) in sizes {
    if let data = renderIcon(px: px) {
        try? data.write(to: URL(fileURLWithPath: outDir).appendingPathComponent(filename))
    }
}
SWIFT

iconutil -c icns "$ICONSET_DIR" -o "$APP_BUNDLE/Contents/Resources/AppIcon.icns"
rm -rf "$ICONSET_DIR"

cat > "$APP_BUNDLE/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key>
  <string>$APP_NAME</string>
  <key>CFBundleDisplayName</key>
  <string>$APP_NAME</string>
  <key>CFBundleIdentifier</key>
  <string>$BUNDLE_ID</string>
  <key>CFBundleVersion</key>
  <string>1.0.0</string>
  <key>CFBundleShortVersionString</key>
  <string>1.0.0</string>
  <key>CFBundleExecutable</key>
  <string>$APP_NAME</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleIconFile</key>
  <string>AppIcon</string>
  <key>LSMinimumSystemVersion</key>
  <string>13.0</string>
  <key>LSApplicationCategoryType</key>
  <string>public.app-category.music</string>
  <key>NSHighResolutionCapable</key>
  <true/>
</dict>
</plist>
PLIST

echo "==> Ad-hoc code signing $APP_BUNDLE..."
codesign --force --deep --sign - "$APP_BUNDLE"

echo "==> Creating DMG at $DMG_PATH..."
DMG_STAGE="$DIST_DIR/dmg-stage"
rm -rf "$DMG_STAGE"
mkdir -p "$DMG_STAGE"
cp -R "$APP_BUNDLE" "$DMG_STAGE/"
ln -s /Applications "$DMG_STAGE/Applications"
hdiutil create -volname "$APP_NAME" -srcfolder "$DMG_STAGE" -ov -format UDZO "$DMG_PATH"
rm -rf "$DMG_STAGE"

echo ""
echo "✅ Done!"
echo "   App: $APP_BUNDLE"
echo "   DMG: $DMG_PATH"
