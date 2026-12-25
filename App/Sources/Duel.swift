//
//  Duel.swift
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

/// Who is in the attack and what each side brings besides the dice on the table.
struct Duel {
    var attacker: Fighter?
    var weapon: Fighter?
    var defender: Fighter?
    /// The optional effects the player has ticked.
    var ticked: Set<String> = []
    var addedAttack: [Effect] = []
    var addedDefense: [Effect] = []
    /// The surge abilities the player has switched: off, or on for the optional ones.
    var switched: Set<String> = []
    var attackConditions: Set<PlayerCondition> = []
    var defenseConditions: Set<PlayerCondition> = []
    /// One a side by the rules of the game; house rules allow more.
    var attackTokens: [PowerToken] = []
    var defenseTokens: [PowerToken] = []

    /// The effects the cards on each side offer, whether or not they are in use.
    var attackEffects: [Effect] { (attacker?.effects ?? []) + (weapon?.effects ?? []) }
    var defenseEffects: [Effect] { defender?.effects ?? [] }

    var offeredSurges: [Surge] {
        // Cards played on the attack can lend it abilities of their own.
        let lent = (attackEffects.filter { $0.value.kind == .fixed || ticked.contains($0.id) } + addedAttack).flatMap { effect in
            (effect.value.surges ?? []).enumerated().map {
                Surge(id: "\(effect.id)§\($0.offset)", ability: $0.element, card: effect.card)
            }
        }
        let printed = (attacker?.surges ?? []) + (weapon?.surges ?? []) + lent
        // With Overload each ability can be bought twice.
        guard modifiers(distance: nil).overload else { return printed }
        return printed + printed.map { Surge(id: $0.id + "×2", ability: $0.ability, card: $0.card) }
    }
    /// An optional ability is on once its card has been added to the attack.
    func isOn(_ surge: Surge) -> Bool {
        let waits = surge.ability.optional == true && !addedAttack.contains { $0.card == surge.card }
        return switched.contains(surge.id) == waits
    }
    func allows(_ surge: Surge, ranged: Bool) -> Bool {
        (surge.ability.hidden != true || attackConditions.contains(.hidden)) && surge.ability.melee != ranged
    }
    /// The ones the calculation can spend on this attack.
    func surges(ranged: Bool) -> [Surge] { offeredSurges.filter { isOn($0) && allows($0, ranged: ranged) } }

    mutating func clearAttack() {
        ticked.subtract((attackEffects + addedAttack).map(\.id))
        addedAttack = []
        attackConditions = []
        attackTokens = []
        switched = []
    }

    mutating func clearDefense() {
        ticked.subtract((defenseEffects + addedDefense).map(\.id))
        addedDefense = []
        defenseConditions = []
        defenseTokens = []
    }

    /// What the rules of the game add for conditions and Power tokens.
    private var rules: [CardEffect] {
        var found: [CardEffect] = []
        func add(_ side: CardEffect.Side, surge: Int? = nil, accuracy: Int? = nil, damage: Int? = nil,
                 block: Int? = nil, evade: Int? = nil, dice: [Die]? = nil) {
            found.append(CardEffect(side: side, kind: .fixed, name: "", damage: damage, surge: surge,
                                    accuracy: accuracy, block: block, evade: evade, dice: dice))
        }
        if attackConditions.contains(.focused) { add(.attack, dice: [.green]) }
        if attackConditions.contains(.hidden) { add(.attack, surge: 1) }
        if attackConditions.contains(.weakened) { add(.attack, surge: -1) }
        if defenseConditions.contains(.hidden) { add(.defense, accuracy: -2) }
        if defenseConditions.contains(.weakened) { add(.defense, evade: -1) }
        for token in attackTokens + defenseTokens {
            switch token {
            case .damage: add(.attack, damage: 1)
            case .surge: add(.attack, surge: 1)
            case .block: add(.defense, block: 1)
            case .evade: add(.defense, evade: 1)
            }
        }
        return found
    }

