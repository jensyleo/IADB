//
//  Dice.swift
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

/// What one face, or a whole roll, shows.
public struct DiceFace: Hashable, Sendable {
    public var damage = 0, surge = 0, accuracy = 0, block = 0, evade = 0
    /// Counted, so a card that cancels one dodge leaves a second one standing.
    public var dodges = 0
    public var dodge: Bool { dodges > 0 }

    public init(damage: Int = 0, surge: Int = 0, accuracy: Int = 0, block: Int = 0, evade: Int = 0, dodge: Bool = false) {
        (self.damage, self.surge, self.accuracy, self.block, self.evade) = (damage, surge, accuracy, block, evade)
        dodges = dodge ? 1 : 0
    }

    public static func + (a: DiceFace, b: DiceFace) -> DiceFace {
        var sum = DiceFace(damage: a.damage + b.damage, surge: a.surge + b.surge, accuracy: a.accuracy + b.accuracy,
                           block: a.block + b.block, evade: a.evade + b.evade)
        sum.dodges = a.dodges + b.dodges
        return sum
    }
}

public enum Die: String, CaseIterable, Codable, Sendable {
    case blue, green, yellow, red, black, white

    public static let attack: [Die] = [.blue, .green, .yellow, .red]
    public static let defense: [Die] = [.black, .white]

    private static func a(_ damage: Int, _ surge: Int, _ accuracy: Int = 0) -> DiceFace {
        DiceFace(damage: damage, surge: surge, accuracy: accuracy)
    }

    private static func d(_ block: Int, _ evade: Int = 0, dodge: Bool = false) -> DiceFace {
        DiceFace(block: block, evade: evade, dodge: dodge)
    }

    public var faces: [DiceFace] {
        switch self {
        case .blue: [Self.a(0, 1, 2), Self.a(1, 0, 2), Self.a(2, 0, 3), Self.a(1, 1, 3), Self.a(2, 0, 4), Self.a(1, 0, 5)]
        case .green: [Self.a(0, 1, 1), Self.a(1, 1, 1), Self.a(2, 0, 1), Self.a(1, 1, 2), Self.a(2, 0, 2), Self.a(2, 0, 3)]
        case .yellow: [Self.a(0, 1), Self.a(1, 2), Self.a(2, 0, 1), Self.a(1, 1, 1), Self.a(0, 1, 2), Self.a(1, 0, 2)]
        case .red: [Self.a(1, 0), Self.a(2, 0), Self.a(2, 0), Self.a(2, 1), Self.a(3, 0), Self.a(3, 0)]
        case .black: [Self.d(1), Self.d(1), Self.d(2), Self.d(2), Self.d(3), Self.d(0, 1)]
        case .white: [Self.d(0), Self.d(1), Self.d(0, 1), Self.d(1, 1), Self.d(1, 1), Self.d(0, dodge: true)]
        }
    }

    /// Every total the dice can give, with its probability.
    public static func roll(_ dice: [Die]) -> [DiceFace: Double] {
        dice.reduce(into: [DiceFace(): 1.0]) { totals, die in
            var next: [DiceFace: Double] = [:]
            for (total, chance) in totals {
                for face in die.faces { next[total + face, default: 0] += chance / 6 }
            }
            totals = next
        }
    }
}

/// The odds of one attack.
public struct AttackOdds: Sendable {
    /// Chance that the attack is not dodged and reaches the target.
    public var hit = 0.0
    public var averageDamage = 0.0
    public var averageSurge = 0.0
    /// Chance of suffering exactly each amount of damage.
    public var damage: [Int: Double] = [:]
    /// Chance of keeping exactly each number of surges after evades.
    public var surge: [Int: Double] = [:]
    /// Chance of spending each of the surge abilities, in the order they were given.
    public var used: [Double] = []

    init() {}

