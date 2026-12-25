import Foundation

/// Identifies an image the user supplies by its file and folder names.
public struct ImageMatcher {
    private let entries: [String: [CatalogEntry]]

    public init(_ catalog: [CatalogEntry]) {
        var index: [String: [CatalogEntry]] = [:]
        for entry in catalog {
            if entry.elite {
                index[Self.key(entry.name + "elite"), default: []].append(entry)
                index[Self.key("elite" + entry.name), default: []].append(entry)
            } else {
                index[Self.key(entry.name), default: []].append(entry)
            }
        }
        // A unique figure exists only as elite, and its file is named without saying so.
        for entry in catalog where entry.elite && !catalog.contains(where: { !$0.elite && Self.key($0.name) == Self.key(entry.name) }) {
            index[Self.key(entry.name), default: []].append(entry)
        }
        // Some files spell out the title printed under the name, as in "Luke Skywalker Jedi Knight".
        for entry in catalog where entry.category == .deployment && entry.unique && !entry.type.isEmpty {
            index[Self.key(entry.name + entry.type), default: []].append(entry)
        }
        entries = index
    }

    /// Misspellings found in the file names of the gallery.
    private static var spellings: [String: String] { [
        "ewebenigneer": "ewebengineer", "forsee": "foresee", "strenghtofcommand": "strengthofcommand",
        "anchorheadaffair": "theanchorheadaffair", "piecebypeace": "piecebypiece",
        "tatooinehuntungrifle": "tatooinehuntingrifle", "adrenalinimplant": "adrenalimplant",
        "emergencymedpack": "emergencymedpac", "lmitlessarsenal": "limitlessarsenal",
    ] }

    /// Words some folders add after the name of the card.
    private static var suffixes: [String] { ["commandcard", "deploymentcard", "companion", "supply"] }

    public static func key(_ text: String) -> String {
        String(text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
            .filter { $0.isLetter || $0.isNumber })
    }

    /// Words looked for inside folder names. The first hit wins, so the specific ones go first.
    private static var folders: [(word: String, category: CardCategory)] { [
        ("mini", .miniature), ("mission", .mission), ("mision", .mission), ("scenario", .mission),
        ("escenario", .mission), ("map", .mission), ("deploy", .deployment), ("desplieg", .deployment),
        ("command", .command), ("mando", .command), ("class", .heroClass), ("clase", .heroClass),
        ("agenda", .agenda), ("reward", .reward), ("recompensa", .reward), ("upgrade", .item), ("item", .item),
        ("objeto", .item), ("weapondeck", .weapon), ("supply", .equipment), ("suminist", .equipment),
        ("condition", .condition), ("condicion", .condition), ("companion", .ally), ("aliados", .ally),
        ("villano", .villain), ("rebelheroes", .heroClass), ("heroes", .hero),
    ] }

    /// Category suggested by the folders above a file, the closest one first.
    static func category(folders path: [String]) -> CardCategory? {
        // Some decks carry words of other categories in their names, as "Lord Vader's Command".
        let joined = path.map(key)
        if joined.contains("agendadecks") || joined.contains("agendadeck") { return .agenda }
        if joined.contains("imperialclassdecks") { return .heroClass }
        for folder in path.reversed() {
            let name = key(folder)
            if let match = folders.first(where: { name.contains($0.word) }) { return match.category }
        }
        return nil
    }

    private static var variants: [String] { ["alternate art", "campaign", "skirmish", "regular"] }

    /// File name without extension, separators or markers that are not part of the card's name.
    private static func title(_ file: String) -> String {
        (file as NSString).deletingPathExtension
            .replacingOccurrences(of: "_errata", with: "")
            .replacingOccurrences(of: "_", with: " ")
            .replacingOccurrences(of: "-Hero-", with: " Hero ")
    }

    private func entry(named name: String, preferring hint: CardCategory?, folders: [String] = []) -> CatalogEntry? {
        var wanted = Self.key(name).replacingOccurrences(of: "wookiee", with: "wookie")
            .replacingOccurrences(of: "wookie", with: "wookiee")
        if let suffix = Self.suffixes.first(where: { wanted.hasSuffix($0) }), entries[wanted] == nil {
            wanted.removeLast(suffix.count)
        }
        wanted = Self.spellings[wanted] ?? wanted
        var found = entries[wanted]
        if found == nil, wanted.hasSuffix("s") {
            wanted.removeLast()
            found = entries[wanted]
        }
        let sameKind = found?.filter { $0.category == hint } ?? []
        // Two decks may hold cards with the same name; the folder tells them apart.
        let groups = Set(folders.map(Self.key))
        return sameKind.first { groups.contains(Self.key($0.group)) } ?? sameKind.first ?? found?.first
    }

