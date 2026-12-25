import Foundation

/// A rules word a card can be filtered by, looked for in the text read from its image. Each is
/// matched in English and in Spanish, with the terms of the official reference guides.
public enum CardKeyword: CaseIterable, Sendable {
    case accuracy, pierce, blast, cleave, reach, reroll, recover, movement
    case focus, stun, bleed, weaken, hidden, mobile, massive, exhaust, push

    public var title: String {
        switch self {
        case .accuracy: String(localized: "Accuracy")
        case .pierce: String(localized: "Pierce")
        case .blast: String(localized: "Blast")
        case .cleave: String(localized: "Cleave")
        case .reach: String(localized: "Reach")
        case .reroll: String(localized: "Reroll")
        case .recover: String(localized: "Recover")
        case .movement: String(localized: "Movement points")
        case .focus: String(localized: "Focus")
        case .stun: String(localized: "Stun")
        case .bleed: String(localized: "Bleed")
        case .weaken: String(localized: "Weaken")
        case .hidden: String(localized: "Hidden")
        case .mobile: String(localized: "Mobile")
        case .massive: String(localized: "Massive")
        case .exhaust: String(localized: "Exhaust a card")
        case .push: String(localized: "Push")
        }
    }

    /// Written without accents, as the text is compared without them.
    private var pattern: String {
        switch self {
        case .accuracy: "accuracy|precision"
        case .pierce: #"\bpierce|perforan"#
        case .blast: #"\bblast\b|explosion"#
        case .cleave: #"\bcleave|\btajo\b"#
        case .reach: #"\breach\b|gran alcance"#
        case .reroll: "reroll|(volver|vuelve|vuelva)n? a tirar"
        case .recover: #"\brecover|\brecupera"#
        case .movement: #"movement points?|puntos? de movimiento"#
        case .focus: #"\bfocus|concentra(do|da|cion)"#
        case .stun: #"\bstun|aturdi"#
        case .bleed: #"\bbleed|hemorragia"#
        case .weaken: "weaken|debilit"
        case .hidden: #"\bhidden\b|\bocult(o|a)\b"#
        case .mobile: #"\bmobile\b|\bmovil\b"#
        case .massive: #"\bmassive\b|descomunal"#
        case .exhaust: #"\bexhaust|\bagota"#
        case .push: #"\bpush|\bempuja"#
        }
    }

    /// Compiled once: compiling them for every card froze the screens that sort the whole library.
    private static let finders: [(CardKeyword, NSRegularExpression)] = allCases.compactMap { keyword in
        (try? NSRegularExpression(pattern: keyword.pattern)).map { (keyword, $0) }
    }

    /// What each text holds, so it is only searched the first time. NSCache is safe from any thread.
    nonisolated(unsafe) private static let known = NSCache<NSString, Found>()

    private final class Found: Sendable {
        let keywords: [CardKeyword]
        init(_ keywords: [CardKeyword]) { self.keywords = keywords }
    }

    public static func found(in text: String) -> [CardKeyword] {
        guard !text.isEmpty else { return [] }
        if let found = known.object(forKey: text as NSString) { return found.keywords }
        // Words split at the end of a line are joined again, and line breaks become spaces.
        let plain = text.replacingOccurrences(of: "-\n", with: "")
            .replacingOccurrences(of: "\n", with: " ")
            .folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
        let range = NSRange(plain.startIndex..., in: plain)
        let keywords = finders.filter { $0.1.firstMatch(in: plain, range: range) != nil }.map(\.0)
        known.setObject(Found(keywords), forKey: text as NSString)
        return keywords
    }
}
