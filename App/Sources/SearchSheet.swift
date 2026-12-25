//
//  SearchSheet.swift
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

/// Finds any card of the library without leaving what one is doing, and hands it to a hero.
struct SearchSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var query = ""
    @State private var index = CardIndex(cards: [], catalog: [])
    @State private var search: CardSearch?
    @State private var roster: [HeroKit] = []
    @State private var chosen: UUID?
    @State private var showBack = false
    @FocusState private var typing: Bool

    var body: some View {
        let found = search?.find(query).compactMap(store.card) ?? []
        VStack(spacing: 10) {
            TextField("Name, hero, box, type or tag", text: $query)
                .focused($typing)
                .onSubmit { if let first = found.first { show(first.id) } }
            HStack(alignment: .top, spacing: 12) {
                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), spacing: 10)], spacing: 10) {
                        ForEach(found) { card in
                            Button { show(card.id) } label: {
                                CardThumbnail(card: card).frame(height: 200)
                                    .overlay(Rectangle().strokeBorder(Theme.accent, lineWidth: card.id == chosen ? 3 : 0))
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(Text(shownName(card.name)))
                        }
                    }
                    .padding(6)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                if let card = chosen.flatMap(store.card) {
                    preview(card).frame(width: 340)
                }
            }
            HStack {
                if !query.trimmingCharacters(in: .whitespaces).isEmpty {
                    Text("\(found.count) cards").foregroundStyle(.secondary)
                }
                Spacer()
                Button("Done") { dismiss() }
            }
        }
        .padding()
        .frame(width: 940, height: 640)
        .closesOnEscape { dismiss() }
        .letteredButtons()
        .onAppear {
            index = store.cardIndex
            search = CardSearch(cards: store.db.cards, index: index, translated: term)
            roster = HeroKit.roster(cards: store.db.cards, catalog: store.catalog.entries, index: index)
            typing = true
        }
    }

    private func show(_ id: UUID) {
        chosen = id
        showBack = false
    }

    private func preview(_ card: Card) -> some View {
        let shown = showBack ? card.backID.flatMap(store.card) ?? card : card
        return VStack(spacing: 8) {
            if let image = store.image(for: shown.id) {
                Image(nsImage: image).resizable().scaledToFit().frame(maxHeight: .infinity)
            }
            Text(shownName(card.name)).bold().lineLimit(2).multilineTextAlignment(.center)
            if card.backID != nil {
                Button("Flip") { showBack.toggle() }
            }
            ForEach(takers(of: card)) { player in
                let held = player.cards.contains { $0.cardID == card.id }
                Button(held ? "\(player.name) has it" : "Give to \(player.name)") { give(card, to: player.id) }
                    .disabled(held)
            }
        }
    }

    /// The heroes at the table who may use the card. Sheets and figures are not handed out.
    private func takers(of card: Card) -> [Player] {
        guard ![.hero, .deployment, .mission, .miniature].contains(card.category) else { return [] }
        let entry = card.catalogID.flatMap { store.entries[$0] }
        return store.db.session.players.filter { player in
            let kit = roster.first { $0.name == player.hero }
            if card.id == kit?.sheet.id || card.id == kit?.woundedSheet?.id { return false }
            return player.hero.isEmpty || index.isUsable(card, byHero: player.hero, entry: entry)
        }
    }

    private func give(_ card: Card, to id: UUID) {
        guard let position = store.db.session.players.firstIndex(where: { $0.id == id }) else { return }
        store.db.session.players[position].cards.append(TableCard(cardID: card.id))
    }
}