    /// A card for the image at `path`, a path relative to the imported folder.
    public func card(path: String) -> Card {
        var parts = path.split(separator: "/").map(String.init)
        let file = parts.popLast() ?? path
        let title = Self.title(file)
        let folder = parts.last ?? ""
        let hint = Self.category(folders: parts)
        var card = Card(name: title, category: hint ?? .reference, sourceName: path)

        // Card backs and hero sheets are named the same in every folder.
        if Self.key(title).hasSuffix("back"), Self.key(title).count <= 15, Self.key(title) != "payback" {
            card.name = "\(title) · \(parts.suffix(2).joined(separator: " / "))"
            card.category = .reference
            return card
        }
        let key = Self.key(title)
        if key == "herohealthy" || key == "herowounded" || key.hasSuffix("herowounded") || key.hasSuffix("herohealthy") {
            card.category = .hero
            if let hero = entry(named: folder, preferring: .hero), key.hasSuffix("healthy") {
                card.apply(hero)
            } else {
                card.name = key.hasSuffix("wounded") ? "\(folder) (\(String(localized: "Wounded")))" : folder
            }
            return card
        }
        // A miniature or a map shares its name with a card but is not that card.
        if hint == .miniature || hint == .mission { return card }

        var plain = title.replacingOccurrences(of: "-Alternate-Art", with: " alternate art")
        var marks: [String] = []
        for variant in Self.variants {
            if let range = plain.range(of: variant, options: .caseInsensitive) {
                marks.append(plain[range].capitalized)
                plain.removeSubrange(range)
            }
        }
        if let found = entry(named: plain, preferring: hint, folders: parts) {
            card.apply(found)
            if !marks.isEmpty { card.name += " · " + marks.joined(separator: ", ") }
        }
        return card
    }

    /// The same picture of a gallery copy, wherever that copy was placed.
    public static func identity(path: String) -> String {
        let sections = ["Core-Box", "Expansion-Boxes", "Ally-and-Villain-Packs", "Skirmish-Maps"]
        let parts = path.split(separator: "/").map(String.init)
        guard let start = parts.firstIndex(where: sections.contains) else { return path }
        return parts[start...].joined(separator: "/")
    }

    /// Links gallery cards imported before their names were understood. Cards whose name
    /// was changed by hand are left alone. Returns how many changed.
    @discardableResult
    public func relink(_ cards: inout [Card], catalog: [CatalogEntry]) -> Int {
        let byID = Dictionary(catalog.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var changed = 0
        for index in cards.indices {
            let old = cards[index]
            let path = Self.identity(path: old.sourceName)
            guard path != old.sourceName || path.hasPrefix("Core-Box/"), old.sourcePage == 0 else { continue }
            let title = Self.title((old.sourceName as NSString).lastPathComponent)
            // "Payback" was once taken for the back of a card.
            let mistaken = old.category == .reference && old.name.hasPrefix("Payback · ")
            let automatic = if let entry = old.catalogID.flatMap({ byID[$0] }) {
                old.name.hasPrefix(entry.displayName)
            } else {
                old.name == title || mistaken
            }
            let new = card(path: path)
            guard automatic, let found = new.catalogID.flatMap({ byID[$0] }) else { continue }
            let current = old.catalogID.flatMap { byID[$0] }
            // Twin entries of one component are as good as each other.
            guard current?.category != found.category || current?.group != found.group
                    || current?.name != found.name || current?.elite != found.elite else { continue }
            cards[index].catalogID = new.catalogID
            cards[index].name = new.name
            cards[index].category = new.category
            cards[index].tags = new.tags
            changed += 1
        }
        return changed
    }

    /// Cards for a whole folder, with card backs and wounded heroes linked to their fronts.
    public func cards(paths: [String]) -> [Card] {
        var cards = paths.map(card(path:))
        func folder(_ path: String) -> String { (path as NSString).deletingLastPathComponent }
        var backs: [String: UUID] = [:]
        var wounded: [String: UUID] = [:]
        for card in cards {
            let name = Self.key(Self.title((card.sourceName as NSString).lastPathComponent))
            if name.hasSuffix("back"), name.count <= 15, name != "payback" { backs[folder(card.sourceName)] = card.id }
            if name.hasSuffix("herowounded") { wounded[folder(card.sourceName)] = card.id }
        }
        for index in cards.indices {
            let card = cards[index]
            let name = Self.key(Self.title((card.sourceName as NSString).lastPathComponent))
            if name.hasSuffix("herohealthy") {
                cards[index].backID = wounded[folder(card.sourceName)]
            } else if card.category != .reference, card.category != .hero {
                cards[index].backID = backs[folder(card.sourceName)]
            }
        }
        return cards
    }
}
