//
//  FiguresView.swift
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

/// The deployment cards of allies, villains and Imperial groups, with their figures' numbers.
struct FiguresView: View {
    @Environment(Store.self) private var store
    @State private var index = CardIndex(cards: [], catalog: [])
    @State private var query = ""
    @State private var faction: String?
    @State private var rank: String?
    @State private var opened: Card?
    @AppStorage("onlyMine") private var onlyMine = false

    var body: some View {
        let entries = store.entries
        let cards = figures(entries)
        VStack(spacing: 8) {
            HStack {
                TextField("Search", text: $query)
                picker("Faction", $faction, .faction)
                picker("Rank", $rank, .rank)
                if !store.db.owned.isEmpty { Toggle("Only mine", isOn: $onlyMine) }
            }
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 12)], spacing: 12) {
                    ForEach(cards) { card in
                        Button { opened = card } label: { CardThumbnail(card: card).frame(height: 230) }
                            .buttonStyle(.plain)
                            .contextMenu { ShelfMenu(cards: [card.id]) }
                    }
                }
                .padding(8)
            }
            Text("\(cards.count) figures").font(Theme.caption).foregroundStyle(.secondary)
        }
        .padding()
        .sheet(item: $opened) { card in
            detail(card, card.catalogID.flatMap { entries[$0] })
        }
        .onChange(of: store.db.cards, initial: true) { rebuild() }
        .onChange(of: store.catalog) { rebuild() }
    }

    /// Figures only: skirmish upgrades are deployment cards too, but have no health.
    private func figures(_ entries: [String: CatalogEntry]) -> [Card] {
        let mine = onlyMine && !store.db.owned.isEmpty
            ? Ownership(owned: store.db.owned, products: store.catalog.products) : nil
        let selection = [CardFacet.faction: faction, .rank: rank].compactMapValues { $0 }
        return store.db.cards
            .filter {
                $0.category == .deployment && $0.catalogID.flatMap({ entries[$0]?.health }) != nil
                    && index.includes($0, selection: selection, extras: false)
                    && mine?.covers(index.facets[$0.id]) != false && $0.matches(query)
            }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
            .reduce(into: [Card]()) { list, card in
                // Some figures are filed twice, under their box and under their pack.
                if list.last?.name != card.name { list.append(card) }
            }
    }

    private func picker(_ title: LocalizedStringKey, _ selection: Binding<String?>, _ facet: CardFacet) -> some View {
        let figures = store.db.cards.filter { $0.category == .deployment }
        return Picker(title, selection: selection) {
            Text("All").font(Theme.row).tag(String?.none)
            ForEach(index.options(facet, cards: figures, selection: [:], extras: false), id: \.name) {
                Text(term($0.name)).font(Theme.row).tag(String?.some($0.name))
            }
        }
        .fixedSize()
    }

    private func detail(_ card: Card, _ entry: CatalogEntry?) -> some View {
        HStack(alignment: .top, spacing: 16) {
            CardThumbnail(card: card, large: true).frame(width: 400, height: 560)
            VStack(alignment: .leading, spacing: 10) {
                Text(shownName(card.name)).starTitle(21)
                if let entry {
                    Text(entry.facts)
                    if !entry.traits.isEmpty { Text(entry.traits.map(term).joined(separator: ", ")).foregroundStyle(.secondary) }
                }
                Text(index.facets[card.id].map { ($0.names(.box) + $0.names(.pack)).map(term).joined(separator: " · ") } ?? "")
                    .font(Theme.caption).foregroundStyle(.secondary)
                if let health = entry?.health {
                    Button("Add as Ally to Table") { add(card, health, ally: true) }
                        .disabled(store.db.session.allies.count >= TableView.allyLimit)
                    Button("Add as Enemy to Table") { add(card, health, ally: false) }
                }
                Spacer()
                Button("Done") { opened = nil }.keyboardShortcut(.defaultAction)
                    .closesOnEscape { opened = nil }
            }
            .frame(width: 240, alignment: .leading)
        }
        .padding()
        .frame(height: 600)
    }

    private func add(_ card: Card, _ health: Int, ally: Bool) {
        var figure = Enemy(name: card.name, health: health)
        figure.cardID = card.id
        if ally {
            store.db.session.allies.append(figure)
        } else {
            store.db.session.enemies.append(figure)
        }
        opened = nil
    }

    private func rebuild() {
        index = store.cardIndex
    }
}

extension CatalogEntry {
    /// The numbers the catalog knows about this component, as one line.
    var facts: String {
        [(String(localized: "Cost"), cost), (String(localized: "XP"), experience),
         (String(localized: "Health"), health), (String(localized: "Speed"), speed)]
            .compactMap { label, value in value.map { "\(label) \($0)" } }
            .joined(separator: " · ")
    }
}
