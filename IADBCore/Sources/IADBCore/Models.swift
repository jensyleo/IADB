//
//  Models.swift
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
//  along with this program.  If not, see <https://www.gnu.org/licenses/>.
//

import Foundation

public enum CardCategory: String, Codable, CaseIterable, Identifiable {
    case hero
    case character
    case deployment
    case command
    case heroClass
    case item
    case weapon
    case equipment
    case skill
    case reward
    case mission
    case miniature
    case agenda
    case condition
    case ally
    case villain
    case enemy
    case reference
    case custom

    public var id: String { rawValue }

    /// Localized display name. The raw value is what gets stored.
    public var title: String {
        switch self {
        case .hero: String(localized: "Hero")
        case .character: String(localized: "Character")
        case .deployment: String(localized: "Deployment")
        case .command: String(localized: "Command")
        case .heroClass: String(localized: "Class")
        case .item: String(localized: "Item")
        case .weapon: String(localized: "Weapon")
        case .equipment: String(localized: "Equipment")
        case .skill: String(localized: "Skill")
        case .reward: String(localized: "Reward")
        case .mission: String(localized: "Mission")
        case .miniature: String(localized: "Miniature")
        case .agenda: String(localized: "Agenda")
        case .condition: String(localized: "Condition")
        case .ally: String(localized: "Ally")
        case .villain: String(localized: "Villain")
        case .enemy: String(localized: "Enemy")
        case .reference: String(localized: "Reference")
        case .custom: String(localized: "Custom")
        }
    }
}

public enum CardState: String, Codable, CaseIterable {
    case ready
    case used
    case exhausted
    case discarded

    /// Localized display name. The raw value is what gets stored.
    public var title: String {
        switch self {
        case .ready: String(localized: "Ready")
        case .used: String(localized: "Used")
        case .exhausted: String(localized: "Exhausted")
        case .discarded: String(localized: "Discarded")
        }
    }
}

public struct PDFRecord: Codable, Identifiable, Hashable {
    public var id = UUID()
    public var name: String
    public var expansion = ""
    public var pageCount: Int
    public var byteSize: Int
    /// Folder it was imported from. Optional so older libraries still load.
    public var folder: String?
    /// Properties set by hand; nil while the guessed ones are good.
    public var edited: DocumentProperties?

    public init(id: UUID = UUID(), name: String, expansion: String = "", pageCount: Int, byteSize: Int) {
        self.id = id
        self.name = name
        self.expansion = expansion
        self.pageCount = pageCount
        self.byteSize = byteSize
    }
}

public struct Card: Codable, Identifiable, Hashable {
    public var id = UUID()
    public var name: String
    public var category: CardCategory
    public var expansion = ""
    public var tags = ""
    public var notes = ""
    public var text = ""
    public var backID: UUID?
    public var sourceName = ""
    public var sourcePage = 0
    /// Catalog entry this card was identified as. Optional so older libraries still load.
    public var catalogID: String?
    /// Whether its text was already read from the image, even if none was found.
    public var textRead: Bool?
    /// Abilities of a hero sheet; nil until they are read from its image or written by hand.
    public var abilities: [HeroAbility]?

    /// Text has neither been read from its image nor written by hand.
    public var needsReading: Bool { textRead != true && text.isEmpty && category != .miniature }

    /// Copies name, category and tags from a catalog entry.
    public mutating func apply(_ entry: CatalogEntry) {
        catalogID = entry.id
        name = entry.displayName
        category = entry.category
        tags = entry.tagLine
    }

    public func matches(_ query: String) -> Bool {
        let q = query.trimmingCharacters(in: .whitespaces)
        if q.isEmpty { return true }
        return [name, category.title, expansion, tags, notes, text]
            .contains { $0.localizedStandardContains(q) }
    }

    public init(id: UUID = UUID(), name: String, category: CardCategory, expansion: String = "", tags: String = "", notes: String = "", text: String = "", backID: UUID? = nil, sourceName: String = "", sourcePage: Int = 0) {
        self.id = id
        self.name = name
        self.category = category
        self.expansion = expansion
        self.tags = tags
        self.notes = notes
        self.text = text
        self.backID = backID
        self.sourceName = sourceName
        self.sourcePage = sourcePage
    }
}

public struct HistoryEntry: Codable, Hashable {
    public var round: Int
    public var state: CardState

    public init(round: Int, state: CardState) {
        self.round = round
        self.state = state
    }
}

public struct TableCard: Codable, Identifiable, Hashable {
    public var id = UUID()
    public var cardID: UUID
    public var state = CardState.ready
    public var history: [HistoryEntry] = []

    public init(id: UUID = UUID(), cardID: UUID, state: CardState = .ready, history: [HistoryEntry] = []) {
        self.id = id
        self.cardID = cardID
        self.state = state
        self.history = history
    }

