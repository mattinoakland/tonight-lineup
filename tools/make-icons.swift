// Generates roku/images/*.png. Run: swift tools/make-icons.swift roku/images
import AppKit

func hex(_ s: String) -> NSColor {
    var v: UInt64 = 0
    Scanner(string: String(s.dropFirst())).scanHexInt64(&v)
    return NSColor(srgbRed: CGFloat((v >> 16) & 0xff) / 255, green: CGFloat((v >> 8) & 0xff) / 255,
                   blue: CGFloat(v & 0xff) / 255, alpha: 1)
}

let strip = ["#e50914", "#1ce783", "#7b2cff", "#00a8e1", "#f5b700", "#1f6fff"].map(hex)

func render(_ w: Int, _ h: Int, to path: String) {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: h, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let W = CGFloat(w), H = CGFloat(h)
    hex("#121212").setFill()
    NSRect(x: 0, y: 0, width: W, height: H).fill()

    // Bottom strip of six colors (origin is bottom-left).
    let stripH = max(4, (H * 0.025).rounded())
    let seg = W / CGFloat(strip.count)
    for (i, c) in strip.enumerated() {
        c.setFill()
        NSRect(x: CGFloat(i) * seg, y: 0, width: seg + 1, height: stripH).fill()
    }

    // Two lines of bold white text, centered.
    let fontSize = min(H * 0.2, W * 0.13)
    let font = NSFont.systemFont(ofSize: fontSize, weight: .heavy)
    let para = NSMutableParagraphStyle(); para.alignment = .center
    let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: NSColor.white, .paragraphStyle: para]
    let lineH = fontSize * 1.12
    let blockH = lineH * 2
    let top = H / 2 + blockH / 2 - H * 0.02
    ("Tonight's" as NSString).draw(in: NSRect(x: 0, y: top - lineH, width: W, height: lineH), withAttributes: attrs)
    ("Lineup" as NSString).draw(in: NSRect(x: 0, y: top - 2 * lineH, width: W, height: lineH), withAttributes: attrs)

    // Small orange dot above the text.
    let d = fontSize * 0.32
    hex("#ff5a1f").setFill()
    NSBezierPath(ovalIn: NSRect(x: W / 2 - d / 2, y: top + fontSize * 0.12, width: d, height: d)).fill()

    NSGraphicsContext.restoreGraphicsState()
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
    print("wrote \(path) \(w)x\(h)")
}

let dir = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "."
render(290, 218, to: dir + "/icon_hd.png")
render(540, 405, to: dir + "/icon_fhd.png")
render(1920, 1080, to: dir + "/splash_fhd.png")
