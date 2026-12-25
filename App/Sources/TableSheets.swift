//
//  TableSheets.swift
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

/// New game: mission name and the heroes, each arriving with sheet, attributes and starting weapon.
struct NewGameSheet: View {
    let roster: [HeroKit]
    let limit: Int
    let index: CardIndex
    let onStart: () -> Void

    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var mission = ""
    @State private var chosen: [String] = []
    @State private var missionCard: UUID?
    @State private var deck = ""

    /// A mission card's name without what its file name adds.
    private func title(_ card: Card) -> String {
        shownName(card.name).replacingOccurrences(of: #"^(Skirmish|Mission) Card - | \[[^\]]*\]"#, with: "", options: .regularExpression)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("New Game").starTitle(26)
            HStack {
                TextField("Mission name", text: $mission)
                    .onChange(of: mission) { if missionCard.flatMap(store.card).map({ title($0) }) != mission { missionCard = nil } }
                Picker("Imperial Class", selection: $deck) {
                    Text("None").font(Theme.row).tag("")
                    ForEach(index.imperialDecks(), id: \.self) { Text($0).font(Theme.row).tag($0) }
                }
                .fixedSize()
            }
            // Mission cards whose name holds what is typed.
            if missionCard == nil, mission.count >= 3 {
                let found = store.db.cards.filter { $0.category == .mission && title($0).localizedStandardContains(mission) }.prefix(4)
                HStack {
                    ForEach(Array(found)) { card in
                        Button(title(card)) {
                            missionCard = card.id
                            mission = title(card)
                        }
                        .buttonStyle(NeonButtonStyle())
                        .lineLimit(1)
                    }
                }
            } else if missionCard != nil {
                Label("Mission card chosen", systemImage: "checkmark.circle.fill").font(Theme.caption).foregroundStyle(Theme.accent)
            }
            Text("Choose your heroes").sectionTitle()
            if roster.isEmpty {
                Text("No hero sheets yet. Import the card images and the catalog.").foregroundStyle(.secondary)
            }
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 170), spacing: 10)], spacing: 10) {
                    ForEach(roster) { kit in
                        let selected = chosen.contains(kit.name)
                        Button {
                            if selected {
                                chosen.removeAll { $0 == kit.name }
                            } else if chosen.count < limit {
                                chosen.append(kit.name)
                            }
                        } label: {
                            VStack(spacing: 4) {
                                if let image = store.image(for: kit.sheet.id) {
                                    Image(nsImage: image).resizable().scaledToFit()
                                }
                                Text(kit.name).bold().lineLimit(1)
                            }
                            .padding(6)
                            .background(Theme.accent.opacity(selected ? 0.3 : 0.06))
                            .overlay(Rectangle().strokeBorder(selected ? Theme.accent : Theme.line.opacity(0.4), lineWidth: selected ? 3 : 1))
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .disabled(!selected && chosen.count >= limit)
                        .saturation(!selected && chosen.count >= limit ? 0 : 1)
                        .opacity(!selected && chosen.count >= limit ? 0.4 : 1)
                        .accessibilityAddTraits(selected ? .isSelected : [])
                    }
                }
            }
            Text("Players, counters and enemies are cleared. Your library is kept.").font(Theme.caption).foregroundStyle(.secondary)
            if store.db.session.campaign != nil {
                Label("The campaign mission on the table has not been recorded and will be lost.", systemImage: "exclamationmark.triangle.fill")
                    .font(Theme.caption).foregroundStyle(Theme.warning)
            }
            HStack {
                Text("\(chosen.count) selected (up to \(limit))").foregroundStyle(.secondary)
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Start Game") {
                    let players = chosen.compactMap { name in roster.first { $0.name == name }?.player() }
                    var session = Session(mission: mission, players: players)
                    session.missionCard = missionCard
                    if !deck.isEmpty {
                        var imperial = session.imperial
                        imperial.deck = deck
                        session.imperial = imperial
                    }
                    store.db.session = session
                    onStart()
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding()
        .frame(width: 800, height: 600)
        .closesOnEscape { dismiss() }
    }
}

