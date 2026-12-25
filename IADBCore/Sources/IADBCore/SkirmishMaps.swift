import Foundation

/// The skirmish maps among the imported pictures. They are boards, not cards, so they have their own page.
public struct SkirmishMap: Identifiable, Sendable {
    public let id: UUID
    public let title: String
    public let isSpanish: Bool

    /// Told by the folder: the gallery's map folder, or one named as maps. Mission cards are cards.
    public static func holds(_ card: Card) -> Bool {
        let folders = card.sourceName.split(separator: "/").dropLast().map { ImageMatcher.key(String($0)) }
        return folders.last == "skirmishmaps" || folders.contains { $0.hasPrefix("mapas") }
    }

    /// One of each map and language: the finest scan, the newest version of it.
    public static func list(_ cards: [Card]) -> [SkirmishMap] {
        var best: [String: (rank: (Int, String), map: SkirmishMap)] = [:]
        for card in cards where holds(card) {
            let path = card.sourceName.lowercased()
            let spanish = path.contains("español") || path.contains("espanol")
            let file = ((card.sourceName as NSString).lastPathComponent as NSString).deletingPathExtension
            let version = file.range(of: #"v\d+"#, options: .regularExpression).map { String(file[$0]) } ?? ""
            // Scan sizes and version marks are about the file, not about the map.
            let title = file
                .replacingOccurrences(of: #"\s*\d{3,5}\s*x\s*\d{3,5}"#, with: "", options: .regularExpression)
                .replacingOccurrences(of: #"\s+v\d+\b"#, with: "", options: .regularExpression)
                .trimmingCharacters(in: .whitespaces)
            let name = title.prefix { $0 != "(" }
            let key = (spanish ? "es|" : "en|") + ImageMatcher.key(String(name))
            let rank = (path.contains("300p") ? 2 : path.contains("96p") ? 1 : 0, version)
            if let other = best[key], other.rank >= rank { continue }
            best[key] = (rank, SkirmishMap(id: card.id, title: title, isSpanish: spanish))
        }
        return best.values.map(\.map).sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
    }
}
