import CoreGraphics
import Foundation

public enum DieColor: String, Codable, CaseIterable, Identifiable, Sendable {
    case blue, green, yellow, red

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .blue: String(localized: "Blue")
        case .green: String(localized: "Green")
        case .yellow: String(localized: "Yellow")
        case .red: String(localized: "Red")
        }
    }
}

public enum HeroTrial: String, CaseIterable, Codable, Identifiable, Sendable {
    case strength, insight, tech

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .strength: String(localized: "Strength")
        case .insight: String(localized: "Insight")
        case .tech: String(localized: "Tech")
        }
    }
}

/// The dice a hero rolls for each attribute test.
public struct HeroDice: Codable, Hashable, Sendable {
    public var strength: [DieColor] = []
    public var insight: [DieColor] = []
    public var tech: [DieColor] = []

    public static let limit = 5

    public init() {}

    public subscript(trial: HeroTrial) -> [DieColor] {
        get {
            switch trial {
            case .strength: strength
            case .insight: insight
            case .tech: tech
            }
        }
        set {
            switch trial {
            case .strength: strength = newValue
            case .insight: insight = newValue
            case .tech: tech = newValue
            }
        }
    }

    /// Reads the colored squares printed at the foot of a hero sheet: three boxes, for strength,
    /// insight and tech. Nil when the image shows none.
    public static func read(from sheet: CGImage) -> HeroDice? {
        // The strip that holds the squares, as fractions of the sheet, measured from its top left.
        let strip = CGRect(x: 0.45, y: 0.905, width: 0.52, height: 0.06)
        let width = 624, height = 58
        guard let cropped = sheet.cropping(to: CGRect(
                x: strip.minX * CGFloat(sheet.width), y: strip.minY * CGFloat(sheet.height),
                width: strip.width * CGFloat(sheet.width), height: strip.height * CGFloat(sheet.height))),
              let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                                      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return nil }
        context.draw(cropped, in: CGRect(x: 0, y: 0, width: width, height: height))
        guard let data = context.data else { return nil }
        let pixels = data.bindMemory(to: UInt8.self, capacity: width * height * 4)

        // A column belongs to a die when enough of its pixels share one strong color.
        let columns: [DieColor?] = (0..<width).map { x in
            var counts: [DieColor: Int] = [:]
            for y in 0..<height {
                let at = (y * width + x) * 4
                if let color = color(pixels[at], pixels[at + 1], pixels[at + 2]) { counts[color, default: 0] += 1 }
            }
            guard let best = counts.max(by: { $0.value < $1.value }), best.value >= 6 else { return nil }
            return best.key
        }
        var result = HeroDice()
        var start = 0
        for x in 1...width where x == width || columns[x] != columns[start] {
            if let color = columns[start], x - start >= 8 {
                // Where the middle of the square falls on the whole sheet tells which box it is in.
                let middle = strip.minX + strip.width * CGFloat(start + x) / 2 / CGFloat(width)
                let trial: HeroTrial = middle < 0.62 ? .strength : middle < 0.795 ? .insight : .tech
                result[trial].append(color)
            }
            start = x
        }
        return result == HeroDice() ? nil : result
    }

    private static func color(_ r: UInt8, _ g: UInt8, _ b: UInt8) -> DieColor? {
        let red = Double(r) / 255, green = Double(g) / 255, blue = Double(b) / 255
        let high = max(red, green, blue), low = min(red, green, blue)
        // The boxes and their icons are beige and white: weak colors.
        guard high > 0.35, (high - low) / high > 0.5 else { return nil }
        let span = high - low
        var hue = high == red ? (green - blue) / span : high == green ? 2 + (blue - red) / span : 4 + (red - green) / span
        hue = (hue * 60 + 360).truncatingRemainder(dividingBy: 360)
        switch hue {
        case ..<18, 340...: return .red
        case 42..<68: return .yellow
        case 68..<165: return .green
        case 180..<240: return .blue
        default: return nil
        }
    }
}