    mutating func add(_ outcome: AttackOutcome, chance: Double) {
        if outcome.hits { hit += chance }
        for index in outcome.spent { used[index] += chance }
        damage[outcome.damage, default: 0] += chance
        surge[outcome.available, default: 0] += chance
        averageDamage += chance * Double(outcome.damage)
        averageSurge += chance * Double(outcome.available)
    }

    public func chance(ofDamage amount: Int) -> Double { damage.reduce(0) { $1.key >= amount ? $0 + $1.value : $0 } }
    public func chance(ofSurges amount: Int) -> Double { surge.reduce(0) { $1.key >= amount ? $0 + $1.value : $0 } }

    /// `distance` is nil for a melee attack. `surgeDamage` is what one surge ability adds, used once.
    public init(attack: [Die], defense: [Die], distance: Int? = nil, pierce: Int = 0, surgeDamage: Int = 0,
                modifiers: CombatModifiers = .init(), abilities: [SurgeAbility] = []) {
        used = Array(repeating: 0, count: abilities.count)
        let defenses = Die.roll(defense)
        for (roll, attackChance) in Die.roll(attack) {
            for (guarding, defenseChance) in defenses {
                let chance = attackChance * defenseChance
                let outcome = AttackOutcome(attack: roll, defense: guarding, distance: distance, pierce: pierce,
                                            surgeDamage: surgeDamage, modifiers: modifiers, abilities: abilities)
                add(outcome, chance: chance)
            }
        }
    }
}

/// What one roll does once the defense is applied.
public struct AttackOutcome: Hashable, Sendable {
    public var hits: Bool
    /// Damage the target suffers.
    public var damage = 0
    /// Surges rolled that the defense did not cancel.
    public var available = 0
    /// Surges the attacker can still spend.
    public var surge = 0
    /// The surge abilities worth spending on this roll, by their place in the list given.
    public var spent: [Int] = []

    /// `attack` and `defense` are the totals of each side's dice; the modifiers are what cards,
    /// conditions and tokens add to them. Each surge ability can be used once; the best use of the
    /// surges is the one that hits, then does most damage, then brings most other effects, then costs least.
    public init(attack: DiceFace, defense: DiceFace, distance: Int? = nil, pierce: Int = 0, surgeDamage: Int = 0,
                modifiers: CombatModifiers = .init(), abilities: [SurgeAbility] = []) {
        // The defender turns results over only when that leaves the attacker worse off.
        if modifiers.blockToEvade > 0 || modifiers.evadeToBlock > 0 {
            var plain = modifiers
            (plain.blockToEvade, plain.evadeToBlock) = (0, 0)
            let turns = (-min(modifiers.evadeToBlock, defense.evade))...min(modifiers.blockToEvade, defense.block)
            let choices = turns.map { turned in
                var rolled = defense
                rolled.block -= turned
                rolled.evade += turned
                return AttackOutcome(attack: attack, defense: rolled, distance: distance, pierce: pierce,
                                     surgeDamage: surgeDamage, modifiers: plain, abilities: abilities)
            }
            self = choices.min {
                ($0.damage, $0.hits ? 1 : 0, $0.spent.count, $0.surge) < ($1.damage, $1.hits ? 1 : 0, $1.spent.count, $1.surge)
            }!
            return
        }
        let accuracy = attack.accuracy + modifiers.accuracy
        let evade = max(0, defense.evade + modifiers.evade)
        var block = defense.block + modifiers.block + modifiers.blockPerEvade * evade
        // "If you did not roll a block": only the dice count for this.
        if defense.block == 0 { block += modifiers.blockIfNone }
        hits = false
        let dodges = max(0, defense.dodges + modifiers.dodge)
        available = max(0, attack.surge + modifiers.surge - evade)
        let choices = abilities + (surgeDamage > 0 ? [SurgeAbility(damage: surgeDamage)] : [])
        let dealt = max(0, attack.damage + modifiers.damage)
        var best: (hits: Bool, damage: Int, effects: Int, cost: Int, set: Int)?
        // Ten abilities are far more than any attack has; the limit only keeps the search small.
        for set in 0..<(1 << min(choices.count, 10)) {
            var cost = 0, more = 0, through = max(0, pierce + modifiers.pierce), reach = accuracy, effects = 0, standing = dodges
            for (index, ability) in choices.prefix(10).enumerated() where set & (1 << index) != 0 {
                cost += ability.cost
                more += ability.damage ?? 0
                through += ability.pierce ?? 0
                reach += ability.accuracy ?? 0
                standing += ability.dodge ?? 0
                if ability.en != nil { effects += 1 }
            }
            guard cost <= available, standing <= 0 else { continue }
            let arrives = distance.map { reach >= $0 } ?? true
            // A miss spends nothing.
            guard arrives || cost == 0 else { continue }
            let damage = arrives ? max(0, dealt + more - max(0, block - (modifiers.noPierce ? 0 : through))) : 0
            let candidate = (hits: arrives, damage: damage, effects: effects, cost: cost, set: set)
            let better = best.map { (candidate.hits ? 1 : 0, candidate.damage, candidate.effects, -candidate.cost)
                > ($0.hits ? 1 : 0, $0.damage, $0.effects, -$0.cost) } ?? true
            if better { best = candidate }
        }
        // A dodge nothing can cancel: the attack misses and there is nothing to spend.
        guard let best else { available = 0; return }
        hits = best.hits
        guard hits else { return }
        damage = best.damage
        surge = available - best.cost
        spent = abilities.indices.filter { $0 < 10 && best.set & (1 << $0) != 0 }
    }
}

