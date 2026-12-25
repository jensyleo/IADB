import Foundation

/// Quick search over the whole library while a game is on.
public struct CardSearch: Sendable {
    private struct Entry: Sendable {
        let id: UUID
        let name: String
        let everything: String
        let community: Bool
    }

    private let entries: [Entry]

    /// `translated` gives the name of a box, pack or trait in the language of the interface, so
    /// that both it and the English one are found.
    public init(cards: [Card], index: CardIndex, translated: (String) -> String = { $0 }) {
        entries = cards.compactMap { card in
            guard index.includes(card, selection: [:], extras: false, community: true) else { return nil }
            let facets = index.facets[card.id]
            let names = facets.map { value in CardFacet.allCases.flatMap { value.names($0) } } ?? []
            let tags = card.tags.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
            let words = [card.name, card.category.title, card.expansion, card.notes, card.text]
                + (names + tags).flatMap { [$0, translated($0)] }
            return Entry(id: card.id, name: Self.folded(card.name),
                         everything: Self.folded(words.joined(separator: "\n")),
                         community: facets?.isCommunity == true)
        }
    }

    private static func folded(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
    }

    /// Cards holding every word of the query. Those named after it come first, and the official
    /// gallery before community material. An empty query finds nothing.
    public func find(_ query: String) -> [UUID] {
        let words = Self.folded(query).split(whereSeparator: \.isWhitespace).map(String.init)
        guard !words.isEmpty else { return [] }
        var found: [(rank: Int, name: String, id: UUID)] = []
        for entry in entries where words.allSatisfy({ entry.everything.contains($0) }) {
            let named = words.allSatisfy { entry.name.contains($0) }
            let rank: Int = (named ? 0 : 2) + (entry.community ? 1 : 0)
            found.append((rank, entry.name, entry.id))
        }
        found.sort { ($0.rank, $0.name) < ($1.rank, $1.name) }
        return found.map(\.id)
    }
}
