import AppKit

let outputPath = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "XiaoXiaoMusic.iconset"
let outputURL = URL(fileURLWithPath: outputPath)
try FileManager.default.createDirectory(at: outputURL, withIntermediateDirectories: true)

let variants: [(String, CGFloat)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024)
]

for (name, size) in variants {
    let pixels = Int(size)
    guard let bitmap = NSBitmapImageRep(
        bitmapDataPlanes: nil,
        pixelsWide: pixels,
        pixelsHigh: pixels,
        bitsPerSample: 8,
        samplesPerPixel: 3,
        hasAlpha: false,
        isPlanar: false,
        colorSpaceName: .deviceRGB,
        bytesPerRow: 0,
        bitsPerPixel: 0
    ) else {
        throw NSError(domain: "IconGenerator", code: 1)
    }
    bitmap.size = NSSize(width: size, height: size)

    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    drawIcon(size: size)
    NSGraphicsContext.restoreGraphicsState()

    guard let png = bitmap.representation(using: .png, properties: [:]) else {
        throw NSError(domain: "IconGenerator", code: 1)
    }
    try png.write(to: outputURL.appendingPathComponent(name))
}

func drawIcon(size: CGFloat) {
    let scale = size / 1024.0
    func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> NSRect {
        NSRect(x: x * scale, y: y * scale, width: w * scale, height: h * scale)
    }
    func point(_ x: CGFloat, _ y: CGFloat) -> NSPoint {
        NSPoint(x: x * scale, y: y * scale)
    }

    let flip = NSAffineTransform()
    flip.translateX(by: 0, yBy: size)
    flip.scaleX(by: 1, yBy: -1)
    flip.concat()

    let background = NSBezierPath(roundedRect: rect(0, 0, 1024, 1024), xRadius: 220 * scale, yRadius: 220 * scale)
    background.addClip()
    NSGradient(colors: [
        NSColor(red: 0.882, green: 0.980, blue: 0.945, alpha: 1),
        NSColor(red: 0.725, green: 0.920, blue: 0.855, alpha: 1)
    ])?.draw(in: rect(0, 0, 1024, 1024), angle: -35)

    drawTexture(scale: scale, rect: rect)

    let face = NSBezierPath(ovalIn: rect(128, 136, 768, 768))
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = NSColor(red: 0.016, green: 0.286, blue: 0.235, alpha: 0.26)
    shadow.shadowBlurRadius = 40 * scale
    shadow.shadowOffset = NSSize(width: 0, height: 18 * scale)
    shadow.set()
    NSColor(red: 0.062, green: 0.662, blue: 0.523, alpha: 1).setFill()
    face.fill()
    NSGraphicsContext.restoreGraphicsState()

    NSGraphicsContext.saveGraphicsState()
    face.addClip()
    NSGradient(colors: [
        NSColor(red: 0.226, green: 0.850, blue: 0.674, alpha: 1),
        NSColor(red: 0.030, green: 0.514, blue: 0.451, alpha: 1)
    ])?.draw(in: rect(128, 136, 768, 768), angle: -82)

    NSColor(red: 1, green: 1, blue: 1, alpha: 0.20).setStroke()
    let highlight = NSBezierPath()
    highlight.move(to: point(240, 294))
    highlight.curve(to: point(640, 238), controlPoint1: point(348, 200), controlPoint2: point(520, 196))
    highlight.lineWidth = max(3, 24 * scale)
    highlight.lineCapStyle = .round
    highlight.stroke()
    NSGraphicsContext.restoreGraphicsState()

    let ink = NSColor(red: 0.022, green: 0.216, blue: 0.188, alpha: 1)
    ink.setStroke()
    ink.setFill()

    let leftEye = NSBezierPath()
    leftEye.move(to: point(296, 430))
    leftEye.curve(to: point(430, 430), controlPoint1: point(332, 382), controlPoint2: point(394, 382))
    leftEye.lineWidth = max(5, 44 * scale)
    leftEye.lineCapStyle = .round
    leftEye.stroke()

    let noteHead = NSBezierPath(ovalIn: rect(568, 384, 126, 92))
    noteHead.lineWidth = max(5, 38 * scale)
    noteHead.stroke()

    let noteStem = NSBezierPath()
    noteStem.move(to: point(692, 430))
    noteStem.line(to: point(692, 240))
    noteStem.curve(to: point(820, 292), controlPoint1: point(742, 264), controlPoint2: point(782, 282))
    noteStem.move(to: point(692, 306))
    noteStem.curve(to: point(820, 344), controlPoint1: point(740, 324), controlPoint2: point(782, 338))
    noteStem.lineWidth = max(5, 38 * scale)
    noteStem.lineCapStyle = .round
    noteStem.lineJoinStyle = .round
    noteStem.stroke()

    let smile = NSBezierPath()
    smile.move(to: point(286, 608))
    smile.curve(to: point(710, 608), controlPoint1: point(380, 742), controlPoint2: point(610, 742))
    smile.lineWidth = max(6, 56 * scale)
    smile.lineCapStyle = .round
    smile.stroke()

    NSColor(red: 1, green: 1, blue: 1, alpha: 0.24).setFill()
    NSBezierPath(ovalIn: rect(270, 188, 92, 28)).fill()
}

func drawTexture(scale: CGFloat, rect: (CGFloat, CGFloat, CGFloat, CGFloat) -> NSRect) {
    for i in 0..<46 {
        let x = CGFloat((i * 149) % 880 + 72)
        let y = CGFloat((i * 211) % 860 + 82)
        let size = CGFloat((i % 4) + 3)
        let alpha = CGFloat((i % 3) + 1) * 0.045
        NSColor(red: 1, green: 1, blue: 1, alpha: alpha).setFill()
        NSBezierPath(ovalIn: rect(x, y, size * 5, size * 5)).fill()
    }

    NSColor(red: 0.024, green: 0.510, blue: 0.424, alpha: 0.10).setStroke()
    for i in 0..<9 {
        let line = NSBezierPath()
        let y = CGFloat(132 + i * 92)
        line.move(to: NSPoint(x: 72 * scale, y: y * scale))
        line.curve(
            to: NSPoint(x: 952 * scale, y: (y + 34) * scale),
            controlPoint1: NSPoint(x: 330 * scale, y: (y - 34) * scale),
            controlPoint2: NSPoint(x: 690 * scale, y: (y + 72) * scale)
        )
        line.lineWidth = max(1, 6 * scale)
        line.stroke()
    }
}
