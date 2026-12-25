//
//  HeroesView.swift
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

/// Every hero with both sides of the sheet and the cards of its own.
struct HeroesView: View {
    @Environment(Store.self) private var store
    @AppStorage(PanelKey.heroes) private var listWidth = 220.0
    @State private var index = CardIndex(cards: [], catalog: [])
    @State private var roster: [HeroKit] = []
    @State private var selected: String?
    @State private var looking: Card?
    @AppStorage("onlyMine") private var onlyMine = false
    @State private var query = ""
    @State private var box: String?
    @AppStorage("heroOrder") private var order = Order.name

    enum Order: String, CaseIterable {
        case name, box, health, endurance, speed

        var title: LocalizedStringKey {
            switch self {
            case .name: "By Name"
            case .box: "By Box"
            case .health: "By Health"
            case .endurance: "By Endurance"
            case .speed: "By Speed"
            }
        }

        /// The number that sorts the list, shown beside each hero.
        func value(_ kit: HeroKit) -> Int? {
            switch self {
            case .name, .box: nil
            case .health: kit.attributes.health
            case .endurance: kit.attributes.endurance
            case .speed: kit.attributes.speed
            }
        }
    }

    private func box(of kit: HeroKit) -> FacetValue? { index.facets[kit.sheet.id]?.values[.box]?.first }

    var body: some View {
        let mine = onlyMine && !store.db.owned.isEmpty
            ? Ownership(owned: store.db.owned, products: store.catalog.products) : nil
        let owned = roster.filter { mine?.covers(index.facets[$0.sheet.id]) != false }
        let boxes = Set(owned.compactMap(box(of:))).sorted { ($0.order, $0.name) < ($1.order, $1.name) }
        // The roster comes by name, and sorting keeps that among equals.
        let shown = owned
            .filter { query.isEmpty || $0.name.localizedStandardContains(query) }
            .filter { box == nil || self.box(of: $0)?.name == box }
            .sorted { first, second in
                switch order {
                case .name: false
                case .box: (self.box(of: first)?.order ?? 0) < (self.box(of: second)?.order ?? 0)
                default: (order.value(first) ?? 0) > (order.value(second) ?? 0)
                }
            }
        HStack(spacing: 0) {
            VStack(spacing: 6) {
                TextField("Search", text: $query)
                Picker("Box or pack", selection: $box) {
                    Text("Any box").font(Theme.row).tag(String?.none)
                    ForEach(boxes, id: \.name) { Text(term($0.name)).font(Theme.row).tag(String?.some($0.name)) }
                }
                .labelsHidden()
                Picker("Sort", selection: $order) {
                    ForEach(Order.allCases, id: \.self) { Text($0.title).font(Theme.row).tag($0) }
                }
                .labelsHidden()
                if !store.db.owned.isEmpty { Toggle("Only mine", isOn: $onlyMine) }
                if box != nil || !query.isEmpty {
                    Button("Clear Filters") {
                        box = nil
                        query = ""
                    }
                }
                List(shown, selection: $selected) { kit in
                    HStack {
                        VStack(alignment: .leading) {
                            Text(kit.name)
                            Text(term(self.box(of: kit)?.name ?? "")).font(Theme.caption).foregroundStyle(.secondary)
                        }
                        if let value = order.value(kit) {
                            Spacer()
                            Text("\(value)").font(Theme.display(16)).foregroundStyle(Theme.accent)
                        }
                    }
                    .lettered()
                    .tag(kit.name)
                }
                .scrollContentBackground(.hidden)
                Text("\(shown.count) heroes").font(Theme.caption).foregroundStyle(.secondary)
            }
            .padding(8)
            .frame(width: listWidth)
            ResizeHandle(length: $listWidth, range: 180...320)

            Group {
                if let kit = shown.first(where: { $0.name == selected }) ?? shown.first {
                    detail(kit)
                } else if !roster.isEmpty {
                    EmptyNotice(title: "No Heroes", symbol: "line.3.horizontal.decrease.circle", detail: "No hero passes the filters.")
                } else {
                    EmptyNotice(title: "No Heroes", symbol: "person.fill.questionmark", detail: "Import the hero cards to see them here.")
                }
            }
            .frame(minWidth: 480, maxWidth: .infinity, maxHeight: .infinity)
        }
        .sheet(item: $looking) { LookView(card: $0) }
        .onChange(of: store.db.cards, initial: true) { rebuild() }
        .onChange(of: store.catalog) { rebuild() }
    }

    private func detail(_ kit: HeroKit) -> some View {
        let entries = store.entries
        let own = store.db.cards
            .filter { index.includes($0, selection: [.hero: kit.name], extras: false) }
            .filter { $0.id != kit.sheet.id && $0.id != kit.woundedSheet?.id }
            .sorted {
                let first = $0.catalogID.flatMap { entries[$0]?.experience } ?? 0
                let second = $1.catalogID.flatMap { entries[$0]?.experience } ?? 0
                return first != second ? first < second : $0.name.localizedStandardCompare($1.name) == .orderedAscending
            }
        return ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text(kit.name).starTitle(26)
                Text("Health \(kit.attributes.health) · Endurance \(kit.attributes.endurance) · Speed \(kit.attributes.speed)")
                    .foregroundStyle(.secondary)
                HStack(alignment: .top, spacing: 12) {
                    ForEach([kit.sheet, kit.woundedSheet].compactMap { $0 }) { card in
                        if let image = store.image(for: card.id) {
                            Button { looking = card } label: { Image(nsImage: image).resizable().scaledToFit() }
                                .buttonStyle(.plain)
                                .accessibilityLabel(Text(shownName(card.name)))
                        }
                    }
                }
                Text("Hero cards").sectionTitle()
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 12)], spacing: 12) {
                    ForEach(own) { card in
                        Button { looking = card } label: { CardThumbnail(card: card).frame(height: 230) }
                            .buttonStyle(.plain)
                            .contextMenu { ShelfMenu(cards: [card.id]) }
                    }
                }
            }
            .padding()
        }
        .id(kit.name)
    }

    private func rebuild() {
        index = store.cardIndex
        roster = HeroKit.roster(cards: store.db.cards, catalog: store.catalog.entries, index: index)
    }
}
