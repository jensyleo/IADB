//
//  CardDice.swift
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

/// The dice printed on a card. The player's library keeps them in "dice.json", keyed by card;
/// the app ships none of them.
public struct CardDice: Codable, Hashable, Sendable {
    public var attack: [Die]
    public var defense: [Die]
    public var melee: Bool
    /// Some weapons print no dice: their attack is what the hero rolls in one of the attribute tests.
    public var trial: HeroTrial?
    /// What the card changes in a combat besides the dice.
    public var effects: [CardEffect]?
    /// What the card's surge symbols can buy.
    public var surges: [SurgeAbility]?

    public init(attack: [Die] = [], defense: [Die] = [], melee: Bool = false, trial: HeroTrial? = nil,
                effects: [CardEffect]? = nil, surges: [SurgeAbility]? = nil) {
        self.surges = surges
        self.attack = attack
        self.defense = defense
        self.melee = melee
        self.trial = trial
        self.effects = effects
    }

    /// A hand-written entry may leave out whatever its card does not have.
    public init(from decoder: any Decoder) throws {
        let entry = try decoder.container(keyedBy: CodingKeys.self)
        attack = try entry.decodeIfPresent([Die].self, forKey: .attack) ?? []
        defense = try entry.decodeIfPresent([Die].self, forKey: .defense) ?? []
        melee = try entry.decodeIfPresent(Bool.self, forKey: .melee) ?? false
        trial = try entry.decodeIfPresent(HeroTrial.self, forKey: .trial)
        effects = try entry.decodeIfPresent([CardEffect].self, forKey: .effects)
        surges = try entry.decodeIfPresent([SurgeAbility].self, forKey: .surges)
    }

    /// The attack with this card in the hands of a hero with those attribute dice.
    public func attack(by hero: HeroDice?) -> [Die] {
        guard let trial else { return attack }
        return (hero?[trial] ?? []).compactMap { Die(rawValue: $0.rawValue) }
    }

    public static func read(_ url: URL) -> [UUID: CardDice] {
        guard let data = try? Data(contentsOf: url),
              let stored = try? JSONDecoder().decode([String: CardDice].self, from: data) else { return [:] }
        return Dictionary(stored.compactMap { key, dice in UUID(uuidString: key).map { ($0, dice) } }) { first, _ in first }
    }
}

/// One thing a card does to a combat. As with the dice, the player's library holds them.
public struct CardEffect: Codable, Hashable, Sendable {
    /// The side whose player uses it, which is not always the side whose numbers it changes.
    public enum Side: String, Codable, Sendable { case attack, defense }

    public enum Kind: String, Codable, Sendable {
        /// Always applies to the figure that has the card.
        case fixed
        /// The player decides, or it depends on something the app cannot see.
        case optional
        /// Helps a figure other than the one that has the card.
        case friend
        /// Rerolls and conversions: a reminder, with nothing to add up.
        case note
    }

    public var side: Side
    public var kind: Kind
    public var name: String
    public var nameES: String?
    /// When it applies.
    public var en: String?
    public var es: String?

    public var damage: Int?, surge: Int?, accuracy: Int?, pierce: Int?
    public var block: Int?, evade: Int?, dodge: Int?
    public var perEvade: Int?, ifNoBlock: Int?
    public var removeDefense: Int?
    public var dice: [Die]?
    public var minDistance: Int?
    public var meleeOnly: Bool?
    /// A card one hero holds that also covers the others at the table.
    public var shared: Bool?
    /// Dice of its own side the card lets reroll; three or more stands for all of them.
    public var reroll: Int?
    /// Rolled results the defender may turn into the other kind, when that suits them.
    public var blockToEvade: Int?, evadeToBlock: Int?
    /// The attacker may use each surge ability twice.
    public var overload: Bool?
    /// The defender ignores Pierce.
    public var noPierce: Bool?
    /// Surge abilities the card lends to the attack.
    public var surges: [SurgeAbility]?
    /// Who may use it: names of figures or traits. Anyone when nil.
    public var only: [String]?
    /// Using it exhausts the card.
    public var exhausts: Bool?

