import Foundation

/// The permanent changes a card makes to a hero's speed, endurance and health.
///
/// Only a sentence that is nothing but the bonus counts, so "while defending, +1 speed" and every
/// other conditional power is left for the player to apply by hand.
public enum CardBonus {
    private static let amount = #"\+\s?(\d{1,2})\s+(?:de\s+)?(health|endurance|speed|salud|vida|aguante|velocidad)"#
    private static let sentence = "^(?:(?:apply|aplica)\\s+)?" + amount
        + "(?:\\s+(?:and|y)\\s+" + amount + ")*(?:\\s+(?:to your hero|a tu heroe))?$"

    public static func found(in text: String) -> Attributes {
        // A line that starts in lower case, or with "+", after one that stopped at "and" goes on with it.
        var lines: [String] = []
        for line in text.split(separator: "\n").map({ $0.trimmingCharacters(in: .whitespaces) }) {
            let carriesOn = line.first?.isLowercase == true || lines.last?.lowercased().hasSuffix(" and") == true
            if carriesOn, let last = lines.popLast() { lines.append(last + " " + line) } else { lines.append(line) }
        }
        var total = Attributes()
        let each = try! NSRegularExpression(pattern: amount)
        for line in lines {
            for part in line.components(separatedBy: ". ") {
                let folded = part.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en"))
                    .trimmingCharacters(in: CharacterSet(charactersIn: " .·•"))
                guard folded.range(of: sentence, options: .regularExpression) != nil else { continue }
                for match in each.matches(in: folded, range: NSRange(folded.startIndex..., in: folded)) {
                    guard let number = Range(match.range(at: 1), in: folded), let word = Range(match.range(at: 2), in: folded),
                          let value = Int(folded[number]) else { continue }
                    switch folded[word] {
                    case "health", "salud", "vida": total.health += value
                    case "endurance", "aguante": total.endurance += value
                    default: total.speed += value
                    }
                }
            }
        }
        return total
    }
}