    /// What resolving this attack takes from the figures on the table: the Power tokens they spent,
    /// and the Focused and Hidden the attacker used up.
    var spends: Bool {
        if !spentCards().isEmpty { return true }
        let held = attacker?.playing == true
            && (attacker?.conditions.contains { attackConditions.contains($0) && $0 != .weakened } == true
                || attacker?.tokens.contains { attackTokens.contains($0) } == true)
        return held || defender?.playing == true && defender?.tokens.contains { defenseTokens.contains($0) } == true
    }

    /// The effects and surge abilities used that exhaust their card.
    func spentCards(surges: [Surge] = []) -> [(key: String, cardID: UUID)] {
        let effects = (attackEffects + defenseEffects).filter { $0.value.kind == .optional && ticked.contains($0.id) }
            + addedAttack + addedDefense
        return effects.filter { $0.value.exhausts == true }.map { ($0.id, $0.card) }
            + surges.filter { $0.ability.exhausts == true }.map { ($0.id, $0.card) }
    }

    /// Takes off what the attack used up and then, for a rolled attack, leaves what it did.
    mutating func resolve(in session: inout Session, aftermath: AttackAftermath = .init(),
                          surges: [Surge] = [], unlimitedTokens: Bool = false, health: (Enemy) -> Int = { _ in 0 }) {
        let usedUp = attackConditions.intersection([.focused, .hidden])
        let attackerID = attacker?.playing == true ? attacker?.id : nil
        let defenderID = defender?.playing == true ? defender?.id : nil
        func take<Holder: TokenHolder>(_ holder: inout Holder, _ tokens: [PowerToken], _ conditions: Set<PlayerCondition>) {
            tokens.forEach { holder.remove($0) }
            holder.conditions.removeAll { conditions.contains($0) }
        }
        func change(_ id: String?, _ tokens: [PowerToken], _ conditions: Set<PlayerCondition>) {
            guard let id else { return }
            if let at = session.players.firstIndex(where: { id.hasPrefix($0.id.uuidString) }) {
                take(&session.players[at], tokens, conditions)
            } else if let at = session.allies.firstIndex(where: { id.hasPrefix($0.id.uuidString) }) {
                take(&session.allies[at], tokens, conditions)
            } else if let at = session.enemies.firstIndex(where: { id.hasPrefix($0.id.uuidString) }) {
                take(&session.enemies[at], tokens, conditions)
            }
        }
        let used = spentCards(surges: surges)
        session.exhaust(used, by: [attackerID, defenderID].compactMap { $0 })
        // What an exhausted card gave cannot be used in the next attack.
        ticked.subtract(used.map(\.key))
        addedAttack.removeAll { $0.value.exhausts == true }
        addedDefense.removeAll { $0.value.exhausts == true }
        change(attackerID, attackTokens, usedUp)
        change(defenderID, defenseTokens, [])
        session.apply(aftermath, attacker: attackerID, defender: defenderID, unlimitedTokens: unlimitedTokens, health: health)
        // The figures of the duel show what they hold now.
        func refresh(_ figure: inout Fighter?) {
            guard let id = figure?.id, figure?.playing == true else { return }
            let holder: (any TokenHolder)? = session.players.first { id.hasPrefix($0.id.uuidString) }
                ?? (session.allies + session.enemies).first { id.hasPrefix($0.id.uuidString) }
            guard let holder else { return }
            figure?.conditions = holder.conditions
            figure?.tokens = holder.tokens
        }
        refresh(&attacker)
        refresh(&defender)
        attackConditions.subtract(usedUp)
        attackTokens = []
        defenseTokens = []
    }

    func modifiers(distance: Int?) -> CombatModifiers {
        let used = (attackEffects + defenseEffects).filter {
            $0.value.kind == .fixed || ($0.value.kind == .optional && ticked.contains($0.id))
        }
        // Whatever was added by hand is in use.
        return CombatModifiers((used + addedAttack + addedDefense).map(\.value) + rules, distance: distance)
    }
}