    public init(side: Side, kind: Kind, name: String, nameES: String? = nil, en: String? = nil, es: String? = nil,
                damage: Int? = nil, surge: Int? = nil, accuracy: Int? = nil, pierce: Int? = nil,
                block: Int? = nil, evade: Int? = nil, dodge: Int? = nil, perEvade: Int? = nil, ifNoBlock: Int? = nil,
                removeDefense: Int? = nil, dice: [Die]? = nil, minDistance: Int? = nil, meleeOnly: Bool? = nil,
                shared: Bool? = nil, reroll: Int? = nil, blockToEvade: Int? = nil, evadeToBlock: Int? = nil,
                overload: Bool? = nil) {
        self.shared = shared
        (self.reroll, self.blockToEvade, self.evadeToBlock, self.overload) = (reroll, blockToEvade, evadeToBlock, overload)
        (self.side, self.kind, self.name, self.nameES, self.en, self.es) = (side, kind, name, nameES, en, es)
        (self.damage, self.surge, self.accuracy, self.pierce) = (damage, surge, accuracy, pierce)
        (self.block, self.evade, self.dodge, self.perEvade, self.ifNoBlock) = (block, evade, dodge, perEvade, ifNoBlock)
        (self.removeDefense, self.dice, self.minDistance, self.meleeOnly) = (removeDefense, dice, minDistance, meleeOnly)
    }

    /// Whether a figure of that name and those traits may use it.
    public func allows(name: String, traits: [String]) -> Bool {
        only?.contains { $0 == name || traits.contains($0) } ?? true
    }

    /// Whether it counts in an attack made from that far; nil is a melee attack.
    public func applies(distance: Int?) -> Bool {
        if meleeOnly == true, distance != nil { return false }
        if let minDistance { return (distance ?? 0) >= minDistance }
        return true
    }
}

/// Everything added to the dice of one attack.
public struct CombatModifiers: Hashable, Sendable {
    public var damage = 0, surge = 0, accuracy = 0, pierce = 0
    public var block = 0, evade = 0, dodge = 0
    public var blockPerEvade = 0, blockIfNone = 0
    public var removeDefense = 0
    public var attackRerolls = 0, defenseRerolls = 0
    public var blockToEvade = 0, evadeToBlock = 0
    public var overload = false
    public var noPierce = false
    public var attackDice: [Die] = []
    public var defenseDice: [Die] = []

    public init() {}

    public init(_ effects: [CardEffect], distance: Int?) {
        for effect in effects where effect.applies(distance: distance) {
            damage += effect.damage ?? 0
            surge += effect.surge ?? 0
            accuracy += effect.accuracy ?? 0
            pierce += effect.pierce ?? 0
            block += effect.block ?? 0
            evade += effect.evade ?? 0
            dodge += effect.dodge ?? 0
            blockPerEvade += effect.perEvade ?? 0
            blockIfNone += effect.ifNoBlock ?? 0
            removeDefense += effect.removeDefense ?? 0
            if effect.side == .attack { attackRerolls += effect.reroll ?? 0 } else { defenseRerolls += effect.reroll ?? 0 }
            blockToEvade += effect.blockToEvade ?? 0
            evadeToBlock += effect.evadeToBlock ?? 0
            overload = overload || effect.overload == true
            noPierce = noPierce || effect.noPierce == true
            attackDice += (effect.dice ?? []).filter(Die.attack.contains)
            defenseDice += (effect.dice ?? []).filter(Die.defense.contains)
        }
    }

    /// The defense dice left once the added ones are in and the removed ones are out, black first.
    public func defense(_ dice: [Die]) -> [Die] {
        var pool = dice + defenseDice
        for _ in 0..<max(0, removeDefense) {
            guard let index = pool.firstIndex(of: .black) ?? pool.indices.first else { break }
            pool.remove(at: index)
        }
        return pool
    }
}
