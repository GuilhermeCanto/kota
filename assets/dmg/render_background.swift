// Draws the background of the DMG installer window, "the ring waits for the K": Kota's open ring,
// drawn large around the Applications folder with its gap facing the app. Dragging Kota in completes
// the mark. Run by script/compile_dmg_background.sh, which writes the 1x and 2x PNGs and merges them
// into one HiDPI TIFF for Finder.
//
// Finder draws the icons and their names on top. It picks the names' color itself, so each name sits
// on a mid-tone plate (relative luminance about 0.19) that keeps black and white text readable alike.
// Finder may also show a tab bar and a path bar that cover the top and bottom of the picture, so
// everything that matters stays between y = 30 and y = 312.
//
// Usage: swift render_background.swift <output.png> <scale>

import AppKit

// Window content size and icon centers, in points from the top-left. release.sh uses the same values.
// The outer margins match: Kota's squircle starts 72 pt from the left, the ring ends 72 pt from the right.
let width: CGFloat = 650
let height: CGFloat = 380
let appCenter = CGPoint(x: 124, y: 174)
let applicationsCenter = CGPoint(x: 442, y: 174)
// Finder's 13 pt name sits this far below a 128 pt icon's center.
let labelOffset: CGFloat = 84

let arguments = CommandLine.arguments
guard arguments.count == 3, let scale = Double(arguments[2]) else {
    FileHandle.standardError.write("usage: render_background.swift <output.png> <scale>\n".data(using: .utf8)!)
    exit(1)
}
let output = URL(fileURLWithPath: arguments[1])

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(
        srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
        green: CGFloat((hex >> 8) & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255,
        alpha: alpha
    )
}

let pixelsWide = Int(width * scale)
let pixelsHigh = Int(height * scale)
guard let bitmap = NSBitmapImageRep(
    bitmapDataPlanes: nil, pixelsWide: pixelsWide, pixelsHigh: pixelsHigh,
    bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
    colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
) else { exit(1) }
bitmap.size = NSSize(width: width, height: height)

NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
let context = NSGraphicsContext.current!.cgContext
// Work top-down, like Finder's icon coordinates.
context.translateBy(x: 0, y: height)
context.scaleBy(x: 1, y: -1)
let space = CGColorSpace(name: CGColorSpace.sRGB)!

