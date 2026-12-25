//
//  Fighters.swift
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

import IADBCore
import SwiftUI

/// One effect of a card, ready to show: under whose name, and in which words.
struct Effect: Identifiable, Hashable {
    var id: String
    var title: String
    var detail: String
    var value: CardEffect
    /// The card that gives it, to show its picture.
    var card: UUID
}

/// What one card lets the attacker buy with surges.
struct Surge: Identifiable, Hashable {
    var id: String
    var ability: SurgeAbility
    var card: UUID
}

/// Someone, or some weapon, that takes part in an attack.
struct Fighter: Identifiable, Hashable {
    var id: String
    var name: String
    var dice: [Die] = []
    var melee = false
    /// In the game on the table right now.
    var playing = false
    /// The hero's player, whose weapons and cards come with the figure.
    var player: UUID?
    /// The card to show: a figure's, a weapon's or a hero's sheet.
    var card: UUID?
    var effects: [Effect] = []
    var surges: [Surge] = []
    var conditions: [PlayerCondition] = []
    var tokens: [PowerToken] = []
}

extension Store {
    /// Cards that belong to a hero's player or are added by hand, as opposed to figures and sheets.
    private func isCard(_ card: Card) -> Bool { card.category != .deployment && card.category != .hero }

    private var cardsByID: [UUID: Card] { Dictionary(db.cards.map { ($0.id, $0) }) { first, _ in first } }

    private func effects(of card: Card, _ dice: CardDice, key: String, side: CardEffect.Side,
                         friends: Bool = false) -> [Effect] {
        // The effects come with their own words in both languages; this entry only says which one is in use.
        let spanish = String(localized: "effects.language") == "es"
        return (dice.effects ?? []).enumerated().compactMap { number, effect in
            guard effect.side == side, (effect.kind == .friend) == friends else { return nil }
            var title = (spanish ? effect.nameES : nil) ?? effect.name
            // A card named after itself shows the name the rest of the app gives it.
            if effect.name == card.name { title = shownName(card.name) }
            else if card.category != .deployment, effect.name.hasPrefix(card.name + ":") {
                title = shownName(card.name) + title.drop { $0 != ":" }
            }
            return Effect(id: "\(key)#\(number)", title: title, detail: (spanish ? effect.es : effect.en) ?? "",
                          value: effect, card: card.id)
        }
    }

    private func surges(of card: Card, _ dice: CardDice, key: String) -> [Surge] {
        (dice.surges ?? []).enumerated().map { Surge(id: "\(key)§\($0.offset)", ability: $0.element, card: card.id) }
    }

    /// The Imperial class cards in play that add surge abilities. Attachments and cards that have to be
    /// exhausted say so in their data and stay off until the player switches them on.
    private func imperialSurges(_ known: [UUID: CardDice], _ cards: [UUID: Card]) -> [Surge] {
        db.session.imperial.cards.filter { $0.state == .ready }.flatMap { item -> [Surge] in
            guard let card = cards[item.cardID], let dice = known[card.id] else { return [] }
            return surges(of: card, dice, key: item.id.uuidString)
        }
    }

    /// The class cards and rewards a hero has ready can add surge abilities to any weapon.
    private func heroSurges(_ player: Player, _ known: [UUID: CardDice], _ cards: [UUID: Card]) -> [Surge] {
        player.cards.filter { $0.state == .ready }.flatMap { item -> [Surge] in
            guard let card = cards[item.cardID], isCard(card), let dice = known[card.id],
                  dice.attack.isEmpty, dice.trial == nil else { return [] }
            return surges(of: card, dice, key: item.id.uuidString)
        }
    }

    /// The same ability is printed on several copies and reprints; one line is enough.
    private func unique(_ effects: [Effect]) -> [Effect] {
        var seen = Set<String>()
        return effects.filter { seen.insert("\($0.title)|\($0.value.hashValue)").inserted }
    }

