// Draws the Sumidemae app icon (a square 炉 seen from above: a wooden
// frame, a bed of ash, and three sticks of charcoal glowing red) and writes
// every size into the macOS AppIcon set.
//
//   swift scripts/make_icon.swift [output-dir]
//
// The artwork is defined on a 120×120 tile and scaled onto the standard
// macOS 1024 canvas (824 px body, 100 px margin), like Temae's and Chanoma's.
import AppKit
import CoreGraphics

let outDir = CommandLine.arguments.count > 1
    ? CommandLine.arguments[1]
    : "macos/Runner/Assets.xcassets/AppIcon.appiconset"

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(
        srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
        green: CGFloat((hex >> 8) & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255,
        alpha: alpha)
}

let paper = color(0xF3EEE4)
let paperEdge = color(0xD9CFBF)
let wood = color(0x8A6A48)
let woodDark = color(0x6E5236)
let ash = color(0xD8D1C4)
let ashLine = color(0xBDB3A2)
let charcoal = color(0x3A3632)
let charcoalDark = color(0x24211E)
let ember = color(0xC0583A)
let emberHot = color(0xE8893F)
let matcha = color(0x8FA37A)

func render(size: Int) -> Data {
    let ctx = CGContext(
        data: nil, width: size, height: size, bitsPerComponent: 8,
        bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    let s = CGFloat(size) / 1024
    ctx.translateBy(x: 0, y: CGFloat(size))
    ctx.scaleBy(x: 1, y: -1)
    ctx.translateBy(x: 100 * s, y: 100 * s)
    let k = 824 * s / 120
    ctx.scaleBy(x: k, y: k)

    let tile = CGPath(
        roundedRect: CGRect(x: 0, y: 0, width: 120, height: 120),
        cornerWidth: 28, cornerHeight: 28, transform: nil)
    ctx.addPath(tile)
    ctx.setFillColor(paper)
    ctx.fillPath()
    ctx.addPath(tile)
    ctx.setStrokeColor(paperEdge)
    ctx.setLineWidth(max(0.5, 1 / k))
    ctx.strokePath()

    // 炉縁: the wooden frame, with a mitred look from darker corners.
    let frame = CGRect(x: 20, y: 20, width: 80, height: 80)
    ctx.addPath(CGPath(roundedRect: frame, cornerWidth: 4, cornerHeight: 4, transform: nil))
    ctx.setFillColor(wood)
    ctx.fillPath()
    ctx.setStrokeColor(woodDark)
    ctx.setLineWidth(0.8)
    for (a, b) in [
        (CGPoint(x: 20.5, y: 20.5), CGPoint(x: 29, y: 29)),
        (CGPoint(x: 99.5, y: 20.5), CGPoint(x: 91, y: 29)),
        (CGPoint(x: 20.5, y: 99.5), CGPoint(x: 29, y: 91)),
        (CGPoint(x: 99.5, y: 99.5), CGPoint(x: 91, y: 91)),
    ] {
        ctx.move(to: a)
        ctx.addLine(to: b)
    }
    ctx.strokePath()

    // 灰: the ash bed, with raked rings (灰形).
    let bed = CGRect(x: 29, y: 29, width: 62, height: 62)
    ctx.setFillColor(ash)
    ctx.fill(bed)
    ctx.setStrokeColor(ashLine)
    ctx.setLineWidth(0.7)
    for inset in [6.0, 12.0] {
        let r = bed.insetBy(dx: inset, dy: inset)
        ctx.addPath(CGPath(
            roundedRect: r, cornerWidth: r.width / 2.6, cornerHeight: r.width / 2.6,
            transform: nil))
    }
    ctx.strokePath()

    // The warm glow on the ash under the charcoal.
    ctx.saveGState()
    ctx.clip(to: bed)
    let glow = CGGradient(
        colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
        colors: [color(0xE8893F, 0.55), color(0xE8893F, 0)] as CFArray,
        locations: [0, 1])!
    ctx.drawRadialGradient(
        glow, startCenter: CGPoint(x: 60, y: 61), startRadius: 0,
        endCenter: CGPoint(x: 60, y: 61), endRadius: 26, options: [])
    ctx.restoreGState()

    // Three sticks of charcoal, laid a little askew, each with its 菊炭 end.
    func stick(_ cx: CGFloat, _ cy: CGFloat, _ angle: CGFloat, _ heat: CGFloat) {
        ctx.saveGState()
        ctx.translateBy(x: cx, y: cy)
        ctx.rotate(by: angle)
        let body = CGRect(x: -17, y: -5, width: 34, height: 10)
        ctx.addPath(CGPath(roundedRect: body, cornerWidth: 5, cornerHeight: 5, transform: nil))
        ctx.setFillColor(charcoal)
        ctx.fillPath()
        // Embers showing along the stick.
        ctx.setStrokeColor(heat > 0.6 ? emberHot : ember)
        ctx.setLineWidth(1.4)
        ctx.setLineCap(.round)
        ctx.move(to: CGPoint(x: -6, y: -1.8))
        ctx.addLine(to: CGPoint(x: 13, y: -1.8))
        ctx.move(to: CGPoint(x: -3, y: 2.2))
        ctx.addLine(to: CGPoint(x: 9, y: 2.2))
        ctx.strokePath()
        // The cut end: a glowing disc with dark radial cracks.
        let end = CGPoint(x: -12, y: 0)
        ctx.setFillColor(heat > 0.6 ? emberHot : ember)
        ctx.fillEllipse(in: CGRect(x: end.x - 4.2, y: end.y - 4.2, width: 8.4, height: 8.4))
        ctx.setStrokeColor(charcoalDark)
        ctx.setLineWidth(0.7)
        for i in 0..<8 {
            let a = CGFloat(i) * .pi / 4
            ctx.move(to: CGPoint(x: end.x + cos(a) * 0.9, y: end.y + sin(a) * 0.9))
            ctx.addLine(to: CGPoint(x: end.x + cos(a) * 3.8, y: end.y + sin(a) * 3.8))
        }
        ctx.strokePath()
        ctx.restoreGState()
    }
    stick(61, 47, -0.06, 0.4)
    stick(57, 61, 0.05, 0.9)
    stick(63, 75, -0.03, 0.5)

    // A single matcha-green thread of smoke, to sit with Temae's steam.
    let smoke = CGMutablePath()
    smoke.move(to: CGPoint(x: 72, y: 40))
    smoke.addCurve(
        to: CGPoint(x: 78, y: 12),
        control1: CGPoint(x: 66, y: 30), control2: CGPoint(x: 84, y: 22))
    ctx.addPath(smoke)
    ctx.setStrokeColor(matcha)
    ctx.setLineWidth(2.2)
    ctx.setLineCap(.round)
    ctx.strokePath()

    let rep = NSBitmapImageRep(cgImage: ctx.makeImage()!)
    return rep.representation(using: .png, properties: [:])!
}

for size in [16, 32, 64, 128, 256, 512, 1024] {
    let url = URL(fileURLWithPath: outDir).appendingPathComponent("app_icon_\(size).png")
    try! render(size: size).write(to: url)
    print("wrote \(url.path)")
}
