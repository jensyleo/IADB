//
//  DiceView.swift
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

extension Die {
    var titleKey: String {
        switch self {
        case .blue: "Blue die"
        case .green: "Green die"
        case .yellow: "Yellow die"
        case .red: "Red die"
        case .black: "Black die"
        case .white: "White die"
        }
    }

    var title: LocalizedStringKey {
        switch self {
        case .blue: "Blue die"
        case .green: "Green die"
        case .yellow: "Yellow die"
        case .red: "Red die"
        case .black: "Black die"
        case .white: "White die"
        }
    }

    var color: Color {
        switch self {
        case .blue: Color(red: 0.1, green: 0.35, blue: 0.75)
        case .green: Color(red: 0.08, green: 0.62, blue: 0.2)
        case .yellow: Color(red: 0.95, green: 0.78, blue: 0.15)
        case .red: Color(red: 0.8, green: 0.1, blue: 0.1)
        case .black: Color(white: 0.08)
        case .white: Color(white: 0.9)
        }
    }

    var ink: Color { self == .yellow || self == .white ? .black : .white }
}

/// One face: the user's picture from "components/dice" in the library, or one drawn with the app's own symbols.
private struct FaceView: View {
    let die: Die
    /// Position among the six faces of the die.
    let index: Int
    var size: CGFloat = 58

    @Environment(Store.self) private var store
    private var face: DiceFace { die.faces[index] }

    var body: some View {
        Group {
            if let picture = store.diceFace(die, index) {
                Image(nsImage: picture).resizable().interpolation(.high)
            } else {
                drawn
            }
        }
        .frame(width: size, height: size)
        .clipShape(.rect(cornerRadius: 10))
        // Light on the upper edge and shade on the lower one, as on a rounded die.
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(
            LinearGradient(colors: [.white.opacity(0.7), .clear, .black.opacity(0.6)], startPoint: .topLeading, endPoint: .bottomTrailing),
            lineWidth: 2.5))
        .shadow(color: .black.opacity(0.7), radius: 3, x: 2, y: 3)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: words))
    }

    private var drawn: some View {
        VStack(spacing: 2) {
            symbols("burst.fill", face.damage)
            symbols("bolt.fill", face.surge)
            symbols("shield.fill", face.block)
            symbols("arrow.triangle.2.circlepath", face.evade)
            symbols("xmark.circle.fill", face.dodge ? 1 : 0)
            if face.accuracy > 0 { Text(verbatim: "\(face.accuracy)").font(Theme.text(14, bold: true)) }
        }
        .font(Theme.text(11, bold: true))
        .foregroundStyle(die.ink)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(die.color)
    }

    @ViewBuilder private func symbols(_ name: String, _ count: Int) -> some View {
        if count > 0 {
            HStack(spacing: 1) { ForEach(0..<count, id: \.self) { _ in Image(systemName: name) } }
        }
    }

    private var words: String {
        let parts = [(face.damage, String(localized: "Damage (dice)")), (face.surge, String(localized: "Surge")),
                     (face.accuracy, String(localized: "Accuracy")), (face.block, String(localized: "Block")),
                     (face.evade, String(localized: "Evade")), (face.dodge ? 1 : 0, String(localized: "Dodge"))]
        return parts.filter { $0.0 > 0 }.map { "\($0.1) \($0.0)" }.joined(separator: ", ")
    }
}

/// The die as a solid: three of its faces seen from a corner.
struct CubeView: View {
    let die: Die
    var size: CGFloat = 46