    /// Changes the state and keeps when it happened.
    public mutating func turn(_ state: CardState, round: Int) {
        self.state = state
        history.append(HistoryEntry(round: round, state: state))
    }
}

public enum PlayerCondition: String, Codable, CaseIterable, Identifiable {
    case focused, stunned, bleeding, hidden, weakened

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .focused: String(localized: "Focused")
        case .stunned: String(localized: "Stunned")
        case .bleeding: String(localized: "Bleeding")
        case .hidden: String(localized: "Hidden")
        case .weakened: String(localized: "Weakened")
        }
    }
}

/// Power tokens a figure can hold, to be spent in one of its attacks or defenses.
public enum PowerToken: String, Codable, CaseIterable, Identifiable {
    case damage, surge, block, evade

    /// A figure cannot keep more than these.
    public static let limit = 2
    /// The setting with which a table plays without the limits on Power tokens.
    public static let houseRulesKey = "houseRules"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .damage: String(localized: "Damage token")
        case .surge: String(localized: "Surge token")
        case .block: String(localized: "Block token")
        case .evade: String(localized: "Evade token")
        }
    }
}

/// What heroes and other figures have in common: conditions and tokens.
public protocol TokenHolder {
    var conditions: [PlayerCondition] { get set }
    var tokens: [PowerToken] { get set }
}

extension TokenHolder {
    public mutating func toggle(_ condition: PlayerCondition) {
        if conditions.contains(condition) {
            conditions.removeAll { $0 == condition }
        } else {
            conditions.append(condition)
        }
    }

    /// Gives one more token of this kind; with no room left, takes this kind away.
    public mutating func cycle(_ token: PowerToken, unlimited: Bool = false) {
        if unlimited || tokens.count < PowerToken.limit {
            tokens.append(token)
        } else {
            tokens.removeAll { $0 == token }
        }
    }

    /// Takes one token of this kind back.
    public mutating func remove(_ token: PowerToken) {
        if let index = tokens.firstIndex(of: token) { tokens.remove(at: index) }
    }
}

public struct Attributes: Codable, Hashable {
    public var speed = 0
    public var endurance = 0
    public var health = 0

    public init() {}

    public static func + (a: Attributes, b: Attributes) -> Attributes {
        var sum = a
        sum.speed += b.speed
        sum.endurance += b.endurance
        sum.health += b.health
        return sum
    }

    /// The same values on the wounded side of the sheet: one less speed and endurance.
    public var whenWounded: Attributes {
        var copy = self
        copy.speed = max(0, speed - 1)
        copy.endurance = max(0, endurance - 1)
        return copy
    }
}

/// Tokens that only one hero brings to a mission. The raw value names its picture.
public enum HeroToken: String, CaseIterable, Sendable {
    case rubble
    case energyShield = "energy-shield"

    /// As many as come in the box.
    public var limit: Int { self == .rubble ? 22 : 12 }

    public static func of(hero: String?) -> HeroToken? {
        switch hero {
        case "Drokkatta": .rubble
        case "Saska Teft": .energyShield
        default: nil
        }
    }
}

public struct Player: Codable, Identifiable, Hashable, TokenHolder {
    public var id = UUID()
    public var name: String
    public var cards: [TableCard] = []
    public var wounds = 0
    public var strain = 0
    public var experience = 0
    public var credits = 0
    private var storedAttributes: Attributes?
    private var storedConditions: [PlayerCondition]?
    private var storedHero: String?
    private var storedWounded: Bool?
    private var storedActivated: Bool?
    private var storedTokens: [PowerToken]?
    private var storedBonus: Attributes?
    private var storedDice: HeroDice?
    private var storedUsed: [String]?
    private var storedSpecial: Int?

    /// Tokens of the hero's own kind in play; see `HeroToken`.
    public var special: Int {
        get { storedSpecial ?? 0 }
        set { storedSpecial = min(max(0, newValue), heroToken?.limit ?? 0) }
    }

    public var heroToken: HeroToken? { HeroToken.of(hero: hero) }

    /// Titles of the abilities marked as used in this round.
    public var usedAbilities: [String] {
        get { storedUsed ?? [] }
        set { storedUsed = newValue }
    }

    public var tokens: [PowerToken] {
        get { storedTokens ?? [] }
        set { storedTokens = newValue }
    }

    /// Dice for attribute tests as changed by hand; nil while those of the sheet are good.
    public var dice: HeroDice? {
        get { storedDice }
        set { storedDice = newValue }
    }

    /// What the hero's cards add to the sheet.
    public var bonus: Attributes { storedBonus ?? Attributes() }

    /// What the hero can actually take and do: the sheet plus the cards.
    public var limits: Attributes { attributes + bonus }

