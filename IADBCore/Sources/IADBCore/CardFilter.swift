import Foundation

/// One way of narrowing down the card list.
public enum CardFacet: String, CaseIterable, Identifiable, Sendable {
    case box, pack, type, faction, hero, deck, trait, rank, ability

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .box: String(localized: "Box")
        case .pack: String(localized: "Pack")
        case .type: String(localized: "Type")
        case .faction: String(localized: "Faction")
        case .hero: String(localized: "Hero")
        case .deck: String(localized: "Deck or Tier")
        case .trait: String(localized: "Trait")
        case .rank: String(localized: "Rank")
        case .ability: String(localized: "Ability")
        }
    }
}

public struct FacetValue: Hashable, Sendable {
    public let name: String
    /// Position in the list; equal positions are sorted by name.
    public let order: Int

    init(_ name: String, _ order: Int = 0) {
        self.name = name
        self.order = order
    }
}

/// What a card can be filtered by, worked out from where its image came from and its catalog entry.
public struct CardFacets: Sendable {
    public var values: [CardFacet: [FacetValue]] = [:]
    /// Card backs and box or pack covers, which are not cards to play with.
    public var isExtra = false
    /// Imported from a folder that is not part of the official collection layout.
    public var isCommunity = false
    /// A skirmish map, which is a board and is listed with the tiles.
    public var isMap = false
    /// Place inside a deck: a hero sheet comes before its class cards, which go by experience.
    var step = 0

    public func names(_ facet: CardFacet) -> [String] { values[facet, default: []].map(\.name) }
}

public struct CardIndex: Sendable {
    public private(set) var facets: [UUID: CardFacets] = [:]

    private static let boxes: [(folder: String, name: String)] = [
        ("Core-Box", "Core Box"), ("Twin-Shadows", "Twin Shadows"), ("Return-to-Hoth", "Return to Hoth"),
        ("The-Bespin-Gambit", "The Bespin Gambit"), ("Jabbas-Realm", "Jabba's Realm"),
        ("Heart-of-the-Empire", "Heart of the Empire"), ("Tyrants-of-Lothal", "Tyrants of Lothal"),
    ]

    private static let sections = ["Core-Box", "Expansion-Boxes", "Ally-and-Villain-Packs", "Skirmish-Maps"]

    /// Spelling mistakes in the folder names of the gallery.
    private static func corrected(_ name: String) -> String {
        name.replacingOccurrences(of: "Wookie ", with: "Wookiee ")
            .replacingOccurrences(of: "Opression", with: "Oppression")
    }

    private static func faction(_ name: String) -> FacetValue? {
        switch name {
        case "Rebel": FacetValue(String(localized: "Rebel"), 0)
        case "Imperial": FacetValue(String(localized: "Imperial"), 1)
        case "Mercenary": FacetValue(String(localized: "Mercenary"), 2)
        case "Neutral": FacetValue(String(localized: "Neutral"), 3)
        default: nil
        }
    }

    /// Card type from the folder name. The order is the one used to list a box.
    private static func type(folder: String) -> FacetValue? {
        let name = ImageMatcher.key(folder)
        let table: [(String, String, Int)] = [
            ("rebelheroes", String(localized: "Hero Sheets and Cards"), 0),
            ("depl", String(localized: "Deployment"), 1),
            ("imperialclass", String(localized: "Imperial Class"), 3),
            ("agenda", String(localized: "Agenda"), 4),
            ("command", String(localized: "Command"), 2),
            ("upgrade", String(localized: "Items"), 5),
            ("supply", String(localized: "Supply"), 6),
            ("reward", String(localized: "Reward"), 7),
            ("storymission", String(localized: "Story Missions"), 8),
            ("sidemission", String(localized: "Side Missions"), 9),
            ("companion", String(localized: "Companions"), 10),
            ("condition", String(localized: "Condition"), 11),
            ("skirmishmaps", String(localized: "Skirmish Maps"), 12),
        ]
        return table.first { name.contains($0.0) }.map { FacetValue($0.1, $0.2) }
    }

