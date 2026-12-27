// Draws the app icon and logo files from the same proportions the app uses.
// Run from the project root: swift Scripts/render-brand.swift
import AppKit

let forest = NSColor(srgbRed: 0x19 / 255, green: 0x29 / 255, blue: 0x23 / 255, alpha: 1)
let sage = NSColor(srgbRed: 0xB6 / 255, green: 0xD7 / 255, blue: 0xBC / 255, alpha: 1)
let lime = NSColor(srgbRed: 0xDC / 255, green: 0xEB / 255, blue: 0xCE / 255, alpha: 1)

/// The icon keeps three of the five rings and makes them heavier, so it still reads at 20 points.
func icon(_ path: String, background: (NSColor, NSColor)?, ring: NSColor, point: NSColor) {
    let size = 1024
    let info = background == nil ? CGImageAlphaInfo.premultipliedLast : .noneSkipLast
    let context = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: info.rawValue)!
    if let background {
        let gradient = CGGradient(colorsSpace: nil, colors: [background.0.cgColor, background.1.cgColor] as CFArray, locations: [0, 1])!
        context.drawLinearGradient(gradient, start: CGPoint(x: 0, y: size), end: .zero, options: [])
    }
    let center = CGFloat(size) / 2
    for (radius, width, alpha) in [(176.0, 36.0, 1.0), (276.0, 32.0, 0.66), (374.0, 28.0, 0.36)] {
        context.setStrokeColor(ring.withAlphaComponent(alpha).cgColor)
        context.setLineWidth(width)
        context.strokeEllipse(in: CGRect(x: center - radius, y: center - radius, width: radius * 2, height: radius * 2))
    }
    context.setFillColor(point.cgColor)
    context.fillEllipse(in: CGRect(x: center - 78, y: center - 78, width: 156, height: 156))
    let png = NSBitmapImageRep(cgImage: context.makeImage()!).representation(using: .png, properties: [:])!
    try! png.write(to: URL(fileURLWithPath: path))
}

let folder = "App/Resources/Assets.xcassets/AppIcon.appiconset/"
let deep = NSColor(srgbRed: 0x12 / 255, green: 0x1E / 255, blue: 0x1A / 255, alpha: 1)
let lifted = NSColor(srgbRed: 0x25 / 255, green: 0x3B / 255, blue: 0x32 / 255, alpha: 1)
icon(folder + "icon-light.png", background: (lifted, forest), ring: sage, point: lime)
icon(folder + "icon-dark.png", background: nil, ring: sage, point: lime)
icon(folder + "icon-tinted.png", background: (NSColor(white: 0.12, alpha: 1), NSColor(white: 0.02, alpha: 1)), ring: .white, point: .white)

func mark(ring: String, point: String, rings: Int = 5, center: Double = 120, radius: Double = 116) -> String {
    let circles = (0..<rings).map { index -> String in
        let share = Double(index) / Double(max(1, rings - 1))
        return String(format: "  <circle cx=\"%.0f\" cy=\"%.0f\" r=\"%.2f\" stroke=\"%@\" stroke-opacity=\"%.2f\" stroke-width=\"2.6\"/>", center, center, (radius - 2.6) * (0.245 + 0.745 * share), ring, 0.95 - 0.62 * share)
    }
    return (circles + [String(format: "  <circle cx=\"%.0f\" cy=\"%.0f\" r=\"%.2f\" fill=\"%@\"/>", center, center, radius * 0.095, point)]).joined(separator: "\n")
}

func svg(_ name: String, width: Int, height: Int, background: String?, body: String) {
    let ground = background.map { "  <rect width=\"\(width)\" height=\"\(height)\" fill=\"\($0)\"/>\n" } ?? ""
    let text = "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 \(width) \(height)\" fill=\"none\" role=\"img\" aria-label=\"lento\">\n\(ground)\(body)\n</svg>\n"
    try! text.write(toFile: "Brand/\(name).svg", atomically: true, encoding: .utf8)
}

func word(x: Int, y: Int, size: Int, fill: String, anchor: String = "start") -> String {
    "  <text x=\"\(x)\" y=\"\(y)\" font-family=\"-apple-system, 'SF Pro Display', 'Helvetica Neue', sans-serif\" font-size=\"\(size)\" font-weight=\"500\" letter-spacing=\"\(-Double(size) * 0.022)\" fill=\"\(fill)\" text-anchor=\"\(anchor)\">lento.</text>"
}

svg("mark-on-dark", width: 240, height: 240, background: "#192923", body: mark(ring: "#B6D7BC", point: "#DCEBCE"))
svg("mark-on-light", width: 240, height: 240, background: "#F5F4EE", body: mark(ring: "#192923", point: "#192923"))
svg("mark-one-colour", width: 240, height: 240, background: nil, body: mark(ring: "#192923", point: "#192923").replacingOccurrences(of: #" stroke-opacity="[0-9.]+""#, with: "", options: .regularExpression))
svg("lockup-horizontal", width: 560, height: 240, background: "#192923", body: mark(ring: "#B6D7BC", point: "#DCEBCE") + "\n" + word(x: 272, y: 150, size: 92, fill: "#FAFAF7"))
svg("lockup-stacked", width: 400, height: 400, background: "#192923", body: "  <g transform=\"translate(80 30)\">\n" + mark(ring: "#B6D7BC", point: "#DCEBCE") + "\n  </g>\n" + word(x: 200, y: 352, size: 64, fill: "#FAFAF7", anchor: "middle"))
print("Rendered icon and logo files")
