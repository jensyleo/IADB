//
//  Rerolls.swift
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

/// The dice of one side, each with the face it shows and whether it was already rerolled.
private struct Pool {
    let faces: [[DiceFace]]

    /// A state packs the face of every die (base six) and, above them, which ones were rerolled.
    var sides: Int { faces.reduce(1) { total, _ in total * 6 } }
    var initial: Range<Int> { 0..<sides }
    func rerolled(_ state: Int) -> Int { state / sides }

    func total(_ state: Int) -> DiceFace {
        var rest = state % sides, sum = DiceFace()
        for die in faces {
            sum = sum + die[rest % 6]
            rest /= 6
        }
        return sum
    }

    /// The six states each die that can still be rerolled leads to.
    func options(_ state: Int, limit: Int) -> [[Int]] {
        let mask = rerolled(state)
        guard mask.nonzeroBitCount < limit else { return [] }
        var place = 1
        return faces.indices.compactMap { die in
            defer { place *= 6 }
            guard mask & (1 << die) == 0 else { return nil }
            let cleared = state - (state % sides / place % 6) * place + (1 << die) * sides
            return (0..<6).map { cleared + $0 * place }
        }
    }

    /// Masks in an order where a reroll always comes later.
    var masks: [Int] { (0..<(1 << faces.count)).sorted { $0.nonzeroBitCount < $1.nonzeroBitCount } }
}

extension AttackOdds {
    /// The odds when dice may be rerolled, each die once at most. The attacker rerolls first and then
    /// the defender, each choosing one die at a time for what suits them on the dice showing.
    public init(attack: [Die], defense: [Die], attackRerolls: Int, defenseRerolls: Int, distance: Int? = nil,
                pierce: Int = 0, surgeDamage: Int = 0, modifiers: CombatModifiers = .init(),
                abilities: [SurgeAbility] = []) {
        guard attackRerolls > 0 || defenseRerolls > 0 else {
            self.init(attack: attack, defense: defense, distance: distance, pierce: pierce,
                      surgeDamage: surgeDamage, modifiers: modifiers, abilities: abilities)
            return
        }
        self.init()
        used = Array(repeating: 0, count: abilities.count)
        let attacking = Pool(faces: attack.map(\.faces)), defending = Pool(faces: defense.map(\.faces))

        struct Totals: Hashable { var attack, defense: DiceFace }
        var outcomes: [Totals: AttackOutcome] = [:]
        func outcome(_ totals: Totals) -> AttackOutcome {
            if let known = outcomes[totals] { return known }
            let result = AttackOutcome(attack: totals.attack, defense: totals.defense, distance: distance,
                                       pierce: pierce, surgeDamage: surgeDamage, modifiers: modifiers,
                                       abilities: abilities)
            outcomes[totals] = result
            return result
        }
        // Damage first; a hit and the effects bought only break ties.
        func score(_ totals: Totals) -> Double {
            let result = outcome(totals)
            return Double(result.damage) + (result.hits ? 0.01 : 0) + Double(result.spent.count) * 0.0001
        }

        struct Guarding: Hashable { var attack: DiceFace; var state: Int }
        var defended: [Guarding: (value: Double, next: [Int]?)] = [:]
        /// The defender wants the score low.
        func defend(_ attack: DiceFace, _ state: Int) -> (value: Double, next: [Int]?) {
            let key = Guarding(attack: attack, state: state)
            if let known = defended[key] { return known }
            var best: (value: Double, next: [Int]?) = (score(Totals(attack: attack, defense: defending.total(state))), nil)
            for option in defending.options(state, limit: defenseRerolls) {
                let value = option.reduce(0) { $0 + defend(attack, $1).value } / 6
                if value < best.value - 1e-9 { best = (value, option) }
            }
            defended[key] = best
            return best
        }

        struct Throwing: Hashable { var state, guarding: Int }
        var attacked: [Throwing: (value: Double, next: [Int]?)] = [:]
        /// The attacker wants it high, knowing what the defender will answer.
        func press(_ state: Int, _ guarding: Int) -> (value: Double, next: [Int]?) {
            let key = Throwing(state: state, guarding: guarding)
            if let known = attacked[key] { return known }
            var best: (value: Double, next: [Int]?) = (defend(attacking.total(state), guarding).value, nil)
            for option in attacking.options(state, limit: attackRerolls) {
                let value = option.reduce(0) { $0 + press($1, guarding).value } / 6
                if value > best.value + 1e-9 { best = (value, option) }
            }
            attacked[key] = best
            return best
        }

        // Follow those choices forward, carrying the probability of every way there.
        var stopped: [Guarding: Double] = [:]
        let start = 1 / Double(attacking.sides * defending.sides)
        for guarding in defending.initial {
            var mass = [Int: Double](uniqueKeysWithValues: attacking.initial.map { ($0, start) })
            for mask in attacking.masks {
                for (state, chance) in mass where attacking.rerolled(state) == mask {
                    if let next = press(state, guarding).next {
                        for after in next { mass[after, default: 0] += chance / 6 }
                    } else {
                        stopped[Guarding(attack: attacking.total(state), state: guarding), default: 0] += chance
                    }
                }
            }
        }
        for mask in defending.masks {
            for (key, chance) in stopped where defending.rerolled(key.state) == mask {
                if let next = defend(key.attack, key.state).next {
                    for after in next { stopped[Guarding(attack: key.attack, state: after), default: 0] += chance / 6 }
                } else {
                    add(outcome(Totals(attack: key.attack, defense: defending.total(key.state))), chance: chance)
                }
            }
        }
    }
}
