//
//  EmpireView.swift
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

/// The table of the Imperial player: figures, class deck, agenda and their own counters.
struct EmpireView: View {
    let index: CardIndex
    let look: (Card) -> Void
    let addEnemy: () -> Void

    @Environment(Store.self) private var store
    @State private var showCards = false
    @State private var addingCard = false
    @AppStorage(PanelKey.empire) private var panelWidth = 250.0

    var body: some View {
        @Bindable var store = store
        HStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Imperial Class").sectionTitle()
                    Picker("Imperial Class", selection: $store.db.session.imperial.deck) {
                        Text("None").font(Theme.row).tag("")
                        ForEach(index.imperialDecks(), id: \.self) { Text($0).font(Theme.row).tag($0) }
                    }
                    .labelsHidden()
                    Counter(title: "Experience", value: $store.db.session.imperial.experience)
                    Counter(title: "Influence", value: $store.db.session.imperial.influence)
                    Counter(title: "Threat", value: $store.db.session.threat)
                    Text("Rebels").sectionTitle().padding(.top)
                    ForEach(store.db.session.players) { player in
                        HStack {
                            Text(player.name).lineLimit(1)
                            Spacer()
                            Text("\(player.wounds) / \(player.limits.health)").monospacedDigit()
                                .foregroundStyle(player.isWounded ? Theme.danger : .primary)
                        }
                    }
                    ForEach(store.db.session.allies) { ally in
                        HStack {
                            Text(shownName(ally.name)).lineLimit(1)
                            Spacer()
                            Text("\(ally.health)").monospacedDigit()
                        }
                        .foregroundStyle(.secondary)
                    }
                }
                .padding(12)
            }
            .frame(width: panelWidth).frame(maxHeight: .infinity).neonPanel()
            ResizeHandle(length: $panelWidth, range: 200...400)

            VStack(spacing: 0) {
                HStack {
                    Segments(title: "View", selection: $showCards, options: [(false, "Figures"), (true, "Class and Agenda")])
                    Spacer()
                    if !showCards {
                        Button("Add Enemy", systemImage: "plus", action: addEnemy).buttonStyle(NeonButtonStyle())
                    }
                }
                .padding([.horizontal, .top], 14)
                if showCards {
                    TableCardGrid(cards: $store.db.session.imperial.cards, add: { addingCard = true })
                } else {
                    ScrollView {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 270), spacing: 8, alignment: .top)], spacing: 8) {
                            ForEach($store.db.session.enemies) { $enemy in
                                FigureRow(figure: $enemy, cardWidth: 110, look: look) {
                                    store.db.session.enemies.removeAll { $0.id == enemy.id }
                                }
                            }
                        }
                        .padding(14)
                    }
                    .overlay {
                        if store.db.session.enemies.isEmpty {
                            EmptyNotice(title: "No Enemies Yet", symbol: "figure.stand", detail: "Press Add Enemy to put a figure on the table.")
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity).neonPanel()
        }
        .onChange(of: store.db.session.imperial.deck) { dealStartingCards() }
        .sheet(isPresented: $addingCard) {
            let deck = store.db.session.imperial.deck
            let entries = store.entries
            CardPickerSheet { card, index in
                index.isUsableByImperial(card, deck: deck, entry: card.catalogID.flatMap { entries[$0] })
            } onPick: { card in
                store.db.session.imperial.cards.append(TableCard(cardID: card.id))
            }
        }
    }

    /// Choosing a class puts its free card on the table, replacing those of the previous class.
    private func dealStartingCards() {
        let deck = store.db.session.imperial.deck
        let entries = store.entries
        var cards = store.db.session.imperial.cards.filter { item in
            guard let names = index.facets[item.cardID]?.names(.deck), !names.isEmpty else { return true }
            return names.contains(deck)
        }
        if !deck.isEmpty, !cards.contains(where: { index.facets[$0.cardID]?.names(.deck).contains(deck) == true }) {
            cards += store.db.cards.filter { card in
                guard let entry = card.catalogID.flatMap({ entries[$0] }), (entry.experience ?? 0) == 0 else { return false }
                return index.facets[card.id]?.names(.deck).contains(deck) == true
                    && index.includes(card, selection: [:], extras: false)
            }
            .map { TableCard(cardID: $0.id) }
        }
        store.db.session.imperial.cards = cards
    }
}
