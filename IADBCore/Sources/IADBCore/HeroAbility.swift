import CoreGraphics
import Foundation

/// A special ability printed on a hero sheet, as text the player can correct.
public struct HeroAbility: Codable, Hashable, Sendable {
    public var title: String
    public var text: String
    /// Whether using it takes an action.
    public var action = false
    public var strain = 0
    /// Spanish wording typed by the player; empty while there is none.
    public var spanish = ""
    /// Spanish name; optional so abilities saved without one still load.
    public var spanishTitle: String?

    public init(title: String, text: String = "", action: Bool = false, strain: Int = 0) {
        self.title = title
        self.text = text
        self.action = action
        self.strain = strain
    }

    /// The box at the top right of a hero sheet, where the abilities are printed.
    public static func box(of sheet: CGImage) -> CGImage? {
        sheet.cropping(to: CGRect(x: CGFloat(sheet.width) * 0.66, y: CGFloat(sheet.height) * 0.05,
                                  width: CGFloat(sheet.width) * 0.32, height: CGFloat(sheet.height) * 0.62))
    }

    private static let minor: Set<String> = ["a", "an", "and", "at", "for", "in", "of", "on", "or", "the", "to", "with"]

    /// A name: a few words, each with a capital, and no punctuation that a sentence would carry.
    private static func isTitle(_ line: String) -> Bool {
        let words = line.split(separator: " ").map(String.init)
        guard (1...4).contains(words.count), line.count > 3,
              line.allSatisfy({ $0.isLetter || " '’-!".contains($0) }),
              words.first?.first?.isUppercase == true else { return false }
        return words.allSatisfy { $0.first?.isUppercase == true || minor.contains($0) }
    }

    /// Splits the lines read from the box into abilities.
    public static func parse(_ read: String) -> [HeroAbility] {
        var found: [(title: String, lines: [String])] = []
        for raw in read.split(separator: "\n") {
            let line = raw.trimmingCharacters(in: .whitespaces)
            // The publisher's mark at the foot.
            if line.contains("FFG") || line.contains("LFL") { continue }
            let previousEnded = found.last.map { $0.lines.isEmpty == false && ($0.lines.last?.hasSuffix(".") == true) } ?? true
            if previousEnded, isTitle(line) {
                found.append((line, []))
            } else if !found.isEmpty {
                found[found.count - 1].lines.append(line)
            }
        }
        return found.map { entry in
            var text = ""
            for line in entry.lines {
                if text.hasSuffix("-") { text.removeLast(); text += line } else { text += (text.isEmpty ? "" : " ") + line }
            }
            var ability = HeroAbility(title: entry.title)
            // The cost comes first: an arrow for an action, then the strain, whose symbol reads as a digit.
            if let colon = text.firstIndex(of: ":"), text.distance(from: text.startIndex, to: colon) <= 8 {
                let cost = text[..<colon]
                let digits = cost.split(separator: "→").last.map { $0.trimmingCharacters(in: .whitespaces) } ?? ""
                let strain = digits.first?.wholeNumberValue ?? 0
                // "14" or "2*": the number, then whatever the symbol was taken for.
                let priced = digits.count <= 3 && !digits.contains(where: \.isWhitespace) && (1...4).contains(strain)
                if cost.contains("→") || priced {
                    ability.action = cost.contains("→")
                    ability.strain = priced ? strain : 0
                    text = String(text[text.index(after: colon)...]).trimmingCharacters(in: .whitespaces)
                }
            }
            // An attack type icon reads as a lone "o".
            ability.text = text.replacingOccurrences(of: #"(?<= )[od](?= )"#, with: "◇", options: .regularExpression)
            return ability
        }
    }
}