func linearGradient(_ colors: [CGColor], from start: CGPoint, to end: CGPoint) {
    let gradient = CGGradient(colorsSpace: space, colors: colors as CFArray, locations: nil)!
    context.drawLinearGradient(gradient, start: start, end: end,
                               options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
}

// Background: the green graphite of the icon's squircle, lit a little from the upper left.
linearGradient([color(0x263935), color(0x1A2825)], from: CGPoint(x: 0, y: 0), to: CGPoint(x: width * 0.35, y: height))

// The ring. Angles grow clockwise on screen (y points down); 180° faces the app.
let ringCenter = applicationsCenter
let ringRadius: CGFloat = 126
let ringStroke: CGFloat = 19
let gap: CGFloat = 64 * .pi / 180

func arcPath(from startAngle: CGFloat, to endAngle: CGFloat) -> CGPath {
    let path = CGMutablePath()
    let steps = 240
    for step in 0...steps {
        let angle = startAngle + (endAngle - startAngle) * CGFloat(step) / CGFloat(steps)
        let point = CGPoint(x: ringCenter.x + cos(angle) * ringRadius, y: ringCenter.y + sin(angle) * ringRadius)
        if step == 0 { path.move(to: point) } else { path.addLine(to: point) }
    }
    return path
}

let fillStart = CGFloat.pi + gap / 2
let fillEnd = 3 * CGFloat.pi - gap / 2

// Track: the whole circle, faint, as on the dock's rings, so the gap reads as "not yet filled".
context.setLineCap(.round)
context.setLineWidth(ringStroke)
context.setStrokeColor(color(0xA8F5CF, 0.10))
context.addPath(arcPath(from: 0, to: 2 * .pi))
context.strokePath()

// Fill: the icon's mint, with the same darker lower edge that gives its strokes depth.
let fill = arcPath(from: fillStart, to: fillEnd)
context.setStrokeColor(color(0x1F8C5E))
context.saveGState()
context.translateBy(x: 0, y: 2.5)
context.addPath(fill)
context.strokePath()
context.restoreGState()

context.saveGState()
context.addPath(fill)
context.replacePathWithStrokedPath()
context.clip()
linearGradient([color(0xC8FBE0), color(0x8CEBBB), color(0x45CD8E)],
               from: CGPoint(x: ringCenter.x - 60, y: ringCenter.y - ringRadius - 10),
               to: CGPoint(x: ringCenter.x + 40, y: ringCenter.y + ringRadius + 10))
context.restoreGState()

// The trail: ticks from the app to the ring's gap, brightening as they near it, like a gauge's scale.
let trailStart = CGPoint(x: appCenter.x + 70, y: appCenter.y + 6)
let trailEnd = CGPoint(x: ringCenter.x - ringRadius - 22, y: ringCenter.y + 2)
let trailControl = CGPoint(x: (trailStart.x + trailEnd.x) / 2, y: appCenter.y - 18)
let tickCount = 9
context.setLineWidth(2)
for index in 0..<tickCount {
    let t = CGFloat(index) / CGFloat(tickCount - 1)
    let point = CGPoint(
        x: pow(1 - t, 2) * trailStart.x + 2 * (1 - t) * t * trailControl.x + t * t * trailEnd.x,
        y: pow(1 - t, 2) * trailStart.y + 2 * (1 - t) * t * trailControl.y + t * t * trailEnd.y
    )
    let tangent = CGPoint(
        x: 2 * (1 - t) * (trailControl.x - trailStart.x) + 2 * t * (trailEnd.x - trailControl.x),
        y: 2 * (1 - t) * (trailControl.y - trailStart.y) + 2 * t * (trailEnd.y - trailControl.y)
    )
    let length = hypot(tangent.x, tangent.y)
    let normal = CGPoint(x: -tangent.y / length, y: tangent.x / length)
    let half: CGFloat = 4
    context.setStrokeColor(color(0xA8F5CF, 0.22 + 0.6 * t))
    context.move(to: CGPoint(x: point.x - normal.x * half, y: point.y - normal.y * half))
    context.addLine(to: CGPoint(x: point.x + normal.x * half, y: point.y + normal.y * half))
    context.strokePath()
}

// Plates under the icon names, wide enough for each name at 13 pt.
func plate(center: CGPoint, width plateWidth: CGFloat) {
    let rect = CGRect(x: center.x - plateWidth / 2, y: center.y + labelOffset - 11, width: plateWidth, height: 22)
    context.addPath(CGPath(roundedRect: rect, cornerWidth: 11, cornerHeight: 11, transform: nil))
    context.setFillColor(color(0x5E7C71))
    context.fillPath()
}
plate(center: appCenter, width: 58)
plate(center: applicationsCenter, width: 104)

// Guidance, top left. Flip back so text draws upright.
func draw(_ text: String, font: NSFont, color textColor: NSColor, kern: CGFloat = 0, at origin: CGPoint) {
    let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: textColor, .kern: kern]
    NSGraphicsContext.saveGraphicsState()
    context.translateBy(x: 0, y: height)
    context.scaleBy(x: 1, y: -1)
    NSAttributedString(string: text, attributes: attributes)
        .draw(at: NSPoint(x: origin.x, y: height - origin.y - font.descender))
    NSGraphicsContext.restoreGraphicsState()
}

let rounded = NSFont.systemFont(ofSize: 16, weight: .semibold).fontDescriptor.withDesign(.rounded)
    .flatMap { NSFont(descriptor: $0, size: 16) } ?? .systemFont(ofSize: 16, weight: .semibold)
draw("Drag Kota into the ring", font: rounded,
     color: NSColor(srgbRed: 0.91, green: 1, blue: 0.953, alpha: 1), at: CGPoint(x: 72, y: 54))
// Since macOS 15, right-click > Open no longer lets an app without notarization through; the person
// opens it once, then allows it in System Settings.
let hint = NSFont.monospacedSystemFont(ofSize: 10, weight: .medium)
let hintColor = NSColor(srgbRed: 0.62, green: 0.75, blue: 0.69, alpha: 1)
draw("IF MACOS BLOCKS THE FIRST LAUNCH:", font: hint, color: hintColor, kern: 0.6, at: CGPoint(x: 72, y: 76))
draw("PRIVACY & SECURITY → OPEN ANYWAY", font: hint, color: hintColor, kern: 0.6, at: CGPoint(x: 72, y: 91))

NSGraphicsContext.restoreGraphicsState()

// A faint fixed grain, so the dark field reads as a surface rather than a flat fill.
if let data = bitmap.bitmapData {
    var seed: UInt32 = 0x9E3779B9
    let rowBytes = bitmap.bytesPerRow
    for y in 0..<pixelsHigh {
        for x in 0..<pixelsWide {
            seed ^= seed << 13; seed ^= seed >> 17; seed ^= seed << 5
            let noise = Int(seed % 7) - 3
            let offset = y * rowBytes + x * 4
            for channel in 0..<3 {
                data[offset + channel] = UInt8(clamping: Int(data[offset + channel]) + noise)
            }
        }
    }
}

guard let png = bitmap.representation(using: .png, properties: [:]) else { exit(1) }
try png.write(to: output)