/// "+1 Block · −2 Accuracy", for one effect or for everything added to an attack.
func effectValues(_ modifiers: CombatModifiers) -> String {
    let numbers: [(Int, String)] = [
        (modifiers.damage, String(localized: "Damage (dice)")), (modifiers.surge, String(localized: "Surge")),
        (modifiers.accuracy, String(localized: "Accuracy")), (modifiers.pierce, String(localized: "Pierce")),
        (modifiers.block, String(localized: "Block")), (modifiers.evade, String(localized: "Evade")),
        (modifiers.dodge, String(localized: "Dodge")),
        (modifiers.blockPerEvade, String(localized: "Block per evade rolled")),
        (modifiers.blockIfNone, String(localized: "Block if none is rolled")),
    ]
    var parts = numbers.filter { $0.0 != 0 }.map { "\($0.0 > 0 ? "+" : "−")\(abs($0.0)) \($0.1)" }
    for die in modifiers.attackDice + modifiers.defenseDice {
        parts.append("+ " + String(localized: String.LocalizationValue(die.titleKey)))
    }
    let rerolls = modifiers.attackRerolls + modifiers.defenseRerolls
    if rerolls > 0 { parts.append(rerolls >= 3 ? String(localized: "Reroll any dice") : String(localized: "Reroll: \(rerolls)")) }
    if modifiers.blockToEvade > 0 { parts.append(String(localized: "Block → Evade")) }
    if modifiers.evadeToBlock > 0 { parts.append(String(localized: "Evade → Block")) }
    if modifiers.overload { parts.append(String(localized: "Surge abilities twice")) }
    if modifiers.noPierce { parts.append(String(localized: "Pierce has no effect")) }
    if modifiers.removeDefense > 0 { parts.append(String(localized: "Removes \(modifiers.removeDefense) defense die")) }
    return parts.joined(separator: " · ")
}

/// A surge ability as the cards print it: the bolts it costs, then what they buy.
struct SurgeChip: View {
    let ability: SurgeAbility
    var on = true

    private var words: [String] {
        var parts: [String] = []
        if let pierce = ability.pierce { parts.append("\(String(localized: "Pierce")) \(pierce)") }
        if let accuracy = ability.accuracy { parts.append("\(accuracy > 0 ? "+" : "−")\(abs(accuracy)) \(String(localized: "Accuracy"))") }
        if let dodge = ability.dodge { parts.append("−\(abs(dodge)) \(String(localized: "Dodge"))") }
        if let text = String(localized: "effects.language") == "es" ? ability.es : ability.en { parts.append(text) }
        return parts
    }

    var body: some View {
        HStack(spacing: 5) {
            HStack(spacing: 0) { ForEach(0..<ability.cost, id: \.self) { _ in Image(systemName: "bolt.fill") } }
                .foregroundStyle(.yellow)
            Text(verbatim: ":")
            if let damage = ability.damage {
                Text(verbatim: "+\(damage)")
                Image(systemName: "burst.fill").foregroundStyle(.red)
            }
            if !words.isEmpty { Text(verbatim: words.joined(separator: ", ")) }
        }
        .font(Theme.body.bold())
        .padding(.horizontal, 10).padding(.vertical, 6)
        .background(.black.opacity(0.45), in: .capsule)
        .overlay(Capsule().stroke(on ? Theme.accent : .white.opacity(0.15), lineWidth: 1.5))
        .opacity(on ? 1 : 0.45)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: spoken))
    }

    private var spoken: String {
        let damage = ability.damage.map { ["+\($0) \(String(localized: "Damage (dice)"))"] } ?? []
        return "\(ability.cost) \(String(localized: "Surge")): " + (damage + words).joined(separator: ", ")
    }
}

