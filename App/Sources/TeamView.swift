//
//  TeamView.swift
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

import IADBCore
import SwiftUI

/// One hero in the team overview: enough to play a turn without opening the detail.
struct HeroTile: View {
    @Binding var player: Player
    let kit: HeroKit?
    /// Scale of the sheet and the cards for the room of the tile.
    let layout: HeroLayout
    var compact = false
    let look: (Card) -> Void
    let remove: () -> Void

    @Environment(Store.self) private var store
    @State private var confirmingRemoval = false

    var body: some View {
        let sheet = player.isWounded ? kit?.woundedSheet ?? kit?.sheet : kit?.sheet
        VStack(alignment: .leading, spacing: compact ? 5 : 7) {
            // The sheet carries the name; a hand-made player has no sheet to carry it.
            if sheet.flatMap({ store.image(for: $0.id) }) == nil {
                Text(player.name).font(Theme.plate(17)).lineLimit(1)
            }
            let picture = Group {
                if let sheet, let image = store.image(for: sheet.id) {
                    Button { look(sheet) } label: {
                        if compact {
                            Image(nsImage: image).resizable().scaledToFit()
                        } else {
                            Image(nsImage: image).resizable().scaledToFit().frame(width: layout.sheetWidth)
                                // Its size is the one decided for the tile; the cards below take what is left.
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(shownName(sheet.name)))
                }
            }
            if layout.beside {
                HStack(alignment: .top, spacing: 8) {
                    picture
                    VStack(alignment: .leading, spacing: 8) { counters }
                }
            } else {
                picture.frame(maxWidth: .infinity, maxHeight: compact ? .infinity : nil)
                counters
            }
            cards.frame(height: compact ? 48 : nil)
        }
        .environment(\.font, Theme.plateText(12.5))
        .tile(color: Theme.accent, alert: player.isWounded, dimmed: player.activated)
        .overlay(alignment: .topTrailing) { RemoveButton { confirmingRemoval = true } }
        // A hero carries cards, damage and experience: ask before losing them.
        .confirmationDialog("Remove \(player.name)?", isPresented: $confirmingRemoval) {
            Button("Remove Player", role: .destructive, action: remove)
        } message: {
            Text("Their cards, damage and experience in this game are lost.")
        }
    }

    /// Damage, strain, tokens and the actions of a turn.
    @ViewBuilder private var counters: some View {
        // A full table has no room for boxes: the sheet would shrink to nothing.
        if compact {
            VStack(alignment: .leading, spacing: 3) {
                meters
                briefValues
            }
        } else {
        // The values of the sheet go beside the meters, or under them on a narrow tile.
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 12) {
                meters
                values(width: 76, number: 30, title: 13)
            }
            HStack(spacing: 8) {
                meters
                values(width: 56, number: 26, title: 11)
            }
            VStack(alignment: .leading, spacing: 5) {
                meters
                values(width: 76, number: 28, title: 13)
            }
        }
        }
        if player.isDefeated {
            Text(player.isWounded ? "Withdrawn from the mission" : "Defeated: press Wound")
                .font(Theme.plateText(11, bold: true)).foregroundStyle(Theme.danger).lineLimit(compact ? 1 : nil)
        }
        if !compact {
            HStack(spacing: 10) {
                abilityButtons
                heroTokens
            }
        }
        TokenBar(figure: $player, size: layout.tokenSize, activated: $player.activated, look: look)
        HStack(spacing: 6) {
            Button { player.rest() } label: { turnLabel("Rest") }
                .buttonStyle(NeonButtonStyle(plate: true)).fixedSize(horizontal: !compact, vertical: true)
                // Nothing to recover.
                .disabled(player.strain == 0 && player.wounds == 0)
            Button { player.setWounded(!player.isWounded) } label: { turnLabel(player.isWounded ? "Wounded" : "Wound") }
                .buttonStyle(NeonButtonStyle(selected: player.isWounded, plate: true))
                .fixedSize(horizontal: !compact, vertical: true)
            // A crowded table has no line to spare for them.
            if compact {
                abilityButtons
                heroTokens
            }
        }
    }

    @ViewBuilder private var heroTokens: some View {
        if let token = player.heroToken { HeroTokenCounter(player: $player, token: token, size: compact ? 22 : 34) }
    }

    @ViewBuilder private var abilityButtons: some View {
        if let shown = player.isWounded ? kit?.woundedSheet ?? kit?.sheet : kit?.sheet {
            AbilityChips(player: $player, sheet: shown, compact: compact)
        }
    }

    private var meters: some View {
        VStack(spacing: 5) {
            TokenMeter(name: "damage", title: "Damage", symbol: "burst", color: Theme.danger,
                       value: $player.wounds, limit: player.limits.health, size: compact ? 28 : 44)
            TokenMeter(name: "strain", title: "Strain", symbol: "waveform.path.ecg", color: Theme.strain,
                       value: $player.strain, limit: player.limits.endurance, size: compact ? 28 : 44)
        }
        .fixedSize()
    }

    private var shownDice: HeroDice? {
        player.dice ?? store.printedDice(of: player, sheet: player.isWounded ? kit?.woundedSheet ?? kit?.sheet : kit?.sheet)
    }

    /// The same values in two short lines, for a crowded table.
    private var briefValues: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 8) {
                brief("Speed", player.limits.speed)
                brief("Endurance", player.limits.endurance)
                brief("Health", player.limits.health)
            }
            .lineLimit(1).minimumScaleFactor(0.6)
            if let dice = shownDice {
                HStack(spacing: 8) {
                    ForEach(HeroTrial.allCases) { trial in
                        HStack(spacing: 3) {
                            Image(systemName: trial.symbol).font(.system(size: 10)).foregroundStyle(Theme.accent)
                            DiceRow(dice: dice[trial], size: 9)
                        }
                        .help(Text(trial.title))
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel(Text("\(trial.title): \(dice[trial].map(\.title).joined(separator: ", "))"))
                    }
                }
            }
        }
    }

    private func brief(_ name: LocalizedStringKey, _ amount: Int) -> some View {
        HStack(spacing: 3) {
            Text(name).font(Theme.plateText(11)).foregroundStyle(Theme.accent)
            Text("\(amount)").font(Theme.plate(16).monospacedDigit())
        }
        .accessibilityElement(children: .combine)
    }

    /// Speed, endurance and health, to be read here; they are changed on the hero's own screen.
    private func values(width: CGFloat, number: CGFloat, title: CGFloat) -> some View {
        let dice = shownDice
        return VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 5) {
                value("Speed", player.limits.speed, width: width, number: number, title: title)
                value("Endurance", player.limits.endurance, width: width, number: number, title: title)
                value("Health", player.limits.health, width: width, number: number, title: title)
            }
            if let dice {
                HStack(spacing: 5) {
                    ForEach(HeroTrial.allCases) { trial in
                        box(Text(trial.title), width: width, title: title) {
                            DiceRow(dice: dice[trial], size: min(13, width / 5.5))
                        }
                    }
                }
            }
        }
        .fixedSize()
    }

    /// One value in its own box: the name above, the number large below.
    private func value(_ name: LocalizedStringKey, _ amount: Int, width: CGFloat, number: CGFloat, title: CGFloat) -> some View {
        box(Text(name), width: width, title: title) {
            Text("\(amount)").font(Theme.plate(number).monospacedDigit()).foregroundStyle(.white)
        }
    }

    private func box(_ name: Text, width: CGFloat, title: CGFloat, @ViewBuilder content: () -> some View) -> some View {
        VStack(spacing: 0) {
            name.font(Theme.plate(title)).textCase(.uppercase).foregroundStyle(Theme.accent)
                .lineLimit(1).minimumScaleFactor(0.5)
                // The same height for every box, however much its name had to shrink.
                .frame(height: title * 1.25)
            content()
        }
        .padding(.horizontal, 3).padding(.vertical, compact ? 2 : 5)
        .frame(width: width)
        // A plate of brushed steel, like the values printed on a hero's card.
        .background(LinearGradient(colors: [Color(white: 0.34), Color(white: 0.17)], startPoint: .top, endPoint: .bottom),
                    in: .rect(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Theme.line, lineWidth: 1))
        .accessibilityElement(children: .combine)
    }

    private func turnLabel(_ title: LocalizedStringKey) -> some View {
        Text(title).plateTitle(compact ? 14 : 21).padding(.horizontal, compact ? 0 : 4).padding(.vertical, compact ? 1 : 6)
    }

    /// The hero's cards in small, wrapped so that any mouse wheel reaches them all. A click exhausts or readies one.
    private var cards: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: layout.cardWidth, maximum: layout.cardWidth), spacing: 4)], alignment: .leading, spacing: 4) {
                ForEach($player.cards) { $item in
                    if item.cardID != kit?.sheet.id, item.cardID != kit?.woundedSheet?.id,
                       let card = store.card(item.cardID), let image = store.image(for: card.id) {
                        Button {
                            item.state = item.state == .ready ? .exhausted : .ready
                            item.history.append(HistoryEntry(round: store.db.session.round, state: item.state))
                        } label: {
                            Image(nsImage: image).resizable().scaledToFit()
                                .rotationEffect(.degrees(item.state == .ready ? 0 : 8))
                                .opacity(item.state == .ready ? 1 : 0.4)
                        }
                        .buttonStyle(.plain)
                        .help("\(shownName(card.name)): \(item.state.title)")
                        .accessibilityLabel(Text("\(shownName(card.name)): \(item.state.title)"))
                        .contextMenu { Button("Enlarge") { look(card) } }
                    }
                }
            }
            .padding(.trailing, 10)
        }
        // In a compact tile a permanent scroll bar would take more room than the cards.
        .scrollIndicators(compact ? .never : .automatic)
        .frame(minHeight: 46, maxHeight: .infinity)
    }
}

