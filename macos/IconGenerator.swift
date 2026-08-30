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
    let image = NSImage(size: NSSize(width: size, height: size))
    image.lockFocus()
    drawIcon(size: size)
    image.unlockFocus()

    guard let tiff = image.tiffRepresentation,
          let bitmap = NSBitmapImageRep(data: tiff),
          let png = bitmap.representation(using: .png, properties: [:]) else {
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

    NSColor(red: 0.957, green: 0.973, blue: 0.953, alpha: 1).setFill()
    NSBezierPath(roundedRect: rect(0, 0, 1024, 1024), xRadius: 210 * scale, yRadius: 210 * scale).fill()

    NSColor(red: 0.953, green: 0.780, blue: 0.310, alpha: 1).setFill()
    NSBezierPath(ovalIn: rect(126, 126, 772, 772)).fill()

    NSColor(red: 0.095, green: 0.130, blue: 0.110, alpha: 1).setFill()
    NSBezierPath(ovalIn: rect(306, 360, 86, 96)).fill()
    NSBezierPath(ovalIn: rect(542, 360, 86, 96)).fill()

    let smile = NSBezierPath()
    smile.move(to: point(302, 596))
    smile.curve(to: point(650, 596), controlPoint1: point(390, 712), controlPoint2: point(562, 712))
    smile.lineWidth = max(10, 56 * scale)
    smile.lineCapStyle = .round
    NSColor(red: 0.095, green: 0.130, blue: 0.110, alpha: 1).setStroke()
    smile.stroke()

    NSColor(red: 0.043, green: 0.498, blue: 0.455, alpha: 1).setFill()
    let note = NSBezierPath()
    note.move(to: point(726, 236))
    note.curve(to: point(780, 207), controlPoint1: point(726, 210), controlPoint2: point(748, 198))
    note.line(to: point(890, 238))
    note.line(to: point(890, 346))
    note.line(to: point(780, 315))
    note.line(to: point(780, 615))
    note.curve(to: point(648, 742), controlPoint1: point(780, 690), controlPoint2: point(724, 742))
    note.curve(to: point(546, 674), controlPoint1: point(590, 742), controlPoint2: point(546, 714))
    note.curve(to: point(670, 576), controlPoint1: point(546, 616), controlPoint2: point(604, 576))
    note.curve(to: point(726, 586), controlPoint1: point(690, 576), controlPoint2: point(708, 579))
    note.close()
    note.fill()
}