    /// The sheet is filed under the hero's own folder, one picture for each side of it.
    private func sheet(of player: Player, _ known: [UUID: CardDice]) -> Card? {
        db.cards.first {
            ($0.category == .hero || $0.category == .heroClass) && known[$0.id]?.defense.isEmpty == false
                && $0.sourceName.contains("/\(player.hero)/")
                && $0.sourceName.localizedCaseInsensitiveContains("wounded") == player.isWounded
        }
    }

    /// The hero's own side of an attack: what the sheet and the cards on the table give.
    private func heroEffects(_ player: Player, side: CardEffect.Side, _ known: [UUID: CardDice],
                             _ cards: [UUID: Card]) -> [Effect] {
        var found: [Effect] = []
        if let sheet = sheet(of: player, known), let dice = known[sheet.id] {
            found += effects(of: sheet, dice, key: player.id.uuidString, side: side)
        }
        for item in player.cards where item.state != .discarded {
            guard let card = cards[item.cardID], isCard(card), let dice = known[card.id],
                  // A weapon's own numbers count only when it is the one used.
                  dice.attack.isEmpty, dice.trial == nil else { continue }
            found += effects(of: card, dice, key: item.id.uuidString, side: side)
                // An exhausted card cannot be exhausted again, but what it gives all the time stays.
                .filter { item.state != .exhausted || $0.value.kind == .fixed }
        }
        return unique(found)
    }

