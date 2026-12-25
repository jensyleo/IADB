//
//  GameTable.swift
//  IADB — a digital game table for macOS
//
//  Copyright (C) 2026 Jensy Leonardo Martínez Cruz
//
//  This program is free software: you can redistribute it and/or modify
//  it under the terms of the GNU General Public License as published by
//  the Free Software Foundation, either version 3 of the License, or
//  (at your option) any later version.
//
//  This program is distributed in the hope that it will be useful,
//  but WITHOUT ANY WARRANTY; without even the implied warranty of
//  MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
//  GNU General Public License for more details.
//
//  You should have received a copy of the GNU General Public License

import Foundation

/// Everything a hero brings to the table, gathered from the imported cards.
public struct HeroKit: Identifiable, Hashable {
    public var name: String
    public var sheet: Card
    public var woundedSheet: Card?
    /// The starting weapon.
    public var starting: [Card]
    public var attributes: Attributes

    public var id: String { name }

    public func player() -> Player {
        var player = Player(name: name, cards: ([sheet] + starting).map { TableCard(cardID: $0.id) })
        player.hero = name
        player.attributes = attributes
        return player
    }

    /// Heroes of the official collection, in alphabetical order.
    public static func roster(cards: [Card], catalog: [CatalogEntry], index: CardIndex) -> [HeroKit] {
        let entries = Dictionary(catalog.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let owned = Dictionary(grouping: cards.filter { index.includes($0, selection: [:], extras: false) }) {
            index.facets[$0.id]?.names(.hero).first ?? ""
        }
        return owned.compactMap { name, cards -> HeroKit? in
            guard !name.isEmpty else { return nil }
            // The sheets are recognised by their file name: "… healthy" and "… wounded".
            func sheet(_ word: String) -> Card? {
                cards.first { ($0.sourceName as NSString).lastPathComponent.localizedCaseInsensitiveContains(word) }
            }
            guard let healthy = sheet("healthy") else { return nil }
            let starting = cards.filter {
                guard let entry = $0.catalogID.flatMap({ entries[$0] }) else { return false }
                return entry.category == .heroClass && (entry.experience ?? 0) == 0
            }
            var attributes = Attributes()
            if let entry = catalog.first(where: { $0.category == .hero && ImageMatcher.key($0.name) == ImageMatcher.key(name) }) {
                attributes.health = entry.health ?? 0
                attributes.endurance = entry.endurance ?? 0
                attributes.speed = entry.speed ?? 0
            }
            return HeroKit(name: name, sheet: healthy, woundedSheet: sheet("wounded"), starting: starting, attributes: attributes)
        }
        .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
}

/// Who may put a card in front of them.
public extension CardIndex {
    private func typeOrder(_ card: Card) -> Int? { facets[card.id]?.values[.type]?.first?.order }

    /// A hero takes their own cards plus what anyone can get: items, supplies, rebel rewards,
    /// companions and conditions.
    func isUsable(_ card: Card, byHero hero: String, entry: CatalogEntry?) -> Bool {
        if let owner = facets[card.id]?.names(.hero).first { return owner == hero }
        switch typeOrder(card) {
        case 5, 6, 10, 11: return true
        case 7: return entry?.group != "Imperial player" && facets[card.id]?.names(.faction) != [Self.imperialName]
        case 30: return [.item, .weapon, .equipment, .skill, .reward, .condition, .custom].contains(card.category)
        default: return false
        }
    }

    /// The Imperial player takes the chosen class deck, agenda cards, their rewards and conditions.
    func isUsableByImperial(_ card: Card, deck: String, entry: CatalogEntry?) -> Bool {
        switch typeOrder(card) {
        case 3: return deck.isEmpty || facets[card.id]?.names(.deck).contains(deck) == true
        case 4, 11: return true
        case 7: return entry?.group == "Imperial player"
        case 30: return [.agenda, .reward, .condition, .custom].contains(card.category)
        default: return false
        }
    }

    /// Imperial class decks present in the library.
    func imperialDecks() -> [String] {
        Set(facets.values.filter { $0.values[.type]?.first?.order == 3 && !$0.isCommunity }.flatMap { $0.names(.deck) })
            .sorted()
    }

    private static var imperialName: String { String(localized: "Imperial") }
}

/// How the table shares its room among the figures in play.
public struct SeatGrid: Equatable, Sendable {
    public static let spacing: CGFloat = 8
    /// Narrowest tile that still holds a hero.
    static let narrowest: CGFloat = 225
    /// Room a compact tile needs: the tokens across, and everything of a turn downwards.
    static let compactSize = CGSize(width: 168, height: 300)

    public let columns: Int
    public let tileWidth: CGFloat
    public let tileHeight: CGFloat
    /// Whether the tiles are the compact ones, so that everyone is on screen.
    public let compact: Bool

    /// Picks the columns that draw the cardboard largest. When not everyone fits that way the tiles
    /// become compact; only a table too small even for those scrolls.
    public init(count: Int, width: CGFloat, height: CGFloat) {
        let count = max(1, count)
        func size(_ columns: Int) -> CGSize {
            let rows = (count + columns - 1) / columns
            return CGSize(width: max(1, (width - CGFloat(columns + 1) * Self.spacing) / CGFloat(columns)),
                          height: (height - CGFloat(rows + 1) * Self.spacing) / CGFloat(rows))
        }
        func layout(_ columns: Int) -> HeroLayout {
            HeroLayout(width: size(columns).width, height: size(columns).height)
        }
        let widest = max(1, min(count, 4, Int(width / (Self.narrowest + Self.spacing))))
        // With equal pictures, the fewer columns the better.
        let columns = (1...widest).max { layout($0).fit < layout($1).fit } ?? 1
        compact = layout(columns).height > size(columns).height + 0.5
        guard compact else {
            self.columns = columns
            tileWidth = size(columns).width
            tileHeight = size(columns).height
            return
        }
        // The shape that leaves a compact tile the most room in its tightest direction.
        func ease(_ columns: Int) -> CGFloat {
            min(size(columns).width / Self.compactSize.width, size(columns).height / Self.compactSize.height)
        }
        let most = max(1, min(count, 4, Int(width / (Self.compactSize.width + Self.spacing))))
        let chosen = (1...most).max { ease($0) < ease($1) } ?? 1
        self.columns = chosen
        tileWidth = size(chosen).width
        tileHeight = max(size(chosen).height, Self.compactSize.height)
    }
}

/// Printed sizes of the components, in millimetres, so the table keeps their real proportions.
public enum ComponentSize {
    public static let heroSheet = CGSize(width: 127, height: 102)
    /// Class, item and reward cards.
    public static let heroCard = CGSize(width: 41, height: 63)
    public static let deploymentCard = CGSize(width: 57.5, height: 89)
}

/// How a hero tile draws the sheet and its cards at one common scale. The tile of a lone hero is
/// the model: a large sheet with the counters beside it. Smaller tiles put them underneath.
public struct HeroLayout: Equatable, Sendable {
    /// Points on screen for each millimetre of cardboard.
    public let unit: CGFloat
    /// Whether the counters sit beside the sheet rather than under it.
    public let beside: Bool
    /// Side of a condition or power token.
    public let tokenSize: CGFloat
    /// Scale that would fit the room exactly; below `unit` the tile has to grow.
    let fit: CGFloat
    /// Height the tile needs at this scale.
    let height: CGFloat

    /// The tile for a crowded table: pictures take whatever the turn's controls leave.
    public init(compactWidth width: CGFloat) {
        unit = 0.75
        beside = false
        tokenSize = min(36, ((width - 28) / 5).rounded(.down))
        fit = unit
        height = SeatGrid.compactSize.height
    }

    public var sheetWidth: CGFloat { (ComponentSize.heroSheet.width * unit).rounded() }
    public var cardWidth: CGFloat { (ComponentSize.heroCard.width * unit).rounded() }
    /// An ally has one card and no sheet, so the card is drawn taller than a hero sheet to be read.
    public var allyCardWidth: CGFloat {
        let card = ComponentSize.deploymentCard
        return min(sheetWidth, (ComponentSize.heroSheet.height * 1.4 * card.width / card.height * unit).rounded())
    }

    public init(width: CGFloat, height room: CGFloat) {
        let sheet = ComponentSize.heroSheet, card = ComponentSize.heroCard
        let across = width - 16
        // Under the sheet: two counters, two rows of tokens and the buttons.
        let narrow = width < 300
        let fixed: CGFloat = narrow ? 267 : 277
        let stacked = min((room - fixed) / (sheet.height + card.height), across / sheet.width)
        // Beside it: the column of counters needs its width, and may be taller than a small sheet.
        let column: CGFloat = 320, columnHeight: CGFloat = 270, rest: CGFloat = 30
        var side = (room - rest) / (sheet.height + card.height)
        if side * sheet.height < columnHeight { side = (room - rest - columnHeight) / card.height }
        side = min(side, (across - 8 - column) / sheet.width)
        // The sheet never gets so small that it cannot be read.
        let smallest = max(0, min(1.6, across / sheet.width))
        fit = min(4.5, max(side, stacked))
        beside = side > stacked && side >= smallest
        unit = max(smallest, fit)
        // Five tokens must fit across the narrowest tile.
        tokenSize = beside ? 60 : min(46, ((width - 28) / 5).rounded(.down))
        height = beside ? rest + max(sheet.height * unit, columnHeight) + card.height * unit
                        : fixed + (sheet.height + card.height) * unit
    }
}