/// One side of the duel: who, with what, and everything it adds.
struct DuelView: View {
    @Binding var duel: Duel
    @Binding var counts: [Die: Int]
    @Binding var ranged: Bool
    let distance: Int
    let roster: [HeroKit]
    let index: CardIndex
    /// The roller resolves from its result, with the damage; the calculator only spends.
    var resolves = true

    @Environment(Store.self) private var store
    @State private var enlarged: Picture?
    @AppStorage(PowerToken.houseRulesKey) private var houseRules = false

    private struct Picture: Identifiable { let id: UUID }

    var body: some View {
        let attackers = store.fighters(.attack, index: index)
        if !attackers.isEmpty {
            HStack(alignment: .top, spacing: 14) {
                attackSide(attackers)
                defenseSide
            }
            .onChange(of: houseRules, initial: true) {
                guard !houseRules else { return }
                duel.attackTokens = Array(duel.attackTokens.prefix(1))
                duel.defenseTokens = Array(duel.defenseTokens.prefix(1))
            }
            .sheet(item: $enlarged) { picture in
                VStack(spacing: 12) {
                    if let image = store.image(for: picture.id) {
                        Image(nsImage: image).resizable().scaledToFit()
                    }
                    Button("Done") { enlarged = nil }.keyboardShortcut(.cancelAction)
                }
                .padding()
                .frame(width: 560, height: 640)
            }
            if resolves, duel.spends {
                @Bindable var store = store
                Button { duel.resolve(in: &store.db.session) } label: { Label("Resolve attack", systemImage: "checkmark.circle") }
                    .help("Takes the Power tokens spent, and the attacker's Focused and Hidden, off the figures on the table.")
            }
            Text("Fixed effects apply on their own, and surges are spent on the best abilities switched on. Rerolls of the chosen cards count in the calculator; in the roller, click a die.")
                .font(Theme.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func attackSide(_ attackers: [Fighter]) -> some View {
        panel("Attacker") {
            FighterPicker(title: "Attacker", fighters: attackers, chosen: duel.attacker) { choose(attacker: $0) }
            // A figure in the box attacks with its own card; a hero needs a weapon.
            if duel.attacker == nil || duel.attacker?.player != nil {
                FighterPicker(title: "Weapon", fighters: store.weapons(of: duel.attacker, roster: roster),
                              chosen: duel.weapon) { choose(weapon: $0) }
            }
            pictures([duel.attacker?.card, duel.weapon?.card])
            effectList(duel.attackEffects, added: $duel.addedAttack, shown: [duel.attacker?.card, duel.weapon?.card])
            surgeList
            if duel.attacker?.conditions.contains(.stunned) == true {
                HStack(spacing: 8) {
                    TokenImage(name: PlayerCondition.stunned.rawValue, symbol: PlayerCondition.stunned.symbol,
                               color: PlayerCondition.stunned.color, size: 44)
                    Text("A stunned figure cannot attack.").font(Theme.caption).foregroundStyle(.orange)
                }
            }
            conditionToggles($duel.attackConditions, [.focused, .hidden, .weakened])
            token($duel.attackTokens, [.damage, .surge], held: duel.attacker?.tokens ?? [])
            let bonuses = store.otherEffects(.attack, for: duel.attacker, index: index)
            if !bonuses.isEmpty {
                EffectAdder(title: "Add another attack bonus…", effects: bonuses) { duel.addedAttack.append($0) }
            }
        }
    }

    private var defenseSide: some View {
        panel("Defender") {
            FighterPicker(title: "Defender", fighters: store.fighters(.defense, index: index), chosen: duel.defender) {
                choose(defender: $0)
            }
            pictures([duel.defender?.card])
            if duel.defender != nil {
                Text("Defenses used").font(Theme.caption).foregroundStyle(.secondary)
            }
            effectList(duel.defenseEffects, added: $duel.addedDefense, shown: [duel.defender?.card])
            if duel.defender != nil, duel.defenseEffects.isEmpty, duel.addedDefense.isEmpty {
                Text("Only the printed dice.").font(Theme.caption)
            }
            conditionToggles($duel.defenseConditions, [.hidden, .weakened])
            token($duel.defenseTokens, [.block, .evade], held: duel.defender?.tokens ?? [])
            let defenses = store.otherEffects(.defense, for: duel.defender, index: index)
            if !defenses.isEmpty {
                EffectAdder(title: "Add another defense…", effects: defenses) { duel.addedDefense.append($0) }
            }
        }
    }

    /// Every surge ability of the chosen cards: click one to leave it out, click again to bring it back.
    @ViewBuilder private var surgeList: some View {
        let offered = duel.offeredSurges
        if !offered.isEmpty {
            Text("Surge abilities").font(Theme.caption).foregroundStyle(.secondary)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), alignment: .leading)], alignment: .leading, spacing: 8) {
                ForEach(offered) { surge in
                    let on = duel.isOn(surge)
                    let usable = duel.allows(surge, ranged: ranged)
                    let source = shownName(store.card(surge.card)?.name ?? "")
                    Button {
                        duel.switched.formSymmetricDifference([surge.id])
                    } label: { SurgeChip(ability: surge.ability, on: on && usable) }
                    .buttonStyle(.plain)
                    .help(usable ? source : source + " — " + String(localized: "Does not apply to this attack"))
                    .accessibilityAddTraits(on && usable ? .isSelected : [])
                }
            }
        }
    }

    /// The chosen cards, large.
    @ViewBuilder private func pictures(_ chosen: [UUID?]) -> some View {
        ForEach(chosen.compactMap { $0 }, id: \.self) { picture($0, height: 250) }
    }

    @ViewBuilder private func picture(_ id: UUID, height: CGFloat) -> some View {
        if let image = store.image(for: id) {
            let name = shownName(store.card(id)?.name ?? "")
            Button { enlarged = Picture(id: id) } label: {
                Image(nsImage: image).resizable().scaledToFit()
                    .clipShape(.rect(cornerRadius: 8))
                    .frame(maxWidth: .infinity, maxHeight: height)
            }
            .buttonStyle(.plain)
            .help("Enlarge")
            .accessibilityLabel(Text(verbatim: name))
        }
    }

    private func panel(_ title: LocalizedStringKey, @ViewBuilder _ content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).sectionTitle()
            content()
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.black.opacity(0.3), in: .rect(cornerRadius: 12))
    }

    private func choose(attacker fighter: Fighter) {
        duel.clearAttack()
        duel.attacker = fighter
        duel.weapon = nil
        duel.attackConditions = Set(fighter.conditions).intersection([.focused, .hidden, .weakened])
        if fighter.player == nil {
            arm(fighter)
        } else if let first = store.weapons(of: fighter, roster: roster).first(where: \.playing) {
            duel.weapon = first
            arm(first)
        }
    }

    private func choose(weapon: Fighter) {
        duel.ticked.subtract((duel.weapon?.effects ?? []).map(\.id))
        duel.weapon = weapon
        arm(weapon)
    }

    private func choose(defender fighter: Fighter) {
        duel.clearDefense()
        duel.defender = fighter
        duel.defenseConditions = Set(fighter.conditions).intersection([.hidden, .weakened])
        place(fighter.dice, on: Die.defense)
    }

    private func arm(_ fighter: Fighter) {
        place(fighter.dice, on: Die.attack)
        ranged = !fighter.melee
    }

    private func place(_ dice: [Die], on side: [Die]) {
        for die in side { counts[die] = dice.filter { $0 == die }.count }
    }

    /// One row for each effect. A card that is not already on show comes with its picture: clicking it
    /// uses it or takes it back, and the glass enlarges it.
    @ViewBuilder private func effectList(_ effects: [Effect], added: Binding<[Effect]>, shown: [UUID?]) -> some View {
        let shown = Set(shown.compactMap { $0 })
        ForEach(effects) { effect in
            let picture = shown.contains(effect.card) ? nil : effect.card
            switch effect.value.kind {
            case .fixed:
                row(effect, picture: picture) {
                    Image(systemName: "checkmark.seal.fill").foregroundStyle(Theme.accent).help("Always applies")
                }
            case .note:
                row(effect, picture: picture) {
                    Image(systemName: "info.circle").foregroundStyle(.secondary).help("Reminder: not calculated")
                }
            default:
                let used = duel.ticked.contains(effect.id)
                Button {
                    if used { duel.ticked.remove(effect.id) } else { duel.ticked.insert(effect.id) }
                } label: {
                    row(effect, picture: picture, used: used) {
                        Image(systemName: used ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(used ? Theme.accent : .secondary)
                    }
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(used ? .isSelected : [])
            }
        }
        ForEach(added.wrappedValue) { effect in
            HStack(alignment: .top, spacing: 6) {
                row(effect, picture: shown.contains(effect.card) ? nil : effect.card, used: true) {
                    Image(systemName: "plus.circle.fill").foregroundStyle(Theme.accent)
                }
                Button { added.wrappedValue.removeAll { $0.id == effect.id } } label: { Image(systemName: "xmark") }
                    .buttonStyle(.plain)
                    .help("Remove")
                    .accessibilityLabel("Remove")
            }
        }
    }

    private func row(_ effect: Effect, picture: UUID?, used: Bool = true,
                     @ViewBuilder mark: () -> some View) -> some View {
        HStack(alignment: .top, spacing: 8) {
            if let picture, let image = store.image(for: picture) {
                Image(nsImage: image).resizable().scaledToFit()
                    .frame(width: 84, height: 100)
                    .saturation(used ? 1 : 0.2)
                    .opacity(used ? 1 : 0.65)
                    .overlay(alignment: .bottomTrailing) {
                        Button { enlarged = Picture(id: picture) } label: {
                            Image(systemName: "plus.magnifyingglass").font(.system(size: 14))
                                .padding(4).background(.black.opacity(0.75), in: .circle)
                        }
                        .buttonStyle(.plain)
                        .help("Enlarge")
                        .accessibilityLabel("Enlarge")
                    }
            }
            mark()
            words(effect)
            Spacer(minLength: 0)
        }
    }

    private func words(_ effect: Effect) -> some View {
        let value = effectValues(CombatModifiers([effect.value], distance: effect.value.minDistance
                                                   ?? (effect.value.meleeOnly == true ? nil : distance)))
        let now = effect.value.applies(distance: ranged ? distance : nil)
        return VStack(alignment: .leading, spacing: 1) {
            Text(verbatim: value.isEmpty ? effect.title : "\(effect.title): \(value)").font(Theme.body)
            if !effect.detail.isEmpty { Text(verbatim: effect.detail).font(Theme.caption).foregroundStyle(.secondary) }
            if !now { Text("Does not apply to this attack").font(Theme.caption).foregroundStyle(.orange) }
        }
        .fixedSize(horizontal: false, vertical: true)
        .opacity(now ? 1 : 0.55)
    }

    /// The conditions as their tokens: click one to put it on the figure, click again to take it off.
    private func conditionToggles(_ chosen: Binding<Set<PlayerCondition>>, _ offered: [PlayerCondition]) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Conditions").font(Theme.caption).foregroundStyle(.secondary)
            HStack(alignment: .top, spacing: 14) {
                ForEach(offered) { condition in
                    let on = chosen.wrappedValue.contains(condition)
                    choice(condition.rawValue, condition.symbol, condition.color, condition.title,
                           on: on, dimmed: !on) {
                        if on { chosen.wrappedValue.remove(condition) } else { chosen.wrappedValue.insert(condition) }
                    }
                }
            }
        }
    }

    private func choice(_ name: String, _ symbol: String, _ color: Color, _ title: String, on: Bool, dimmed: Bool,
                        note: LocalizedStringKey? = nil, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 3) {
                TokenImage(name: name, symbol: symbol, color: color, size: 52)
                    .padding(4)
                    .overlay(Circle().stroke(on ? Theme.accent : .clear, lineWidth: 3))
                    .opacity(dimmed ? 0.4 : 1)
                Text(verbatim: title).font(Theme.caption)
                if let note { Text(note).font(Theme.caption).foregroundStyle(Theme.accent) }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: title))
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    /// A figure spends at most one Power token in each attack: click it to use it, click again to take it back.
    /// With house rules every click spends one more, and the minus takes one back.
    private func token(_ chosen: Binding<[PowerToken]>, _ offered: [PowerToken], held: [PowerToken]) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Power token").font(Theme.caption).foregroundStyle(.secondary)
            if houseRules {
                Label("House rules: no token limit", systemImage: "house.fill")
                    .font(Theme.caption).foregroundStyle(.orange)
            }
            HStack(alignment: .top, spacing: 14) {
                ForEach(offered) { token in
                    let spent = chosen.wrappedValue.filter { $0 == token }.count
                    let count = held.filter { $0 == token }.count
                    choice("power-" + token.rawValue, token.symbol, .gray, token.title,
                           on: spent > 0, dimmed: !houseRules && spent == 0 && !chosen.wrappedValue.isEmpty,
                           note: count > 0 ? "On the table: \(count)" : nil) {
                        if houseRules { chosen.wrappedValue.append(token) }
                        else { chosen.wrappedValue = spent > 0 ? [] : [token] }
                    }
                    .overlay(alignment: .topTrailing) {
                        if houseRules && spent > 0 {
                            Button {
                                if let index = chosen.wrappedValue.firstIndex(of: token) { chosen.wrappedValue.remove(at: index) }
                            } label: {
                                Label("\(spent)", systemImage: "minus.circle.fill")
                                    .font(.system(size: 15, weight: .bold))
                                    .padding(.horizontal, 5).padding(.vertical, 2)
                                    .background(Theme.danger, in: .capsule)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Remove")
                        }
                    }
                }
            }
        }
    }
}