/// Speed, endurance and health of a hero: the printed sheet, plus what the cards add, plus changes by hand.
struct LimitsEditor: View {
    @Binding var player: Player
    /// Values of the healthy side of the sheet; nil for a hand-made player.
    let card: Attributes?

    @Environment(Store.self) private var store

    var body: some View {
        let printed = card.map { player.isWounded ? $0.whenWounded : $0 }
        VStack(alignment: .leading, spacing: 8) {
            Text("Hero limits").sectionTitle()
            row("Speed", \.speed, printed)
            row("Endurance", \.endurance, printed)
            row("Health", \.health, printed)
            if let printed, printed != player.attributes {
                Button("Restore card values") { player.setLimits(printed) }.buttonStyle(NeonButtonStyle(plate: true))
            }
        }
    }

    private func row(_ title: LocalizedStringKey, _ path: WritableKeyPath<Attributes, Int>, _ printed: Attributes?) -> some View {
        VStack(alignment: .trailing, spacing: 2) {
            Counter(title: title, value: Binding(get: { player.limits[keyPath: path] }, set: {
                var base = player.attributes
                base[keyPath: path] = max(1, $0 - player.bonus[keyPath: path])
                player.setLimits(base)
            }), tight: true)
            let sources = store.bonuses(of: player).filter { $0.bonus[keyPath: path] != 0 }
            let changed = printed.map { $0[keyPath: path] != player.attributes[keyPath: path] } ?? false
            if changed || !sources.isEmpty {
                let start = changed || printed == nil ? String(localized: "By hand: \(player.attributes[keyPath: path])")
                    : String(localized: "Card: \(player.attributes[keyPath: path])")
                Text(([start] + sources.map { "\($0.name) +\($0.bonus[keyPath: path])" }).joined(separator: " · "))
                    .font(Theme.plateText(11)).foregroundStyle(Theme.accent).multilineTextAlignment(.trailing)
            }
        }
    }
}

