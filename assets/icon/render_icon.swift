// Draws Kota's 1024-pixel app icon. Run script/compile_icon.sh to rebuild the PNG and ICNS.
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

let side = 1024
let output = CommandLine.arguments.dropFirst().first ?? "kota-1024.png"
let space = CGColorSpace(name: CGColorSpace.sRGB)!

// Use a pixel-sized bitmap so Retina scaling cannot change the output dimensions.
let context = CGContext(
    data: nil,
    width: side,
    height: side,
    bitsPerComponent: 8,
    bytesPerRow: 0,
    space: space,
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
)!
context.translateBy(x: 0, y: CGFloat(side))
context.scaleBy(x: 1, y: -1)

func color(_ rgb: UInt32, alpha: CGFloat = 1) -> CGColor {
    CGColor(
        red: CGFloat((rgb >> 16) & 0xff) / 255,
        green: CGFloat((rgb >> 8) & 0xff) / 255,
        blue: CGFloat(rgb & 0xff) / 255,
        alpha: alpha
    )
}

func linearGradient(_ colors: [CGColor], from start: CGPoint, to end: CGPoint) {
    let gradient = CGGradient(colorsSpace: space, colors: colors as CFArray, locations: nil)!
    context.drawLinearGradient(
        gradient,
        start: start,
        end: end,
        options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
    )
}

func radialGlow(_ tint: UInt32, alpha: CGFloat, center: CGPoint, radius: CGFloat) {
    let gradient = CGGradient(
        colorsSpace: space,
        colors: [color(tint, alpha: alpha), color(tint, alpha: 0)] as CFArray,
        locations: nil
    )!
    context.drawRadialGradient(
        gradient, startCenter: center, startRadius: 0, endCenter: center, endRadius: radius, options: []
    )
}

func fill(_ path: CGPath, with fillColor: CGColor) {
    context.addPath(path)
    context.setFillColor(fillColor)
    context.fillPath()
}

// Continuous-curvature corners on an 824×824 tile, within the macOS icon grid.
let tile = CGMutablePath()
tile.move(to: CGPoint(x: 342, y: 100))
tile.addLine(to: CGPoint(x: 682, y: 100))
tile.addCurve(
    to: CGPoint(x: 924, y: 342),
    control1: CGPoint(x: 866, y: 100),
    control2: CGPoint(x: 924, y: 158)
)
tile.addLine(to: CGPoint(x: 924, y: 682))
tile.addCurve(
    to: CGPoint(x: 682, y: 924),
    control1: CGPoint(x: 924, y: 866),
    control2: CGPoint(x: 866, y: 924)
)
tile.addLine(to: CGPoint(x: 342, y: 924))
tile.addCurve(
    to: CGPoint(x: 100, y: 682),
    control1: CGPoint(x: 158, y: 924),
    control2: CGPoint(x: 100, y: 866)
)
tile.addLine(to: CGPoint(x: 100, y: 342))
tile.addCurve(
    to: CGPoint(x: 342, y: 100),
    control1: CGPoint(x: 100, y: 158),
    control2: CGPoint(x: 158, y: 100)
)
tile.closeSubpath()

context.saveGState()
context.setShadow(offset: CGSize(width: 0, height: -16), blur: 24, color: color(0x071512, alpha: 0.31))
fill(tile, with: color(0x111b1a))
context.restoreGState()

context.saveGState()
context.addPath(tile)
context.clip()
linearGradient(
    [color(0x374844), color(0x1b2928), color(0x0e1619)],
    from: CGPoint(x: 220, y: 120),
    to: CGPoint(x: 770, y: 910)
)
radialGlow(0x68d9a6, alpha: 0.18, center: CGPoint(x: 426, y: 385), radius: 500)
radialGlow(0xafdacf, alpha: 0.14, center: CGPoint(x: 848, y: 878), radius: 235)

let rim = tile.copy(strokingWithWidth: 8, lineCap: .round, lineJoin: .round, miterLimit: 1)
context.addPath(rim)
context.clip()
linearGradient(
    [color(0xe4fff5, alpha: 0.54), color(0xc5f4e4, alpha: 0.04), color(0x9dd8c2, alpha: 0.26)],
    from: CGPoint(x: 200, y: 100),
    to: CGPoint(x: 790, y: 924)
)
context.restoreGState()

// Same 24-unit drawing as ProviderIcons/kota.svg. The bottom turn becomes the K's lower arm.
let mark = CGMutablePath()
mark.move(to: CGPoint(x: 16.25, y: 3.79))
mark.addCurve(
    to: CGPoint(x: 3.55, y: 12),
    control1: CGPoint(x: 10.15, y: 0.98),
    control2: CGPoint(x: 3.55, y: 5.48)
)
mark.addCurve(
    to: CGPoint(x: 12.55, y: 21),
    control1: CGPoint(x: 3.55, y: 16.97),
    control2: CGPoint(x: 7.58, y: 21)
)
mark.addCurve(
    to: CGPoint(x: 18.95, y: 18.35),
    control1: CGPoint(x: 15.05, y: 21),
    control2: CGPoint(x: 17.31, y: 19.98)
)
mark.addQuadCurve(to: CGPoint(x: 18.75, y: 17.25), control: CGPoint(x: 19.52, y: 17.78))
mark.addLine(to: CGPoint(x: 11.65, y: 12.2))
mark.addLine(to: CGPoint(x: 20.2, y: 5.85))
mark.move(to: CGPoint(x: 11.65, y: 6.9))
mark.addLine(to: CGPoint(x: 11.65, y: 17.1))

let markScale: CGFloat = 32
var placement = CGAffineTransform(a: markScale, b: 0, c: 0, d: markScale, tx: 128, ty: 128)
let face = mark.copy(strokingWithWidth: 3.1, lineCap: .round, lineJoin: .round, miterLimit: 1)
    .copy(using: &placement)!
    .normalized()
var depthOffset = CGAffineTransform(translationX: 0, y: 9)
let depth = face.copy(using: &depthOffset)!

context.saveGState()
context.setShadow(offset: CGSize(width: 0, height: -8), blur: 17, color: color(0x051411, alpha: 0.55))
fill(depth, with: color(0x176449))
context.restoreGState()

context.saveGState()
context.addPath(face)
context.clip()
linearGradient(
    [color(0xdbffe7), color(0x6deca2), color(0x38c77d)],
    from: CGPoint(x: 300, y: 210),
    to: CGPoint(x: 630, y: 820)
)
context.addPath(face)
context.setLineWidth(5)
context.setStrokeColor(color(0xe4fff0, alpha: 0.34))
context.strokePath()
context.restoreGState()

let destination = CGImageDestinationCreateWithURL(
    URL(fileURLWithPath: output) as CFURL, UTType.png.identifier as CFString, 1, nil
)!
CGImageDestinationAddImage(destination, context.makeImage()!, nil)
guard CGImageDestinationFinalize(destination) else {
    fatalError("Could not write \(output)")
}