    var body: some View {
        let (w, h, s) = (size * 0.866, size * 0.5, size)
        ZStack(alignment: .topLeading) {
            Path { path in
                path.addLines([CGPoint(x: w, y: 0), CGPoint(x: 2 * w, y: h), CGPoint(x: 2 * w, y: h + s),
                               CGPoint(x: w, y: 2 * s), CGPoint(x: 0, y: h + s), CGPoint(x: 0, y: h)])
                path.closeSubpath()
            }
            .fill(die.color)
            side(5, shade: 0, origin: CGPoint(x: 0, y: h), across: CGVector(dx: w, dy: -h), down: CGVector(dx: w, dy: h))
            side(2, shade: 0.2, origin: CGPoint(x: 0, y: h), across: CGVector(dx: w, dy: h), down: CGVector(dx: 0, dy: s))
            side(3, shade: 0.38, origin: CGPoint(x: w, y: s), across: CGVector(dx: w, dy: -h), down: CGVector(dx: 0, dy: s))
        }
        .frame(width: 2 * w, height: 2 * s, alignment: .topLeading)
        .shadow(color: .black.opacity(0.7), radius: 4, x: 2, y: 4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(die.title))
    }

    /// Lays a flat face on one side of the cube.
    private func side(_ index: Int, shade: Double, origin: CGPoint, across: CGVector, down: CGVector) -> some View {
        FlatFace(die: die, index: index, size: size)
            .overlay(Color.black.opacity(shade))
            .clipShape(.rect(cornerRadius: size * 0.14))
            .overlay(RoundedRectangle(cornerRadius: size * 0.14).strokeBorder(.white.opacity(0.35), lineWidth: 1))
            .transformEffect(CGAffineTransform(a: across.dx / size, b: across.dy / size, c: down.dx / size, d: down.dy / size,
                                               tx: origin.x, ty: origin.y))
    }
}

private struct FlatFace: View {
    let die: Die
    let index: Int
    let size: CGFloat

    @Environment(Store.self) private var store

    var body: some View {
        Group {
            if let picture = store.diceFace(die, index) {
                Image(nsImage: picture).resizable().interpolation(.high)
            } else {
                die.color
            }
        }
        .frame(width: size, height: size)
    }
}

func percent(_ value: Double) -> String { value.formatted(.percent.precision(.fractionLength(0))) }
func average(_ value: Double) -> String { value.formatted(.number.precision(.fractionLength(1))) }

/// Odds of an attack, every pair and trio of attack dice, and the faces of the six dice.
struct DiceView: View {
    @Environment(Store.self) private var store
    @AppStorage("dicePage") private var page = "calculator"
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var counts: [Die: Int] = [.blue: 1, .green: 1, .black: 1]
    @State private var ranged = true
    @State private var distance = 3
    @State private var pierce = 0
    @State private var surgeDamage = 0
    @State private var attackRerolls = 0
    @State private var defenseRerolls = 0
    @State private var duel = Duel()
    /// The attack kept to set the current one against.
    @State private var saved: ComparedAttack?
    @State private var roster: [HeroKit] = []
    @State private var index = CardIndex(cards: [], catalog: [])

    @State private var comboSize = 2
    @State private var guards: [Die: Int] = [.black: 1]
    @State private var order = "damage"
    @State private var reference: PDFRecord?

    /// The dice on the table and the face each one shows.
    @State private var thrown: [Thrown] = []
    @State private var rolling: Task<Void, Never>?

    var body: some View {
        VStack(spacing: 10) {
            Segments(title: "Page", selection: $page,
                     options: [("roller", "Roller"), ("calculator", "Calculator"), ("combinations", "Combinations"), ("faces", "Faces and Analysis")])
            ScrollView {
                Group {
                    switch page {
                    case "roller": roller
                    case "combinations": combinations
                    case "faces": faces
                    default: calculator
                    }
                }
                .frame(maxWidth: 760, alignment: .leading)
                .frame(maxWidth: .infinity)
                .padding(8)
            }
        }
        .padding()
        .onAppear {
            index = store.cardIndex
            roster = HeroKit.roster(cards: store.db.cards, catalog: store.catalog.entries, index: index)
        }
        .sheet(item: $reference) { record in
            VStack(spacing: 0) {
                PDFReader(url: store.pdfURL(record))
                Button("Done") { reference = nil }.keyboardShortcut(.cancelAction).padding(8)
            }
            .frame(width: 900, height: 620)
        }
    }

    // MARK: Roller

    private struct Thrown: Identifiable {
        let id: Int
        let die: Die
        var face = 0
    }