/// A button that opens a searchable list of effects to add by hand.
private struct EffectAdder: View {
    let title: LocalizedStringKey
    let effects: [Effect]
    let add: (Effect) -> Void

    @Environment(Store.self) private var store
    @State private var open = false
    @State private var search = ""

    private var found: [Effect] {
        search.isEmpty ? effects : effects.filter { $0.title.localizedStandardContains(search) }
    }

    var body: some View {
        Button { open = true } label: { Label(title, systemImage: "plus") }
            .popover(isPresented: $open, arrowEdge: .bottom) {
                VStack(spacing: 8) {
                    TextField("Search", text: $search).textFieldStyle(.roundedBorder)
                    if found.isEmpty {
                        Text("Nothing found").font(Theme.body).foregroundStyle(.secondary).frame(maxHeight: .infinity)
                    } else {
                        List(found) { effect in
                            Button {
                                add(effect)
                                search = ""
                                open = false
                            } label: {
                                HStack(spacing: 10) {
                                    if let image = store.image(for: effect.card) {
                                        Image(nsImage: image).resizable().scaledToFit().frame(width: 72, height: 96)
                                    }
                                    VStack(alignment: .leading, spacing: 1) {
                                    Text(verbatim: effect.title).lettered()
                                    let value = effectValues(CombatModifiers([effect.value], distance: effect.value.minDistance))
                                    Text(verbatim: [value, effect.detail].filter { !$0.isEmpty }.joined(separator: " — "))
                                        .font(Theme.caption).foregroundStyle(.secondary)
                                    }
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .contentShape(.rect)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(10)
                .frame(width: 420, height: 480)
            }
    }
}