    public mutating func setBonus(_ bonus: Attributes) {
        guard bonus != self.bonus else { return }
        storedBonus = bonus
        clamp()
    }

    /// Damage and strain never stay above their limits.
    private mutating func clamp() {
        if limits.health > 0 { wounds = min(wounds, limits.health) }
        if limits.endurance > 0 { strain = min(strain, limits.endurance) }
    }

    /// At zero health the hero is wounded, and a wounded hero leaves the mission.
    public var isDefeated: Bool { limits.health > 0 && wounds >= limits.health }

    /// Whether the hero has already had their turn this round.
    public var activated: Bool {
        get { storedActivated ?? false }
        set { storedActivated = newValue }
    }

    /// Hero sheet the player uses; empty for a player added by hand.
    public var hero: String {
        get { storedHero ?? "" }
        set { storedHero = newValue }
    }

    public var isWounded: Bool { storedWounded ?? false }

    /// The same hero as at the start of a mission: no damage, strain, tokens or used cards.
    public func rested() -> Player {
        var player = self
        player.wounds = 0
        player.strain = 0
        player.storedWounded = nil
        player.storedActivated = nil
        player.storedConditions = nil
        player.storedTokens = nil
        player.storedUsed = nil
        player.storedSpecial = nil
        player.cards = cards.map { TableCard(id: $0.id, cardID: $0.cardID) }
        return player
    }

    /// Turns the hero sheet over. Becoming wounded discards the damage and lowers
    /// endurance and speed by one; standing up again restores them.
    public mutating func setWounded(_ wounded: Bool) {
        guard wounded != isWounded else { return }
        storedWounded = wounded
        let change = wounded ? -1 : 1
        attributes.endurance = max(0, attributes.endurance + change)
        attributes.speed = max(0, attributes.speed + change)
        if wounded { wounds = 0 }
        strain = min(strain, limits.endurance)
    }

    /// Recovers strain equal to endurance; what is left over heals damage.
    public mutating func rest() {
        let spare = max(0, limits.endurance - strain)
        strain = max(0, strain - limits.endurance)
        wounds = max(0, wounds - spare)
    }

    public var attributes: Attributes {
        get { storedAttributes ?? Attributes() }
        set { storedAttributes = newValue }
    }

    /// Changes the limits of the sheet by hand; damage and strain never stay above them.
    public mutating func setLimits(_ limits: Attributes) {
        attributes = limits
        clamp()
    }

    public var conditions: [PlayerCondition] {
        get { storedConditions ?? [] }
        set { storedConditions = newValue }
    }

    public init(id: UUID = UUID(), name: String, cards: [TableCard] = [], wounds: Int = 0, strain: Int = 0, experience: Int = 0, credits: Int = 0) {
        self.id = id
        self.name = name
        self.cards = cards
        self.wounds = wounds
        self.strain = strain
        self.experience = experience
        self.credits = credits
    }
}

public struct Enemy: Codable, Identifiable, Hashable, TokenHolder {
    public var id = UUID()
    public var name: String
    public var health = 0
    /// Deployment card shown next to the figure, when it was added from the library.
    public var cardID: UUID?
    private var storedActivated: Bool?
    private var storedConditions: [PlayerCondition]?
    private var storedTokens: [PowerToken]?

    public var conditions: [PlayerCondition] {
        get { storedConditions ?? [] }
        set { storedConditions = newValue }
    }

    public var tokens: [PowerToken] {
        get { storedTokens ?? [] }
        set { storedTokens = newValue }
    }

    /// Whether the figure has already had its turn this round.
    public var activated: Bool {
        get { storedActivated ?? false }
        set { storedActivated = newValue }
    }

    public init(id: UUID = UUID(), name: String, health: Int = 0) {
        self.id = id
        self.name = name
        self.health = health
    }
}

public struct Objective: Codable, Identifiable, Hashable {
    public var id = UUID()
    public var text: String
    public var done = false

    public init(id: UUID = UUID(), text: String, done: Bool = false) {
        self.id = id
        self.text = text
        self.done = done
    }
}

/// What the Imperial player keeps in front of them.
public struct ImperialSide: Codable, Hashable {
    public var deck = ""
    public var cards: [TableCard] = []
    public var experience = 0
    public var influence = 0

    public init() {}
}

public struct Session: Codable, Hashable {
    public var mission = ""
    public var round = 1
    public var threat = 0
    public var players: [Player] = []
    public var enemies: [Enemy] = []
    public var objectives: [Objective] = []
    private var storedAllies: [Enemy]?
    private var storedImperial: ImperialSide?
    private var storedLog: [LogLine]?
    /// The card of the mission being played, when it was picked from the library.
    public var missionCard: UUID?
    /// The campaign this mission belongs to.
    public var campaign: UUID?
    /// What the campaign put on the table, to tell what the mission changed.
    public var campaignStart: Campaign.Start?