    /// Throws every die, or only one of those on the table. The faces tumble for a moment before they stop.
    private func roll(_ one: Int? = nil) {
        Audio.shared.play(.dice, in: store.root)
        rolling?.cancel()
        if one == nil { thrown = (attackDice + defenseDice).enumerated().map { Thrown(id: $0.offset, die: $0.element) } }
        let moving = thrown.indices.filter { one == nil || thrown[$0].id == one }
        func tumble() { for index in moving where index < thrown.count { thrown[index].face = Int.random(in: 0..<6) } }
        tumble()
        guard !reduceMotion else { rolling = nil; return }
        rolling = Task {
            for _ in 0..<9 {
                try? await Task.sleep(for: .milliseconds(70))
                if Task.isCancelled { return }
                tumble()
            }
            rolling = nil
        }
    }

    private var roller: some View {
        let attack = thrown.filter { Die.attack.contains($0.die) }
        let defense = thrown.filter { Die.defense.contains($0.die) }
        func total(_ dice: [Thrown]) -> DiceFace { dice.reduce(DiceFace()) { $0 + $1.die.faces[$1.face] } }
        let outcome = AttackOutcome(attack: total(attack), defense: total(defense), distance: ranged ? distance : nil,
                                    pierce: pierce, modifiers: modifiers, abilities: duel.surges(ranged: ranged).map(\.ability))
        let surges = duel.surges(ranged: ranged)
        return VStack(alignment: .leading, spacing: 14) {
            duelView
            diceCards
            added
            Text("Conditions of the Attack").sectionTitle()
            conditions(surgeAbility: false)
            HStack(spacing: 12) {
                Button { roll() } label: {
                    Label("Roll Dice", systemImage: "die.face.5").font(Theme.display(19))
                        .foregroundStyle(.black)
                        .padding(.horizontal, 26).padding(.vertical, 11)
                        .background(Theme.accent, in: .capsule)
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.defaultAction)
                .disabled((attackDice + defenseDice).isEmpty)
                .opacity((attackDice + defenseDice).isEmpty ? 0.4 : 1)
                Button("Clear the Table") { rolling?.cancel(); rolling = nil; thrown = [] }.disabled(thrown.isEmpty)
            }
            if thrown.isEmpty {
                Text("Choose the dice and press Roll Dice.").font(Theme.body).foregroundStyle(.secondary)
            } else {
                HStack(alignment: .top, spacing: 30) {
                    side("Attack", attack)
                    if !defense.isEmpty { side("Defense", defense) }
                }
                Text("Click a die to roll it again.").font(Theme.caption).foregroundStyle(.secondary)
                if rolling == nil, !attack.isEmpty {
                    Text("Result").sectionTitle()
                    HStack(spacing: 12) {
                        if outcome.hits {
                            figure("Damage to the target", "\(outcome.damage)")
                            figure("Surges left to spend", "\(outcome.surge)")
                        } else {
                            figure(total(defense).dodge ? "The defender dodged" : "Not enough accuracy", String(localized: "Miss"))
                        }
                        figure("Accuracy rolled", "\(total(attack).accuracy + modifiers.accuracy)")
                    }
                    if !outcome.spent.isEmpty {
                        Text("Spend your surges on").font(Theme.body)
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), alignment: .leading)], alignment: .leading, spacing: 8) {
                            ForEach(outcome.spent, id: \.self) { SurgeChip(ability: surges[$0].ability) }
                        }
                    }
                    if outcome.hits, outcome.surge > 0, duel.attacker?.player != nil {
                        Text("A hero can also spend 1 surge to recover 1 strain.").font(Theme.caption).foregroundStyle(.secondary)
                    }
                    resolution(AttackAftermath(outcome, abilities: surges.map(\.ability), hero: duel.attacker?.player != nil,
                                               bleeding: duel.attacker?.playing == true
                                                   && duel.attacker?.conditions.contains(.bleeding) == true),
                               spent: outcome.spent.map { surges[$0] })
                }
            }
        }
    }

    /// What the throw leaves on the figures of the table, and the button that puts it there.
    @ViewBuilder private func resolution(_ aftermath: AttackAftermath, spent: [Surge]) -> some View {
        let lines = changes(aftermath, spent: spent)
        if !lines.isEmpty || duel.spends {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(lines, id: \.self) { Text(verbatim: $0).font(Theme.body) }
                Button {
                    // Worked on a copy: looking up a figure's health reads the library meanwhile.
                    var session = store.db.session
                    duel.resolve(in: &session, aftermath: aftermath, surges: spent,
                                 unlimitedTokens: UserDefaults.standard.bool(forKey: PowerToken.houseRulesKey),
                                 health: { fullHealth($0) })
                    store.db.session = session
                    // The throw is used up, so it cannot be applied twice.
                    thrown = []
                } label: { Label("Resolve attack", systemImage: "checkmark.circle") }
                    .buttonStyle(NeonButtonStyle())
                    .help("Applies the damage and conditions, and takes what was spent off the figures on the table.")
            }
        }
    }

    private func fullHealth(_ figure: Enemy) -> Int {
        figure.cardID.flatMap(store.card)?.catalogID.flatMap { id in
            store.catalog.entries.first { $0.id == id }?.health
        } ?? 0
    }

    /// One line for each figure on the table that the attack changes.
    private func changes(_ aftermath: AttackAftermath, spent: [Surge]) -> [String] {
        var lines: [String] = []
        if let defender = duel.defender, defender.playing, aftermath.damage > 0 {
            var parts = [String(localized: "\(aftermath.damage) damage")]
            parts += aftermath.inflicted.map(\.title)
            if let player = store.db.session.players.first(where: { $0.id.uuidString == defender.id }), !player.isWounded,
               player.limits.health > 0, player.wounds + aftermath.damage >= player.limits.health {
                parts.append(String(localized: "becomes wounded"))
            }
            lines.append("\(defender.name): \(parts.joined(separator: ", "))")
        }
        if let attacker = duel.attacker, attacker.playing {
            var parts: [String] = []
            if aftermath.healed > 0 { parts.append(String(localized: "recovers \(aftermath.healed) damage")) }
            if aftermath.rested > 0 { parts.append(String(localized: "recovers \(aftermath.rested) strain")) }
            parts += aftermath.gained.map(\.title) + aftermath.tokens.map(\.title)
            if aftermath.bled > 0 {
                parts.append(attacker.player == nil ? String(localized: "bleeds: \(aftermath.bled) damage")
                                                    : String(localized: "bleeds: \(aftermath.bled) strain"))
            }
            if !parts.isEmpty { lines.append("\(attacker.name): \(parts.joined(separator: ", "))") }
        }
        let names = duel.spentCards(surges: spent).compactMap { store.card($0.cardID)?.name }
        if !names.isEmpty {
            lines.append(String(localized: "Exhausted: \(Set(names).sorted().map(shownName).joined(separator: ", "))"))
        }
        return lines
    }

    private func side(_ title: LocalizedStringKey, _ dice: [Thrown]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).sectionTitle()
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(72), spacing: 12), count: min(4, max(1, dice.count))), spacing: 12) {
                ForEach(dice) { item in
                    Button { roll(item.id) } label: { FaceView(die: item.die, index: item.face, size: 72) }.buttonStyle(.plain)
                }
            }
            .fixedSize()
        }
    }

    // MARK: Calculator

    private func pool(_ dice: [Die]) -> [Die] { dice.flatMap { Array(repeating: $0, count: counts[$0] ?? 0) } }

    private func limit(_ die: Die) -> Int { Die.defense.contains(die) ? 2 : 3 }

    /// A die to choose: click it to add one, or use the buttons under it.
    private func card(_ die: Die, in counts: Binding<[Die: Int]>) -> some View {
        let count = counts.wrappedValue[die] ?? 0
        func change(_ step: Int) { counts.wrappedValue[die] = min(limit(die), max(0, count + step)) }
        return VStack(spacing: 8) {
            Button { change(1) } label: { CubeView(die: die, size: 40).opacity(count > 0 ? 1 : 0.45) }
                .buttonStyle(.plain)
                .disabled(count >= limit(die))
            Text(die.title).font(Theme.caption)
            HStack(spacing: 8) {
                round("minus.circle.fill", "Remove one", off: count == 0) { change(-1) }
                Text(verbatim: "\(count)").font(Theme.display(20)).monospacedDigit()
                    .foregroundStyle(count > 0 ? Theme.accent : .secondary)
                round("plus.circle.fill", "Add one", off: count >= limit(die)) { change(1) }
            }
        }
        .frame(width: 102)
        .padding(.vertical, 10)
        .background(.black.opacity(0.35), in: .rect(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(count > 0 ? Theme.accent.opacity(0.8) : .white.opacity(0.08), lineWidth: 1.5))
    }

    private func round(_ symbol: String, _ title: LocalizedStringKey, off: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) { Image(systemName: symbol).font(.system(size: 19)) }
            .buttonStyle(.plain)
            .disabled(off)
            .opacity(off ? 0.3 : 1)
            .accessibilityLabel(Text(title))
            .help(title)
    }

    private func setting(_ title: LocalizedStringKey, _ value: Binding<Int>, _ range: ClosedRange<Int>) -> some View {
        VStack(spacing: 6) {
            Text(title).font(Theme.caption).multilineTextAlignment(.center)
            HStack(spacing: 10) {
                round("minus.circle.fill", "Remove one", off: value.wrappedValue <= range.lowerBound) { value.wrappedValue -= 1 }
                Text(verbatim: "\(value.wrappedValue)").font(Theme.display(20)).monospacedDigit().foregroundStyle(Theme.accent)
                round("plus.circle.fill", "Add one", off: value.wrappedValue >= range.upperBound) { value.wrappedValue += 1 }
            }
        }
        .frame(maxWidth: .infinity)
    }

    /// What cards, conditions and tokens add to the attack on the table.
    private var modifiers: CombatModifiers { duel.modifiers(distance: ranged ? distance : nil) }
    private var attackDice: [Die] { pool(Die.attack) + modifiers.attackDice }
    private var defenseDice: [Die] { modifiers.defense(pool(Die.defense)) }

    private var duelView: some View {
        DuelView(duel: $duel, counts: $counts, ranged: $ranged, distance: distance, roster: roster, index: index,
                 resolves: page != "roller")
    }

    @ViewBuilder private var added: some View {
        let words = effectValues(modifiers)
        if !words.isEmpty {
            Text("Added to the dice: \(words)").font(Theme.body).foregroundStyle(Theme.accent)
        }
    }

    private var diceCards: some View {
        HStack(alignment: .top, spacing: 24) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Attack").sectionTitle()
                HStack(spacing: 8) { ForEach(Die.attack, id: \.self) { card($0, in: $counts) } }
            }
            Spacer(minLength: 0)
            VStack(alignment: .leading, spacing: 8) {
                Text("Defense").sectionTitle()
                HStack(spacing: 8) { ForEach(Die.defense, id: \.self) { card($0, in: $counts) } }
            }
        }
    }

    private func conditions(surgeAbility: Bool) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Segments(title: "Attack", selection: $ranged, options: [(true, "Ranged"), (false, "Melee")])
                .frame(maxWidth: .infinity)
            if ranged { setting("Spaces to the target", $distance, 1...10) }
            setting("Pierce", $pierce, 0...5)
            if surgeAbility { setting("Damage from one surge ability", $surgeDamage, 0...3) }
        }
        .padding(10)
        .background(.black.opacity(0.35), in: .rect(cornerRadius: 10))
    }

    private var calculator: some View {
        let attack = attackDice
        let odds = AttackOdds(attack: attack, defense: defenseDice, attackRerolls: min(3, attackRerolls + modifiers.attackRerolls),
                              defenseRerolls: min(2, defenseRerolls + modifiers.defenseRerolls), distance: ranged ? distance : nil,
                              pierce: pierce, surgeDamage: duel.offeredSurges.isEmpty ? surgeDamage : 0, modifiers: modifiers,
                              abilities: duel.surges(ranged: ranged).map(\.ability))
        let surges = duel.surges(ranged: ranged)
        let current = ComparedAttack(cards: [duel.attacker?.card, duel.weapon?.card, duel.defender?.card].compactMap { $0 },
                                     attack: attack, defense: defenseDice, distance: ranged ? distance : nil, odds: odds)
        return VStack(alignment: .leading, spacing: 14) {
            duelView
            diceCards
            added
            Text("Conditions of the Attack").sectionTitle()
            conditions(surgeAbility: duel.offeredSurges.isEmpty)
            HStack(alignment: .top, spacing: 12) {
                setting("Extra attack rerolls", $attackRerolls, 0...3)
                setting("Extra defense rerolls", $defenseRerolls, 0...2)
            }
            .padding(10)
            .background(.black.opacity(0.35), in: .rect(cornerRadius: 10))
            Text("Result").sectionTitle()
            HStack(spacing: 10) {
                if saved == nil {
                    Button { saved = current } label: { Label("Compare with another attack", systemImage: "rectangle.split.2x1") }
                        .disabled(attack.isEmpty)
                } else {
                    Button("Save the current one instead") { saved = current }.disabled(attack.isEmpty)
                    Button("Stop comparing") { saved = nil }
                }
            }
            if let saved {
                Text("Change the attacker, weapon, defender or dice: the saved attack stays as it was.")
                    .font(Theme.caption).foregroundStyle(.secondary)
                ComparisonView(first: saved, second: attack.isEmpty ? nil : current)
            } else if attack.isEmpty {
                Text("Add at least one attack die.").font(Theme.body).foregroundStyle(.secondary)
            } else {
                HStack(spacing: 12) {
                    figure("Chance to hit", percent(odds.hit))
                    figure("Damage per attack, on average", average(odds.averageDamage))
                    figure("Chance of keeping 1 surge", percent(odds.chance(ofSurges: 1)))
                    figure("Chance of keeping 2 surges", percent(odds.chance(ofSurges: 2)))
                }
                if !surges.isEmpty {
                    Text("How often each surge ability is used").font(Theme.body)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 230), alignment: .leading)], alignment: .leading, spacing: 8) {
                        ForEach(Array(surges.enumerated()), id: \.element.id) { entry in
                            HStack(spacing: 8) {
                                SurgeChip(ability: entry.element.ability)
                                Text(verbatim: percent(entry.offset < odds.used.count ? odds.used[entry.offset] : 0))
                                    .font(Theme.display(16)).foregroundStyle(Theme.accent)
                            }
                        }
                    }
                }
                Text("Chance of doing at least this damage").font(Theme.body)
                ForEach(1...max(1, odds.damage.keys.max() ?? 1), id: \.self) { amount in
                    bar(amount, odds.chance(ofDamage: amount))
                }
            }
        }
    }

    private func figure(_ title: LocalizedStringKey, _ value: String) -> some View {
        VStack(spacing: 4) {
            Text(verbatim: value).font(Theme.display(30)).foregroundStyle(Theme.accent)
            Text(title).font(Theme.caption).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, minHeight: 74)
        .padding(8)
        .background(.black.opacity(0.35), in: .rect(cornerRadius: 10))
    }

    private func bar(_ amount: Int, _ chance: Double) -> some View {
        HStack(spacing: 8) {
            Text("\(amount) or more").font(Theme.body).frame(width: 70, alignment: .trailing)
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.08))
                    Capsule().fill(LinearGradient(colors: [Theme.line, Theme.accent], startPoint: .leading, endPoint: .trailing))
                        .frame(width: max(8, proxy.size.width * chance))
                        .opacity(chance > 0 ? 1 : 0)
                }
            }
            .frame(height: 14)
            Text(verbatim: percent(chance)).font(Theme.display(14)).frame(width: 52, alignment: .trailing)
        }
        .accessibilityElement(children: .combine)
    }

    // MARK: Combinations

    /// Every unordered group of attack dice of the chosen size.
    private func groups(_ size: Int, from first: Int = 0) -> [[Die]] {
        guard size > 0 else { return [[]] }
        return (first..<Die.attack.count).flatMap { index in
            groups(size - 1, from: index).map { [Die.attack[index]] + $0 }
        }
    }

    private struct Row {
        let dice: [Die]
        let damage, surge, accuracy, threeOrMore: Double
    }

    private var combinations: some View {
        let defense = Die.defense.flatMap { Array(repeating: $0, count: guards[$0] ?? 0) }
        let rows = groups(comboSize)
            .map { dice -> Row in
                let raw = AttackOdds(attack: dice, defense: [])
                let guarded = AttackOdds(attack: dice, defense: defense)
                return Row(dice: dice, damage: guarded.averageDamage, surge: raw.averageSurge,
                           accuracy: Die.roll(dice).reduce(0) { $0 + Double($1.key.accuracy) * $1.value },
                           threeOrMore: guarded.chance(ofDamage: 3))
            }
            .sorted { a, b in
                switch order {
                case "accuracy": a.accuracy > b.accuracy
                case "surge": a.surge > b.surge
                default: a.damage > b.damage
                }
            }
        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 24) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Attack").sectionTitle()
                    VStack(alignment: .leading, spacing: 14) {
                        Text("Dice in each attack").font(Theme.caption)
                        Segments(title: "Dice", selection: $comboSize, options: [(1, "One Die"), (2, "Two Dice"), (3, "Three Dice")])
                        Text("Sort by").font(Theme.caption)
                        Segments(title: "Sort", selection: $order, options: [("damage", "Damage (dice)"), ("accuracy", "Accuracy"), ("surge", "Surge")])
                    }
                    .padding(14)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(.black.opacity(0.35), in: .rect(cornerRadius: 10))
                }
                VStack(alignment: .leading, spacing: 8) {
                    Text("Defense").sectionTitle()
                    HStack(spacing: 8) { ForEach(Die.defense, id: \.self) { card($0, in: $guards) } }
                }
            }
            Text("Result").sectionTitle()
            table(rows)
            Text("Read each row as what one attack with those dice gives on average, over many attacks. Damage already subtracts the chosen defense; surges and accuracy (spaces the shot reaches) are what the attack dice show. Only the last column is a percentage.")
                .font(Theme.body).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
    }

    private func table(_ rows: [Row]) -> some View {
        let best = (damage: rows.map(\.damage).max(), surge: rows.map(\.surge).max(), accuracy: rows.map(\.accuracy).max(),
                    three: rows.map(\.threeOrMore).max())
        return VStack(spacing: 0) {
            HStack(spacing: 0) {
                head("Dice")
                head("Damage\non average")
                head("Surges\non average")
                head("Accuracy\non average")
                head("Chance of\n3 or more damage")
            }
            .fixedSize(horizontal: false, vertical: true)
            .background(Theme.line.opacity(0.18))
            ForEach(Array(rows.enumerated()), id: \.element.dice) { entry in
                let row = entry.element
                HStack(spacing: 0) {
                    cell { HStack(spacing: 4) { ForEach(Array(row.dice.enumerated()), id: \.offset) { CubeView(die: $0.element, size: 24) } } }
                    number(average(row.damage), top: row.damage == best.damage)
                    number(average(row.surge), top: row.surge == best.surge)
                    number(average(row.accuracy), top: row.accuracy == best.accuracy && row.accuracy > 0)
                    number(percent(row.threeOrMore), top: row.threeOrMore == best.three && row.threeOrMore >= 0.005)
                }
                .frame(height: 58)
                .background(entry.offset.isMultiple(of: 2) ? Color.black.opacity(0.45) : Color.black.opacity(0.25))
            }
        }
        .overlay(Rectangle().stroke(Theme.line.opacity(0.7), lineWidth: 1))
    }

    private func cell(@ViewBuilder _ content: () -> some View) -> some View {
        content()
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .border(Theme.line.opacity(0.3), width: 0.5)
    }

    private func head(_ title: LocalizedStringKey) -> some View {
        cell { Text(title).font(Theme.caption).multilineTextAlignment(.center).padding(.vertical, 8) }
    }

    /// The best figure of each column stands out.
    private func number(_ value: String, top: Bool) -> some View {
        cell { Text(verbatim: value).font(Theme.display(18)).monospacedDigit().foregroundStyle(top ? Theme.accent : .primary) }
    }

    // MARK: Faces and analysis

    private func advice(_ die: Die) -> LocalizedStringKey {
        switch die {
        case .blue: "Reach. Always gives at least 2 accuracy, so it is the die that makes distant shots land. Only the yellow die does less damage."
        case .green: "Balance. Good damage and frequent surges, with little accuracy: fine at short and medium range."
        case .yellow: "Surges. The best die to pay for surge abilities, and the only one that can give two at once. Weak on its own at range."
        case .red: "Raw damage. No accuracy at all: for melee, or next to dice that bring the range. It never does less than 1."
        case .black: "Blocks a lot and almost always something, but has a single evade: strong against damage, weak against surges."
        case .white: "Evades half the time and has the only dodge, which cancels the whole attack. It can also come up blank."
        }
    }

    /// What a die gives, each figure with the words that say what it is.
    private func summary(_ die: Die) -> [(value: String, label: LocalizedStringKey)] {
        let faces = die.faces
        func mean(_ value: (DiceFace) -> Int) -> String { average(Double(faces.map(value).reduce(0, +)) / 6) }
        func with(_ test: (DiceFace) -> Bool) -> String { String(localized: "\(faces.filter(test).count) of 6") }
        if Die.attack.contains(die) {
            return [(mean(\.damage), "damage per roll, on average"), (mean(\.accuracy), "accuracy per roll, on average"),
                    (mean(\.surge), "surges per roll, on average"), (with { $0.surge > 0 }, "faces with a surge")]
        }
        var figures: [(String, LocalizedStringKey)] = [(mean(\.block), "damage blocked per roll, on average"),
                                                       (with { $0.evade > 0 }, "faces with an evade")]
        if faces.contains(where: \.dodge) { figures.append((with(\.dodge), "faces with a dodge")) }
        return figures
    }

    private var sheet: PDFRecord? {
        // Whole words only: "Soldados" is not about dice.
        store.db.documents.first { $0.name.range(of: #"\b(dados|dice)\b"#, options: [.regularExpression, .caseInsensitive]) != nil }
    }

    private var faces: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 16) {
                legend(.red, 0, "Damage (dice)")
                legend(.yellow, 0, "Surge")
                legend(.black, 0, "Block")
                legend(.black, 5, "Evade")
                legend(.white, 5, "Dodge")
                Text("The number is accuracy.").font(Theme.caption)
                Spacer()
                if let sheet { Button("Open Reference Sheet") { reference = sheet } }
            }
            ForEach(Die.allCases, id: \.self) { die in
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) {
                        Text(die.title).font(Theme.display(17))
                    }
                    HStack(spacing: 9) {
                        CubeView(die: die).padding(.trailing, 14)
                        ForEach(die.faces.indices, id: \.self) { FaceView(die: die, index: $0) }
                    }
                    .padding(.vertical, 4)
                    HStack(spacing: 22) {
                        ForEach(Array(summary(die).enumerated()), id: \.offset) { entry in
                            HStack(spacing: 6) {
                                Text(verbatim: entry.element.value).font(Theme.display(19)).foregroundStyle(Theme.accent)
                                Text(entry.element.label).font(Theme.caption)
                            }
                        }
                    }
                    Text(advice(die)).font(Theme.body).fixedSize(horizontal: false, vertical: true)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.black.opacity(0.35), in: .rect(cornerRadius: 8))
            }
        }
    }

    private func legend(_ die: Die, _ index: Int, _ title: LocalizedStringKey) -> some View {
        VStack(spacing: 5) {
            FaceView(die: die, index: index)
            Text(title).font(Theme.caption)
        }
    }
}