extension HeroTrial {
    /// Stands for the icon on the sheet where there is no room for the word.
    var symbol: String {
        switch self {
        case .strength: "hand.raised.fill"
        case .insight: "eye.fill"
        case .tech: "wrench.fill"
        }
    }
}

/// The colored dice of one attribute, as small squares.
struct DiceRow: View {
    let dice: [DieColor]
    var size: CGFloat = 13

    var body: some View {
        HStack(spacing: 2) {
            ForEach(Array(dice.enumerated()), id: \.offset) { _, die in DieSquare(color: die, size: size) }
            if dice.isEmpty { Text("—").font(Theme.plateText(11)) }
        }
        .frame(minHeight: size + 4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(dice.map(\.title).joined(separator: ", ")))
    }
}

struct DieSquare: View {
    let color: DieColor
    let size: CGFloat

    var body: some View {
        RoundedRectangle(cornerRadius: 2).fill(fill).frame(width: size, height: size)
            .overlay(RoundedRectangle(cornerRadius: 2).strokeBorder(.white.opacity(0.7), lineWidth: 1))
    }

    private var fill: Color {
        switch color {
        case .blue: Color(red: 0.2, green: 0.62, blue: 0.9)
        case .green: Color(red: 0.45, green: 0.72, blue: 0.22)
        case .yellow: Color(red: 0.98, green: 0.87, blue: 0.2)
        case .red: Color(red: 0.82, green: 0.18, blue: 0.14)
        }
    }
}

