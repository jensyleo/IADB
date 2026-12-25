//
//  LibraryView.swift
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

struct CardThumbnail: View {
    let card: Card
    var state = CardState.ready
    var showBack = false
    /// Shown in place of the picture when there is none.
    var details: [String] = []
    var large = false

    @Environment(Store.self) private var store
    @State private var loaded: (id: UUID, image: NSImage?)?

    private var tint: Color { Theme.color(for: card.category) }

    var body: some View {
        let id = showBack ? card.backID ?? card.id : card.id
        let pixels = large ? Store.largePicture : Store.smallPicture
        let image = store.cachedImage(for: id, pixels: pixels) ?? (loaded?.id == id ? loaded?.image : nil)
        VStack(spacing: 4) {
            Group {
                if let image {
                    Image(nsImage: image).resizable().scaledToFit()
                } else if loaded?.id != id {
                    Color.clear
                } else {
                    VStack(spacing: 8) {
                        Image(systemName: "questionmark.square.dashed").font(.largeTitle)
                        ForEach(details, id: \.self) { Text($0) }
                    }
                    .font(Theme.caption).multilineTextAlignment(.center).foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .saturation(state == .ready ? 1 : 0.2)
            .opacity(state == .discarded ? 0.35 : 1)
            .rotationEffect(.degrees(state == .exhausted ? 7 : 0))
            .overlay {
                if state != .ready {
                    Text(state.title).textCase(.uppercase)
                        .font(Theme.caption.bold()).padding(.horizontal, 6).padding(.vertical, 2)
                        .background(.black.opacity(0.8), in: .rect(cornerRadius: 4))
                        .foregroundStyle(Theme.warning)
                }
            }
            Text(shownName(card.name)).font(Theme.callout.bold()).lineLimit(1)
            Text(card.category.title).font(Theme.caption).foregroundStyle(.secondary)
        }
        .padding(8)
        .background(LinearGradient(colors: [tint.opacity(0.3), Theme.background], startPoint: .top, endPoint: .center),
                    in: .rect(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(tint, lineWidth: 1.5))
        .shadow(color: tint.opacity(state == .ready ? 0.45 : 0), radius: 7)
        .task(id: id) { loaded = (id, await store.loadImage(for: id, pixels: pixels)) }
    }
}

/// Search field and filters over the whole library.
struct CardBrowser<Menu: View>: View {
    let onOpen: (Card) -> Void
    @ViewBuilder let menu: (Card) -> Menu
    /// Limits the cards offered, for instance to what one hero may use.
    var allowed: (Card, CardIndex) -> Bool = { _, _ in true }

    @Environment(Store.self) private var store
    @State private var query = ""
    @State private var selection: [CardFacet: String] = [:]
    @State private var extras = false
    @State private var community = false
    @State private var index = CardIndex(cards: [], catalog: [])
    @AppStorage("cardsByName") private var byName = false
    @AppStorage("onlyMine") private var onlyMine = false

    var body: some View {
        let mine = onlyMine && !store.db.owned.isEmpty
            ? Ownership(owned: store.db.owned, products: store.catalog.products) : nil
        let searched = store.db.cards.filter {
            $0.matches(query) && allowed($0, index) && mine?.covers(index.facets[$0.id]) != false
        }
        let cards = searched
            .filter { index.includes($0, selection: selection, extras: extras, community: community) }
            .sorted { byName ? $0.name.localizedStandardCompare($1.name) == .orderedAscending : index.collectionOrder($0, $1) }
        VStack(spacing: 8) {
            TextField("Search by name, text, tag or expansion", text: $query)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 185), spacing: 8)], spacing: 6) {
                ForEach(CardFacet.allCases) { facet in
                    picker(facet, options: index.options(facet, cards: searched, selection: selection, extras: extras,
                                                        community: community))
                }
            }
            HStack {
                Text("\(cards.count) cards").foregroundStyle(.secondary)
                Button("Clear Filters") {
                    selection = [:]
                    query = ""
                }
                .disabled(selection.isEmpty && query.isEmpty)
                Spacer()
                if !store.db.owned.isEmpty { Toggle("Only mine", isOn: $onlyMine) }
                Toggle("Community material", isOn: $community)
                    .onChange(of: community) { selection = [:] }
                Toggle("Backs and covers", isOn: $extras)
                Picker("Sort", selection: $byName) {
                    Text("By Collection").font(Theme.row).tag(false)
                    Text("By Name").font(Theme.row).tag(true)
                }
                .fixedSize()
            }
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 12)], spacing: 12) {
                    ForEach(cards) { card in
                        Button { onOpen(card) } label: { CardThumbnail(card: card).frame(height: 230) }
                            .buttonStyle(.plain)
                            .contextMenu { menu(card) }
                    }
                }
                .padding(8)
            }
            // A new filter starts from the top.
            .id(selection)
        }
        .padding()
        .onChange(of: store.db.cards, initial: true) { rebuild() }
        .onChange(of: store.catalog) { rebuild() }
    }

    private func rebuild() {
        index = store.cardIndex
    }

    private func picker(_ facet: CardFacet, options: [(name: String, count: Int)]) -> some View {
        Picker(facet.title, selection: Binding(get: { selection[facet] }, set: { selection[facet] = $0 })) {
            Text("All").font(Theme.row).tag(String?.none)
            ForEach(options, id: \.name) { Text("\(term($0.name)) (\($0.count))").font(Theme.row).tag(String?.some($0.name)) }
            // Keeps the current choice visible when the other filters leave it empty.
            if let chosen = selection[facet], !options.contains(where: { $0.name == chosen }) {
                Text("\(term(chosen)) (0)").font(Theme.row).tag(String?.some(chosen))
            }
        }
        .disabled(options.isEmpty && selection[facet] == nil)
    }
}