    private func byName(_ fighters: [Fighter]) -> [Fighter] {
        var seen = Set<String>()
        // Two cards of the same name are different figures when what they do differs.
        return fighters.filter {
            seen.insert("\($0.name)|\($0.dice.map(\.rawValue))|\($0.melee)|\(Set($0.effects.map(\.value)).hashValue)|\($0.surges.map(\.ability).hashValue)").inserted
        }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    private func figure(_ card: Card, _ dice: CardDice, side: CardEffect.Side, key: String = "") -> Fighter? {
        let pool = side == .attack ? dice.attack : dice.defense
        guard !pool.isEmpty else { return nil }
        return Fighter(id: key + card.id.uuidString, name: shownName(card.name), dice: pool, melee: dice.melee,
                       playing: !key.isEmpty, card: card.id,
                       effects: effects(of: card, dice, key: key + card.id.uuidString, side: side),
                       surges: side == .attack ? surges(of: card, dice, key: key + card.id.uuidString) : [])
    }

    /// Who can attack or be attacked: the heroes and allies on the table first, then every figure in the box.
    func fighters(_ side: CardEffect.Side, index: CardIndex) -> [Fighter] {
        let known = cardDice
        guard !known.isEmpty else { return [] }
        let cards = cardsByID
        var playing: [Fighter] = []
        for player in db.session.players where !player.hero.isEmpty {
            let name = player.name == player.hero ? shownName(player.hero) : "\(player.name) · \(shownName(player.hero))"
            var fighter = Fighter(id: player.id.uuidString, name: name, playing: true, player: player.id,
                                  effects: heroEffects(player, side: side, known, cards),
                                  surges: side == .attack ? heroSurges(player, known, cards) : [],
                                  conditions: player.conditions, tokens: player.tokens)
            let sheet = sheet(of: player, known)
            fighter.card = sheet?.id
            if side == .attack, let sheet, let dice = known[sheet.id] {
                fighter.surges += surges(of: sheet, dice, key: player.id.uuidString)
            }
            if side == .defense {
                guard let sheet else { continue }
                fighter.dice = known[sheet.id]?.defense ?? []
            }
            playing.append(fighter)
        }
        let empire = side == .attack ? imperialSurges(known, cards) : []
        // The Empire's cards also lead its mercenaries, never a Rebel figure (the Rebel faction is 0).
        func led(_ card: UUID) -> [Surge] {
            index.facets[card]?.values[.faction]?.map(\.order).contains(0) == false ? empire : []
        }
        for ally in db.session.allies + db.session.enemies {
            guard let id = ally.cardID, let card = cards[id], let dice = known[id],
                  var fighter = figure(card, dice, side: side, key: ally.id.uuidString) else { continue }
            fighter.conditions = ally.conditions
            fighter.tokens = ally.tokens
            fighter.surges += led(card.id)
            playing.append(fighter)
        }
        let box = db.cards.compactMap { card -> Fighter? in
            guard card.category == .deployment, let dice = known[card.id],
                  var fighter = figure(card, dice, side: side) else { return nil }
            fighter.surges += led(card.id)
            return fighter
        }
        return playing + byName(box)
    }

    /// The weapons a hero can use: those on the player's side of the table first, then every one.
    /// The roster gives the hero's sheet, for the weapons that roll the hero's own attribute dice.
    func weapons(of attacker: Fighter?, roster: [HeroKit]) -> [Fighter] {
        let known = cardDice
        let cards = cardsByID
        var mine: [Fighter] = []
        if let player = db.session.players.first(where: { $0.id == attacker?.player }) {
            let kit = roster.first { $0.name == player.hero }
            let printed = printedDice(of: player, sheet: player.isWounded ? kit?.woundedSheet ?? kit?.sheet : kit?.sheet)
            let trials = player.dice ?? printed
            for item in player.cards where item.state != .discarded {
                guard let card = cards[item.cardID], isCard(card), let dice = known[card.id] else { continue }
                let pool = dice.attack(by: trials)
                guard !pool.isEmpty else { continue }
                mine.append(Fighter(id: item.id.uuidString, name: shownName(card.name), dice: pool, melee: dice.melee,
                                    playing: true, card: card.id,
                                    effects: effects(of: card, dice, key: item.id.uuidString, side: .attack),
                                    surges: surges(of: card, dice, key: item.id.uuidString)))
            }
        }
        let box = db.cards.compactMap { card -> Fighter? in
            guard isCard(card), let dice = known[card.id], !dice.attack.isEmpty else { return nil }
            return Fighter(id: card.id.uuidString, name: shownName(card.name), dice: dice.attack, melee: dice.melee, card: card.id,
                           effects: effects(of: card, dice, key: card.id.uuidString, side: .attack),
                           surges: surges(of: card, dice, key: card.id.uuidString))
        }
        return mine + byName(box)
    }

    /// What can be added by hand to one side: only what could really be in play for that figure.
    /// That is abilities of figures of its own faction, cards another hero at the table holds and shares,
    /// the Imperial class cards for the Empire, and command cards. A hero's own cards, items and rewards
    /// show up by themselves once they are among the player's cards.
    func otherEffects(_ side: CardEffect.Side, for fighter: Fighter?, index: CardIndex) -> [Effect] {
        guard let fighter else { return [] }
        let known = cardDice
        let rebel = 0, imperial = 1
        func factions(_ id: UUID) -> [Int] { index.facets[id]?.values[.faction]?.map(\.order) ?? [] }
        let own = fighter.player.map { _ in [rebel] } ?? fighter.card.map(factions) ?? []
        // What the other heroes have ready in front of them.
        let shared = Set(db.session.players.filter { $0.id != fighter.player }
            .flatMap { $0.cards.filter { $0.state == .ready }.map(\.cardID) })
        let name = fighter.card.flatMap { card($0) }?.name

        var found: [Effect] = []
        for card in db.cards {
            guard let dice = known[card.id], dice.effects != nil else { continue }
            let key = "other" + card.id.uuidString
            let friends = effects(of: card, dice, key: key, side: side, friends: true)
            let plain = dice.attack.isEmpty && dice.defense.isEmpty
                ? effects(of: card, dice, key: key, side: side) : []
            switch card.category {
            case .deployment:
                // Nobody stands next to themself.
                if card.name != name, factions(card.id).contains(where: own.contains) { found += friends }
            case .command:
                // Cards name the figure or the trait that may play them.
                let figure = fighter.player.flatMap { id in db.session.players.first { $0.id == id }?.hero }
                    ?? (name ?? "").replacing(#/ \(Elite\)| · .*/#, with: "")
                let traits = fighter.card.flatMap { index.facets[$0]?.values[.trait]?.map(\.name) } ?? []
                found += plain.filter { $0.value.allows(name: figure, traits: traits) }
            case .heroClass:
                if card.sourceName.contains("/Rebel Heroes/") {
                    // A hero's own cards list themselves; another's only counts if that hero really holds it.
                    if own.contains(rebel), shared.contains(card.id) {
                        found += friends + plain.filter { $0.value.shared == true }
                    }
                } else if own.contains(imperial) {
                    found += plain + friends
                }
            case .reward:
                if own.contains(rebel), shared.contains(card.id) { found += plain.filter { $0.value.shared == true } }
            default:
                break
            }
        }
        // What the figure already lists is not offered twice.
        let listed = Set(fighter.effects.map { "\($0.title)|\($0.value.hashValue)" })
        return unique(found).filter { !listed.contains("\($0.title)|\($0.value.hashValue)") }
            .sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
    }
}

/// A button that opens a searchable list, and says who was chosen.
struct FighterPicker: View {
    let title: LocalizedStringKey
    let fighters: [Fighter]
    let chosen: Fighter?
    let choose: (Fighter) -> Void

    @Environment(Store.self) private var store

    @State private var open = false
    @State private var search = ""

    private var found: [Fighter] {
        search.isEmpty ? fighters : fighters.filter { $0.name.localizedStandardContains(search) }
    }

    var body: some View {
        Button { open = true } label: {
            HStack(spacing: 8) {
                Text(title).font(Theme.caption).foregroundStyle(.secondary)
                if let chosen {
                    Text(verbatim: chosen.name).font(Theme.body.bold()).lineLimit(1)
                    if !chosen.dice.isEmpty { squares(chosen.dice) }
                } else {
                    Text("Choose…").font(Theme.body.bold())
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.up.chevron.down")
            }
            .padding(10)
            .contentShape(.rect)
            .background(.black.opacity(0.35), in: .rect(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(chosen == nil ? .white.opacity(0.08) : Theme.accent.opacity(0.8), lineWidth: 1.5))
        }
        .buttonStyle(.plain)
        .popover(isPresented: $open, arrowEdge: .bottom) {
            VStack(spacing: 8) {
                TextField("Search", text: $search).textFieldStyle(.roundedBorder)
                if found.isEmpty {
                    Text("Nothing found").font(Theme.body).foregroundStyle(.secondary).frame(maxHeight: .infinity)
                } else {
                    List {
                        let playing = found.filter(\.playing)
                        if !playing.isEmpty { Section("On the table") { ForEach(playing) { row($0) } } }
                        Section("All") { ForEach(found.filter { !$0.playing }) { row($0) } }
                    }
                }
            }
            .padding(10)
            .frame(width: 420, height: 480)
        }
    }

    private func row(_ fighter: Fighter) -> some View {
        Button {
            choose(fighter)
            search = ""
            open = false
        } label: {
            HStack(spacing: 10) {
                if let card = fighter.card, let image = store.image(for: card) {
                    Image(nsImage: image).resizable().scaledToFit().frame(width: 72, height: 80)
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text(verbatim: fighter.name).lettered()
                    // What the card gives all the time, which also tells apart two figures of the same name.
                    let always = effectValues(CombatModifiers(fighter.effects.map(\.value).filter { $0.kind == .fixed },
                                                              distance: nil))
                    if !always.isEmpty { Text(verbatim: always).font(Theme.caption).foregroundStyle(.secondary) }
                }
                Spacer(minLength: 8)
                if !fighter.dice.isEmpty { squares(fighter.dice) }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }

    /// The dice as the cards print them: one small square each.
    private func squares(_ dice: [Die]) -> some View {
        HStack(spacing: 3) {
            ForEach(Array(dice.enumerated()), id: \.offset) { entry in
                RoundedRectangle(cornerRadius: 2).fill(entry.element.color).frame(width: 12, height: 12)
                    .overlay(RoundedRectangle(cornerRadius: 2).stroke(.white.opacity(0.7), lineWidth: 1))
            }
        }
        // The grey of the badge on the cards, so the black die does not pass for an empty box.
        .padding(3)
        .background(Color(white: 0.45), in: .rect(cornerRadius: 4))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(dice.map { String(localized: String.LocalizationValue($0.rawValue)) }.joined(separator: ", ")))
    }
}