/// The heroes not yet at the table; each click seats one.
struct HeroPicker: View {
    let roster: [HeroKit]
    let limit: Int
    let onPick: (Player) -> Void

    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        let seated = store.db.session.players
        VStack(spacing: 10) {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 170), spacing: 10)], spacing: 10) {
                    ForEach(roster.filter { kit in !seated.contains { $0.hero == kit.name } }) { kit in
                        Button {
                            onPick(kit.player())
                            if seated.count + 1 >= limit { dismiss() }
                        } label: {
                            VStack(spacing: 4) {
                                if let image = store.image(for: kit.sheet.id) {
                                    Image(nsImage: image).resizable().scaledToFit()
                                }
                                Text(kit.name).bold().lineLimit(1)
                            }
                            .padding(6)
                            .background(Theme.accent.opacity(0.06))
                            .overlay(Rectangle().strokeBorder(Theme.line.opacity(0.4), lineWidth: 1))
                            .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text(kit.name))
                    }
                }
                .padding(6)
            }
            HStack {
                Text(seated.map(\.name).joined(separator: ", ")).lineLimit(2).font(Theme.caption)
                Spacer()
                Button("Hand-made player") {
                    onPick(Player(name: String(localized: "Name")))
                    dismiss()
                }
                Button("Done") { dismiss() }.keyboardShortcut(.defaultAction)
            }
        }
        .padding()
        .frame(width: 800, height: 600)
        .closesOnEscape { dismiss() }
    }
}

/// Deployment cards of the library; each click puts one figure on the table.
struct FigurePicker: View {
    let index: CardIndex
    /// Allies fight with the Rebels; otherwise the figure is an enemy.
    let allies: Bool

    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""

    var body: some View {
        let entries = store.entries
        let cards = figures(entries)
        VStack(spacing: 10) {
            TextField(allies ? "Search allies" : "Search enemies", text: $query)
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 130), spacing: 10)], spacing: 10) {
                    ForEach(cards) { card in
                        Button { add(card, health: card.catalogID.flatMap { entries[$0]?.health } ?? 0) } label: {
                            CardThumbnail(card: card).frame(height: 220)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(Text(shownName(card.name)))
                    }
                }
                .padding(6)
            }
            HStack {
                Text((allies ? store.db.session.allies : store.db.session.enemies).map(\.name).joined(separator: ", ")).lineLimit(2).font(Theme.caption)
                Spacer()
                Button("Done") { dismiss() }.keyboardShortcut(.defaultAction)
            }
        }
        .padding()
        .frame(width: 800, height: 600)
        .closesOnEscape { dismiss() }
    }

    /// Only figures, as skirmish upgrades have no health. Each side sees its own factions,
    /// its main one first. Faction orders are Rebel 0, Imperial 1, Mercenary 2.
    private func figures(_ entries: [String: CatalogEntry]) -> [Card] {
        let wanted = allies ? [0, 2] : [1, 2]
        return store.db.cards.compactMap { card -> (card: Card, rank: Int)? in
            guard card.category == .deployment, index.includes(card, selection: [:], extras: false), card.matches(query),
                  card.catalogID.flatMap({ entries[$0]?.health }) != nil,
                  let rank = index.facets[card.id]?.values[.faction]?.compactMap({ wanted.firstIndex(of: $0.order) }).min()
            else { return nil }
            return (card, rank)
        }
        .sorted {
            $0.rank != $1.rank ? $0.rank < $1.rank : $0.card.name.localizedStandardCompare($1.card.name) == .orderedAscending
        }
        .reduce(into: [Card]()) { list, item in
            // The gallery files some figures twice, under their box and under their pack.
            if list.last?.name != item.card.name { list.append(item.card) }
        }
    }

    private func add(_ card: Card, health: Int) {
        // A second figure of the same card gets a number so they can be told apart.
        var figures = allies ? store.db.session.allies : store.db.session.enemies
        if allies && figures.count >= TableView.allyLimit { return }
        let same = figures.filter { $0.cardID == card.id }.count
        var figure = Enemy(name: same == 0 ? card.name : "\(card.name) \(same + 1)", health: health)
        figure.cardID = card.id
        figures.append(figure)
        if allies {
            store.db.session.allies = figures
        } else {
            store.db.session.enemies = figures
        }
    }
}

/// The library, limited to the cards one side may take.
struct CardPickerSheet: View {
    let allowed: (Card, CardIndex) -> Bool
    let onPick: (Card) -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack {
            CardBrowser { card in
                onPick(card)
                dismiss()
            } menu: { _ in
                EmptyView()
            } allowed: { card, index in
                allowed(card, index)
            }
            Button("Cancel", role: .cancel) { dismiss() }.keyboardShortcut(.cancelAction).padding(.bottom)
        }
        .frame(width: 900, height: 600)
    }
}

/// A card at reading size.
struct LookView: View {
    let card: Card

    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 12) {
            if let image = store.image(for: card.id) {
                Image(nsImage: image).resizable().scaledToFit()
            }
            Button("Done") { dismiss() }.keyboardShortcut(.defaultAction)
        }
        .closesOnEscape { dismiss() }
        .padding()
        .frame(width: 760, height: 620)
    }
}