struct LibraryView: View {
    @Environment(Store.self) private var store
    @State private var editing: Card?
    @State private var pendingDelete: Card?

    var body: some View {
        Group {
            if store.db.cards.isEmpty {
                EmptyNotice(title: "No Cards Yet", symbol: "square.dashed", detail: "Cut them out from “All Documents”, or press Import Files.")
            } else {
                CardBrowser { editing = $0 } menu: { card in
                    Button("Edit…") { editing = card }
                    Divider()
                    ShelfMenu(cards: [card.id])
                    Divider()
                    Button("Delete…", role: .destructive) { pendingDelete = card }
                }
            }
        }
        .sheet(item: $editing) { CardEditor(card: $0) }
        .confirmationDialog("Delete “\(pendingDelete?.name ?? "")”?",
                            isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }),
                            presenting: pendingDelete) { card in
            Button("Delete", role: .destructive) { store.delete(card) }
        } message: { _ in
            Text("It is also removed from any player holding it. This cannot be undone.")
        }
    }
}

struct CardEditor: View {
    @State var card: Card
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss

    /// Cards that can be the other side: those already used as one and those cut from the same place.
    /// The whole library is thousands of rows and freezes the sheet.
    private var backs: [Card] {
        let used = Set(store.db.cards.compactMap(\.backID))
        let place = (card.sourceName as NSString).deletingLastPathComponent
        return store.db.cards.filter {
            $0.id != card.id && ($0.id == card.backID || used.contains($0.id)
                || ($0.sourceName as NSString).deletingLastPathComponent == place)
        }
    }

    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            CardThumbnail(card: card, large: true).frame(width: 280, height: 420)
            Form {
                TextField("Name", text: $card.name)
                CatalogPicker { card.apply($0) }
                CatalogFacts(catalogID: card.catalogID)
                Picker("Category", selection: $card.category) {
                    ForEach(CardCategory.allCases) { Text($0.title).font(Theme.row).tag($0) }
                }
                TextField("Text", text: $card.text, axis: .vertical).lineLimit(4...12)
                TextField("Expansion", text: $card.expansion)
                TextField("Tags", text: $card.tags)
                TextField("Notes", text: $card.notes, axis: .vertical)
                Picker("Back side", selection: $card.backID) {
                    Text("No back side").font(Theme.row).tag(UUID?.none)
                    ForEach(backs) { Text($0.name).font(Theme.row).tag(UUID?.some($0.id)) }
                }
                LabeledContent("Source") {
                    Text(card.sourcePage > 0 ? "\(card.sourceName), p. \(card.sourcePage)" : card.sourceName)
                }
            }
            .frame(width: 340)
        }
        .padding()
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") {
                    if let index = store.db.cards.firstIndex(where: { $0.id == card.id }) {
                        store.db.cards[index] = card
                    }
                    dismiss()
                }
            }
        }
    }
}