    /// What has happened at the table.
    public var log: [LogLine] {
        get { storedLog ?? [] }
        set { storedLog = newValue.isEmpty ? nil : newValue }
    }

    /// Figures fighting on the Rebel side that are not heroes.
    public var allies: [Enemy] {
        get { storedAllies ?? [] }
        set { storedAllies = newValue }
    }

    public var imperial: ImperialSide {
        get { storedImperial ?? ImperialSide() }
        set { storedImperial = newValue }
    }

    /// Next round: every exhausted card is ready again and nobody has acted yet.
    public mutating func endRound() {
        round += 1
        for index in players.indices {
            players[index].activated = false
            players[index].usedAbilities = []
            ready(&players[index].cards)
        }
        ready(&imperial.cards)
        for index in enemies.indices { enemies[index].activated = false }
        for index in allies.indices { allies[index].activated = false }
    }

    private func ready(_ cards: inout [TableCard]) {
        for index in cards.indices where cards[index].state == .exhausted {
            cards[index].state = .ready
            cards[index].history.append(HistoryEntry(round: round, state: .ready))
        }
    }

    public init(mission: String = "", round: Int = 1, threat: Int = 0, players: [Player] = [], enemies: [Enemy] = [], objectives: [Objective] = []) {
        self.mission = mission
        self.round = round
        self.threat = threat
        self.players = players
        self.enemies = enemies
        self.objectives = objectives
    }
}

public struct Database: Codable, Hashable {
    public var documents: [PDFRecord] = []
    public var cards: [Card] = []
    public var session = Session()
    // Optional so that libraries saved before there were folders still load.
    private var storedShelves: [Shelf]?
    private var storedFavorites: Shelf?
    private var storedOwned: Set<String>?
    private var storedCopies: [String: Int]?
    private var storedLinks: [CatalogResource]?
    private var storedCampaigns: [Campaign]?

    public var campaigns: [Campaign] {
        get { storedCampaigns ?? [] }
        set { storedCampaigns = newValue.isEmpty ? nil : newValue }
    }

    /// Web links the player added.
    public var links: [CatalogResource] {
        get { storedLinks ?? [] }
        set { storedLinks = newValue }
    }

    /// Names of the catalog products the user has.
    public var owned: Set<String> {
        get { storedOwned ?? [] }
        set {
            storedOwned = newValue
            storedCopies = storedCopies?.filter { newValue.contains($0.key) }
        }
    }

    /// How many of a product the user has. Collectors often buy a second box.
    public func copies(of product: String) -> Int {
        owned.contains(product) ? storedCopies?[product] ?? 1 : 0
    }

    /// Sets the copies of a box and moves what comes inside it by the same amount, keeping
    /// any extra copy the user bought on its own.
    public mutating func setCopies(_ count: Int, of product: String, including contents: [String]) {
        let change = max(count, 0) - copies(of: product)
        setCopies(count, of: product)
        for name in contents { setCopies(copies(of: name) + change, of: name) }
    }

    public mutating func setCopies(_ count: Int, of product: String) {
        if count < 1 {
            owned.remove(product)
        } else {
            owned.insert(product)
            var copies = storedCopies ?? [:]
            copies[product] = count > 1 ? count : nil
            storedCopies = copies
        }
    }

    public var shelves: [Shelf] {
        get { storedShelves ?? [] }
        set { storedShelves = newValue }
    }

    public var favorites: Shelf {
        get { storedFavorites ?? Shelf(name: "") }
        set { storedFavorites = newValue }
    }

    /// Removes a document from the library and from the folders.
    public mutating func removeDocument(_ id: UUID) {
        documents.removeAll { $0.id == id }
        for index in shelves.indices { shelves[index].documents.remove(id) }
        favorites.documents.remove(id)
    }

    /// Removes a card from the library and from every place that refers to it.
    public mutating func removeCard(_ id: UUID) {
        cards.removeAll { $0.id == id }
        for index in cards.indices where cards[index].backID == id {
            cards[index].backID = nil
        }
        for index in session.players.indices {
            session.players[index].cards.removeAll { $0.cardID == id }
        }
        session.imperial.cards.removeAll { $0.cardID == id }
        for index in campaigns.indices {
            for player in campaigns[index].players.indices {
                campaigns[index].players[player].cards.removeAll { $0.cardID == id }
            }
            campaigns[index].imperial.cards.removeAll { $0.cardID == id }
        }
        for index in shelves.indices { shelves[index].cards.remove(id) }
        favorites.cards.remove(id)
    }

    public init(documents: [PDFRecord] = [], cards: [Card] = [], session: Session = Session()) {
        self.documents = documents
        self.cards = cards
        self.session = session
    }
}
