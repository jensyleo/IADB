// Draws the original IADB icon into the asset catalog. Run from the repo root:
//   swift Scripts/make-appicon.swift
import AppKit

let folder = "App/Resources/Assets.xcassets/AppIcon.appiconset"

func render(_ px: Int) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let scale = CGFloat(px) / 1024
    NSGraphicsContext.current!.cgContext.scaleBy(x: scale, y: scale)

    let tile = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 185, yRadius: 185)
    NSGradient(starting: NSColor(srgbRed: 0.02, green: 0.06, blue: 0.11, alpha: 1),
               ending: NSColor(srgbRed: 0.09, green: 0.27, blue: 0.42, alpha: 1))!.draw(in: tile, angle: 70)

    let cyan = NSColor(srgbRed: 0.25, green: 0.82, blue: 1, alpha: 1)
    for (angle, dx, color) in [(14.0, -130.0, NSColor.systemPurple), (-14.0, 130.0, NSColor.systemOrange), (0.0, 0.0, cyan)] {
        let transform = NSAffineTransform()
        transform.translateX(by: 512 + dx, yBy: 500)
        transform.rotate(byDegrees: angle)
        let card = NSBezierPath(roundedRect: NSRect(x: -160, y: -230, width: 320, height: 460), xRadius: 34, yRadius: 34)
        card.transform(using: transform as AffineTransform)
        NSColor(srgbRed: 0.04, green: 0.11, blue: 0.19, alpha: 1).setFill()
        card.fill()
        color.setStroke()
        card.lineWidth = 20
        card.stroke()
    }
    let hex = NSBezierPath()
    for i in 0..<6 {
        let a = Double(i) * .pi / 3 + .pi / 6
        let point = NSPoint(x: 512 + 100 * cos(a), y: 500 + 100 * sin(a))
        if i == 0 { hex.move(to: point) } else { hex.line(to: point) }
    }
    hex.close()
    cyan.setFill()
    hex.fill()
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

var images: [String] = []
for size in [16, 32, 128, 256, 512] {
    for factor in [1, 2] {
        let name = "icon_\(size)@\(factor)x.png"
        try render(size * factor).write(to: URL(filePath: "\(folder)/\(name)"))
        images.append(#"{"idiom":"mac","size":"\#(size)x\#(size)","scale":"\#(factor)x","filename":"\#(name)"}"#)
    }
}
try #"{"images":[\#(images.joined(separator: ","))],"info":{"version":1,"author":"xcode"}}"#
    .write(toFile: "\(folder)/Contents.json", atomically: true, encoding: .utf8)