    public init(cards: [Card], catalog: [CatalogEntry]) {
        let entries = Dictionary(catalog.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        var packFactions: [String: Set<FacetValue>] = [:]

        for card in cards {
            var result = CardFacets()
            result.isMap = SkirmishMap.holds(card)
            let entry = card.catalogID.flatMap { entries[$0] }
            let parts = card.sourceName.split(separator: "/").map(String.init)
            var type: FacetValue?

            if card.sourcePage == 0, let start = parts.firstIndex(where: Self.sections.contains) {
                let folders = Array(parts[start..<parts.count - 1])
                let file = ImageMatcher.key((parts.last! as NSString).deletingPathExtension)
                type = folders.reversed().lazy.compactMap(Self.type(folder:)).first

                if folders[0] == "Ally-and-Villain-Packs" {
                    if folders.count > 1, let wave = Int(folders[1].filter(\.isNumber)) {
                        result.values[.box] = [FacetValue(String(localized: "Wave \(wave)"), 100 + wave)]
                    }
                    if folders.count > 2 { result.values[.pack] = [FacetValue(Self.corrected(folders[2]))] }
                } else if folders[0] == "Skirmish-Maps" {
                    result.values[.box] = [FacetValue(String(localized: "Skirmish Maps"), 200)]
                } else if let box = Self.boxes.enumerated().first(where: { folders.contains($0.element.folder) }) {
                    result.values[.box] = [FacetValue(box.element.name, box.offset)]
                }

                if let heroes = folders.firstIndex(of: "Rebel Heroes"), folders.count > heroes + 1 {
                    result.values[.hero] = [FacetValue(folders[heroes + 1])]
                }
                if let parent = folders.firstIndex(where: { ["Imperial Class Decks", "Agenda Decks", "Rebel Upgrades", "Side Missions", "Conditions", "Rewards"].contains($0) }),
                   folders.count > parent + 1 {
                    let name = Self.corrected(folders[parent + 1])
                    let order = folders[parent] == "Rebel Upgrades" ? (Int(name.filter(\.isNumber)) ?? 0) : 10
                    result.values[.deck] = [FacetValue(name, order)]
                }
                if let value = folders.last.flatMap(Self.faction) {
                    result.values[.faction] = [value]
                } else if folders.contains("Rebel Heroes") || folders.contains("Rebel Upgrades") || folders.contains("Supply Deck") {
                    result.values[.faction] = Self.faction("Rebel").map { [$0] }
                } else if folders.contains("Imperial Class Decks") || folders.contains(where: { $0.hasPrefix("Agenda") }) {
                    result.values[.faction] = Self.faction("Imperial").map { [$0] }
                }

                let isBack = file.hasSuffix("back") && file.count <= 20 && !file.hasPrefix("payback")
                // A picture lying directly in a box or pack folder is its cover.
                let isCover = type == nil
                result.isExtra = isBack || isCover
                if isBack { type = type ?? FacetValue(String(localized: "Card Backs"), 20) }
            } else {
                if !card.expansion.isEmpty {
                    result.values[.box] = [FacetValue(card.expansion, 300)]
                } else if card.sourcePage == 0, parts.count > 1 {
                    // The folder right under the one that was imported names the collection.
                    result.values[.box] = [FacetValue(parts[min(1, parts.count - 2)], 300)]
                    result.isCommunity = true
                    if parts.count > 3 { result.values[.pack] = [FacetValue(parts[2])] }
                }
                type = FacetValue(card.category.title, 30)
            }
            if let type { result.values[.type] = [type] }

            if let entry {
                if entry.category == .deployment {
                    if result.values[.faction] == nil { result.values[.faction] = Self.faction(entry.group).map { [$0] } }
                    var ranks = [entry.elite ? FacetValue(String(localized: "Elite"), 1) : FacetValue(String(localized: "Regular"), 0)]
                    if entry.unique { ranks = [FacetValue(String(localized: "Unique"), 2)] }
                    result.values[.rank] = ranks
                    if let pack = result.values[.pack]?.first, let faction = result.values[.faction]?.first {
                        packFactions[pack.name, default: []].insert(faction)
                    }
                }
                if !entry.traits.isEmpty { result.values[.trait] = entry.traits.map { FacetValue($0) } }
            }
            if card.category == .hero { result.step = -1 } else { result.step = entry?.experience ?? 0 }
            result.values[.ability] = CardKeyword.found(in: card.text).map { FacetValue($0.title) }
            facets[card.id] = result
        }

        // With no official collection loaded, the user's own folders are the collection.
        if facets.values.allSatisfy({ $0.isCommunity || $0.values[.box]?.first?.order == 300 }) {
            for id in facets.keys { facets[id]?.isCommunity = false }
        }

        // Command cards, rewards and the like belong to the faction of the figure in their pack.
        for (id, value) in facets where value.values[.faction] == nil {
            if let pack = value.values[.pack]?.first, let factions = packFactions[pack.name] {
                facets[id]?.values[.faction] = factions.sorted { $0.order < $1.order }
            }
        }
    }

    /// Whether a card passes every selected filter, optionally ignoring one of them.
    public func includes(_ card: Card, selection: [CardFacet: String], extras: Bool, community: Bool = false, ignoring: CardFacet? = nil) -> Bool {
        guard let value = facets[card.id] else { return selection.isEmpty }
        if value.isMap { return false }
        if value.isExtra && !extras { return false }
        if value.isCommunity && !community { return false }
        return selection.allSatisfy { facet, name in facet == ignoring || value.names(facet).contains(name) }
    }

    /// Values of a filter that still give results with the others applied, with how many cards each has.
    public func options(_ facet: CardFacet, cards: [Card], selection: [CardFacet: String], extras: Bool,
                        community: Bool = false) -> [(name: String, count: Int)] {
        var counts: [FacetValue: Int] = [:]
        for card in cards where includes(card, selection: selection, extras: extras, community: community, ignoring: facet) {
            for value in facets[card.id]?.values[facet] ?? [] { counts[value, default: 0] += 1 }
        }
        return counts
            .sorted {
                $0.key.order != $1.key.order ? $0.key.order < $1.key.order
                    : $0.key.name.localizedStandardCompare($1.key.name) == .orderedAscending
            }
            .map { ($0.key.name, $0.value) }
    }

    /// Box by box, then by type, deck or hero, and name, like a sorted collection.
    public func collectionOrder(_ a: Card, _ b: Card) -> Bool {
        for facet in [CardFacet.box, .pack, .type, .hero, .deck] {
            let x = facets[a.id]?.values[facet]?.first, y = facets[b.id]?.values[facet]?.first
            if x == y { continue }
            guard let x else { return true }
            guard let y else { return false }
            if x.order != y.order { return x.order < y.order }
            return x.name.localizedStandardCompare(y.name) == .orderedAscending
        }
        let x = facets[a.id]?.step ?? 0, y = facets[b.id]?.step ?? 0
        if x != y { return x < y }
        return a.name.localizedStandardCompare(b.name) == .orderedAscending
    }
}
