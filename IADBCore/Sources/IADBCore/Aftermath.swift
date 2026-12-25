//
//  Aftermath.swift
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

/// What a rolled attack leaves behind on the two figures.
public struct AttackAftermath: Hashable {
    /// Damage the target suffers, and the harmful conditions that come with it.
    public var damage = 0
    public var inflicted: [PlayerCondition] = []
    /// What the attacker recovers and gets.
    public var healed = 0
    public var rested = 0
    public var gained: [PlayerCondition] = []
    public var tokens: [PowerToken] = []
    /// A bleeding attacker suffers 1 strain once the attack is resolved.
    public var bled = 0

    public init() {}

    /// `abilities` is the list the outcome was worked out with. Only what the surge abilities spent
    /// name plainly is applied: what reaches other figures, such as Blast and Cleave, stays with the players.
    public init(_ outcome: AttackOutcome, abilities: [SurgeAbility], hero: Bool, bleeding: Bool = false) {
        bled = bleeding ? 1 : 0
        guard outcome.hits else { return }
        damage = outcome.damage
        for text in outcome.spent.compactMap({ abilities[$0].en }).flatMap({ $0.components(separatedBy: ", ") }) {
            switch text {
            // A target that suffers no damage gets no harmful condition.
            case "Stun": if damage > 0 { inflicted.append(.stunned) }
            case "Bleed": if damage > 0 { inflicted.append(.bleeding) }
            case "Weaken": if damage > 0 { inflicted.append(.weakened) }
            case "Focus", "Exhaust the card to become Focused": gained.append(.focused)
            case "Hide": gained.append(.hidden)
            case "Gain a Damage token": tokens.append(.damage)
            case "Gain a Surge token": tokens.append(.surge)
            case "Gain a Block token": tokens.append(.block)
            default:
                let words = text.split(separator: " ")
                if words.count == 3, words[0] == "Recover", words[2] == "damage" { healed += Int(words[1]) ?? 0 }
            }
        }
        // Every hero can spend one spare surge to recover 1 strain.
        if hero, outcome.surge > 0 { rested = 1 }
    }
}

extension TokenHolder {
    mutating func receive(_ conditions: [PlayerCondition]) {
        for condition in conditions where !self.conditions.contains(condition) { self.conditions.append(condition) }
    }

    mutating func receive(_ gained: [PowerToken], unlimited: Bool) {
        for token in gained where unlimited || tokens.count < PowerToken.limit { tokens.append(token) }
    }
}

extension Player {
    /// A figure without room for more strain suffers damage instead.
    mutating func suffer(strain amount: Int) {
        let room = limits.endurance > 0 ? max(0, limits.endurance - strain) : amount
        strain += min(amount, room)
        wounds += amount - min(amount, room)
    }

    /// At full damage a healthy hero turns the sheet over; a wounded one is left for the table to take out.
    mutating func settleDamage() {
        guard limits.health > 0, wounds >= limits.health else { return }
        wounds = limits.health
        if !isWounded { setWounded(true) }
    }
}

extension Session {
    /// Exhausts one ready card in play for each card used: the very copy when `key` names it,
    /// and otherwise one of that card held by whoever takes part, then by anyone at the table.
    public mutating func exhaust(_ used: [(key: String, cardID: UUID)], by figures: [String]) {
        var done = Set<String>()
        for use in used {
            let copy = String(use.key.prefix(36))
            guard done.insert("\(copy)|\(use.cardID)").inserted else { continue }
            let holders = players.indices.sorted { a, _ in figures.contains { $0.hasPrefix(players[a].id.uuidString) } }
            func ready(_ matches: (TableCard) -> Bool) -> Bool {
                for player in holders {
                    if let at = players[player].cards.firstIndex(where: { $0.state == .ready && matches($0) }) {
                        players[player].cards[at].turn(.exhausted, round: round)
                        return true
                    }
                }
                if let at = imperial.cards.firstIndex(where: { $0.state == .ready && matches($0) }) {
                    imperial.cards[at].turn(.exhausted, round: round)
                    return true
                }
                return false
            }
            // The copy itself, even if it is already exhausted, settles it.
            let all = players.flatMap(\.cards) + imperial.cards
            if all.contains(where: { $0.id.uuidString == copy }) {
                _ = ready { $0.id.uuidString == copy }
            } else {
                _ = ready { $0.cardID == use.cardID }
            }
        }
    }

    /// The figures of an attack are named by the identifier of who they are on the table, which for
    /// allies and enemies may be followed by more. `health` is what a full figure has, 0 when unknown.
    public mutating func apply(_ aftermath: AttackAftermath, attacker: String?, defender: String?,
                               unlimitedTokens: Bool = false, health: (Enemy) -> Int) {
        if let id = defender {
            if let at = players.firstIndex(where: { id.hasPrefix($0.id.uuidString) }) {
                players[at].wounds += aftermath.damage
                players[at].receive(aftermath.inflicted)
                if aftermath.damage > 0 { players[at].settleDamage() }
            } else {
                func hurt(_ figure: inout Enemy) {
                    figure.health = max(0, figure.health - aftermath.damage)
                    figure.receive(aftermath.inflicted)
                }
                if let at = allies.firstIndex(where: { id.hasPrefix($0.id.uuidString) }) { hurt(&allies[at]) }
                if let at = enemies.firstIndex(where: { id.hasPrefix($0.id.uuidString) }) { hurt(&enemies[at]) }
            }
        }
        guard let id = attacker else { return }
        if let at = players.firstIndex(where: { id.hasPrefix($0.id.uuidString) }) {
            players[at].wounds = max(0, players[at].wounds - aftermath.healed)
            players[at].strain = max(0, players[at].strain - aftermath.rested)
            players[at].receive(aftermath.gained)
            players[at].receive(aftermath.tokens, unlimited: unlimitedTokens)
            if aftermath.bled > 0 {
                players[at].suffer(strain: aftermath.bled)
                players[at].settleDamage()
            }
        } else {
            func reward(_ figure: inout Enemy) {
                let full = health(figure)
                if full > 0 { figure.health = min(max(full, figure.health), figure.health + aftermath.healed) }
                figure.receive(aftermath.gained)
                figure.receive(aftermath.tokens, unlimited: unlimitedTokens)
                figure.health = max(0, figure.health - aftermath.bled)
            }
            if let at = allies.firstIndex(where: { id.hasPrefix($0.id.uuidString) }) { reward(&allies[at]) }
            if let at = enemies.firstIndex(where: { id.hasPrefix($0.id.uuidString) }) { reward(&enemies[at]) }
        }
    }
}