/// The dice of strength, insight and tech tests: those of the sheet until the player changes them.
struct TrialsEditor: View {
    @Binding var player: Player
    let printed: HeroDice?

    var body: some View {
        let dice = player.dice ?? printed ?? HeroDice()
        VStack(alignment: .leading, spacing: 6) {
            Text("Attribute tests").sectionTitle()
            ForEach(HeroTrial.allCases) { trial in
                HStack(spacing: 6) {
                    Text(trial.title).font(Theme.plateText(13)).lineLimit(1)
                    Spacer(minLength: 4)
                    ForEach(Array(dice[trial].enumerated()), id: \.offset) { index, die in
                        Button { change(dice) { $0[trial].remove(at: index) } } label: { DieSquare(color: die, size: 22) }
                            .buttonStyle(.plain)
                            .help(Text("Remove this die"))
                            .accessibilityLabel(Text("\(trial.title): remove \(die.title)"))
                    }
                    Menu {
                        ForEach(DieColor.allCases) { die in
                            Button(die.title) { change(dice) { $0[trial].append(die) } }
                        }
                    } label: {
                        Image(systemName: "plus")
                    }
                    .menuStyle(.button).menuIndicator(.hidden).fixedSize()
                    .disabled(dice[trial].count >= HeroDice.limit)
                    .accessibilityLabel(Text("Add a die to \(trial.title)"))
                }
            }
            if player.dice != nil, printed != nil {
                Button("Restore card dice") { player.dice = nil }.buttonStyle(NeonButtonStyle(plate: true))
            }
        }
    }

    private func change(_ dice: HeroDice, _ edit: (inout HeroDice) -> Void) {
        var copy = dice
        edit(&copy)
        player.dice = copy == printed ? nil : copy
    }
}

/// An ally in the team overview, next to the heroes.
struct AllyTile: View {
    @Binding var figure: Enemy
    /// Health printed on the deployment card; zero when unknown.
    let health: Int
    /// The same scale as the hero tiles, so the card keeps its real size beside theirs.
    let layout: HeroLayout
    var compact = false
    let look: (Card) -> Void
    let remove: () -> Void

    @Environment(Store.self) private var store