/// What a card lets the attacker buy with surges.
public struct SurgeAbility: Codable, Hashable, Sendable {
    public var cost: Int
    public var damage: Int?, pierce: Int?, accuracy: Int?
    /// Negative: how many dodges it takes away from the defense.
    public var dodge: Int?
    /// Can only be used while the attacker is Hidden.
    public var hidden: Bool?
    /// Only on melee attacks when true, only on ranged ones when false; nil on both.
    public var melee: Bool?
    /// Off until the player switches it on, such as a card that has to be exhausted or attached.
    public var optional: Bool?
    /// What it does besides the numbers, such as a condition, in English and Spanish.
    public var en: String?, es: String?
    /// Using it exhausts the card.
    public var exhausts: Bool?

    public init(cost: Int = 1, damage: Int? = nil, pierce: Int? = nil, accuracy: Int? = nil,
                dodge: Int? = nil, hidden: Bool? = nil, melee: Bool? = nil, optional: Bool? = nil, en: String? = nil, es: String? = nil) {
        (self.cost, self.damage, self.pierce, self.accuracy, self.en, self.es) = (cost, damage, pierce, accuracy, en, es)
        (self.dodge, self.hidden, self.melee, self.optional) = (dodge, hidden, melee, optional)
    }

    public init(from decoder: any Decoder) throws {
        let entry = try decoder.container(keyedBy: CodingKeys.self)
        cost = try entry.decodeIfPresent(Int.self, forKey: .cost) ?? 1
        damage = try entry.decodeIfPresent(Int.self, forKey: .damage)
        pierce = try entry.decodeIfPresent(Int.self, forKey: .pierce)
        accuracy = try entry.decodeIfPresent(Int.self, forKey: .accuracy)
        dodge = try entry.decodeIfPresent(Int.self, forKey: .dodge)
        hidden = try entry.decodeIfPresent(Bool.self, forKey: .hidden)
        melee = try entry.decodeIfPresent(Bool.self, forKey: .melee)
        optional = try entry.decodeIfPresent(Bool.self, forKey: .optional)
        en = try entry.decodeIfPresent(String.self, forKey: .en)
        es = try entry.decodeIfPresent(String.self, forKey: .es)
        exhausts = try entry.decodeIfPresent(Bool.self, forKey: .exhausts)
    }
}