    var body: some View {
        VStack(alignment: .leading, spacing: compact ? 5 : 7) {
            // The card carries the name; it is repeated only to tell two copies apart.
            // Also keeps the corner free for the remove button.
            let named = figure.cardID.flatMap(store.card)?.name != figure.name || figure.cardID.flatMap { store.image(for: $0) } == nil
            if named || !compact {
                Text(named ? shownName(figure.name) : " ").font(Theme.plate(17)).lineLimit(1).padding(.trailing, 22)
            }
            // The card goes where a hero has the sheet: above the counters, or beside them on a large tile.
            let picture = Group {
                if let id = figure.cardID, let card = store.card(id), let image = store.image(for: id) {
                    Button { look(card) } label: {
                        if compact {
                            Image(nsImage: image).resizable().scaledToFit()
                        } else {
                            Image(nsImage: image).resizable().scaledToFit().frame(width: layout.allyCardWidth)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(shownName(card.name)))
                }
            }
            if layout.beside {
                HStack(alignment: .top, spacing: 8) {
                    picture
                    VStack(alignment: .leading, spacing: 8) { counters }
                }
            } else {
                picture.frame(maxWidth: .infinity, maxHeight: compact ? .infinity : nil)
                counters
            }
            if !compact { Spacer(minLength: 0) }
        }
        .environment(\.font, Theme.plateText(12.5))
        .tile(color: .green, alert: health > 0 && figure.health == 0, dimmed: figure.activated)
        .overlay(alignment: .topTrailing) { RemoveButton(action: remove) }
    }

    /// Damage, tokens and the activation of this figure.
    @ViewBuilder private var counters: some View {
        VStack(spacing: 5) {
            if health > 0 {
                TokenMeter(name: "damage", title: "Damage", symbol: "burst", color: Theme.danger,
                           value: Binding(get: { max(0, health - figure.health) }, set: { figure.health = max(0, health - $0) }),
                           limit: health, size: compact ? 28 : 44)
            } else {
                Counter(title: "Health", value: $figure.health)
            }
        }
        if health > 0 && figure.health == 0 {
            Text("Defeated").font(Theme.plateText(11, bold: true)).foregroundStyle(Theme.danger)
        }
        TokenBar(figure: $figure, size: layout.tokenSize, activated: $figure.activated, look: look)
    }
}

/// Marks a figure as having acted this round.
struct ActivationButton: View {
    @Binding var activated: Bool
    var size: CGFloat = 34

    var body: some View {
        Button { activated.toggle() } label: {
            TokenImage(name: "activation", symbol: activated ? "checkmark" : "hourglass",
                       color: activated ? .gray : Theme.accent, size: size)
        }
        .buttonStyle(.plain)
        .hoverTip(Text("Activated"))
        .accessibilityLabel(Text("Activated"))
        .accessibilityAddTraits(activated ? .isSelected : [])
    }
}

/// Takes a figure off the table, from the corner of its tile.
struct RemoveButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: "xmark").font(Theme.plateText(11, bold: true)).frame(width: 20, height: 20)
                .background(.black.opacity(0.7), in: Circle())
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .padding(3)
        .help(Text("Remove"))
        .accessibilityLabel(Text("Remove"))
    }
}

/// Places equal tiles in rows; a shorter last row is centered.
struct SeatLayout: Layout {
    let columns: Int
    let spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let size = subviews.first?.sizeThatFits(.unspecified) else { return .zero }
        let rows = (subviews.count + columns - 1) / columns
        return CGSize(width: proposal.width ?? CGFloat(columns) * (size.width + spacing) - spacing,
                      height: CGFloat(rows) * (size.height + spacing) - spacing)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let size = subviews.first?.sizeThatFits(.unspecified) else { return }
        for (index, subview) in subviews.enumerated() {
            let row = index / columns
            let inRow = min(columns, subviews.count - row * columns)
            let left = bounds.midX - (CGFloat(inRow) * (size.width + spacing) - spacing) / 2
            subview.place(at: CGPoint(x: left + CGFloat(index % columns) * (size.width + spacing),
                                      y: bounds.minY + CGFloat(row) * (size.height + spacing)),
                          proposal: ProposedViewSize(size))
        }
    }
}

extension View {
    func tile(color: Color, alert: Bool, dimmed: Bool) -> some View {
        padding(8)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(color.opacity(0.07))
            .overlay(Rectangle().strokeBorder(alert ? Theme.danger : color.opacity(0.55), lineWidth: alert ? 2 : 1))
            .opacity(dimmed ? 0.62 : 1)
    }
}
