//
//  ShelfViews.swift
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

enum ShelfRef: Equatable {
    case favorites
    case shelf(UUID)
}

/// What can be done with documents or cards and the user's folders, for context menus.
struct ShelfMenu: View {
    var documents: Set<UUID> = []
    var cards: Set<UUID> = []
    /// The folder being looked at, if any.
    var current: ShelfRef?

    @Environment(Store.self) private var store

    var body: some View {
        let favorite = store.db.favorites
        if documents.isSubset(of: favorite.documents) && cards.isSubset(of: favorite.cards) {
            Button("Remove from Favorites", systemImage: "star.slash") {
                store.db.favorites.documents.subtract(documents)
                store.db.favorites.cards.subtract(cards)
            }
        } else {
            Button("Add to Favorites", systemImage: "star") {
                store.db.favorites.documents.formUnion(documents)
                store.db.favorites.cards.formUnion(cards)
            }
        }
        if documents.count + cards.count == 1 {
            Button("Show in Finder", systemImage: "folder") {
                let url = documents.first.flatMap { id in store.db.documents.first { $0.id == id } }.map(store.pdfURL)
                    ?? cards.first.map(store.imageURL)
                if let url { NSWorkspace.shared.activateFileViewerSelecting([url]) }
            }
        }
        Menu("Add to Folder") {
            ForEach(store.db.shelves.filter { !$0.isSmart }) { shelf in
                Button(shelf.name) { add(to: shelf.id) }
            }
            Divider()
            Button("New Folder") {
                var shelf = Shelf(name: newName())
                shelf.documents = documents
                shelf.cards = cards
                store.db.shelves.append(shelf)
            }
        }
        if case .shelf(let id) = current, store.db.shelves.first(where: { $0.id == id })?.isSmart == false {
            Button("Remove from This Folder") {
                guard let index = store.db.shelves.firstIndex(where: { $0.id == id }) else { return }
                store.db.shelves[index].documents.subtract(documents)
                store.db.shelves[index].cards.subtract(cards)
            }
        }
    }

    private func add(to id: UUID) {
        guard let index = store.db.shelves.firstIndex(where: { $0.id == id }) else { return }
        store.db.shelves[index].documents.formUnion(documents)
        store.db.shelves[index].cards.formUnion(cards)
    }

    private func newName() -> String {
        let base = String(localized: "New folder")
        var name = base
        var number = 2
        while store.db.shelves.contains(where: { $0.name == name }) {
            name = "\(base) \(number)"
            number += 1
        }
        return name
    }
}

/// The content of Favorites or of one folder: its documents and, for hand-filled ones, its cards.
struct ShelfView: View {
    /// Nil for Favorites.
    let shelfID: UUID?

    @Environment(Store.self) private var store
    @State private var showCards = false
    @State private var editing: Card?

    private var shelf: Shelf? {
        guard let shelfID else { return store.db.favorites }
        return store.db.shelves.first { $0.id == shelfID }
    }

    var body: some View {
        if let shelf {
            VStack(spacing: 0) {
                HStack {
                    Text(shelfID == nil ? String(localized: "Favorites") : shelf.name).starTitle(21)
                    Spacer()
                    if !shelf.isSmart {
                        Segments(title: "Show", selection: $showCards, options: [(false, "Documents"), (true, "Cards")])
                    }
                }
                .padding(10)
                if showCards && !shelf.isSmart {
                    cards(shelf)
                } else {
                    DocumentsView(scope: shelfID.map { .shelf($0) } ?? .favorites)
                }
            }
            .sheet(item: $editing) { CardEditor(card: $0) }
        }
    }

    @ViewBuilder private func cards(_ shelf: Shelf) -> some View {
        let held = store.db.cards.filter { shelf.cards.contains($0.id) }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        if held.isEmpty {
            EmptyNotice(title: "No Cards Here", symbol: "square.dashed", detail: "Right-click a card under Cards to add it.")
                .frame(maxHeight: .infinity)
        } else {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 12)], spacing: 12) {
                    ForEach(held) { card in
                        Button { editing = card } label: { CardThumbnail(card: card).frame(height: 230) }
                            .buttonStyle(.plain)
                            .contextMenu { ShelfMenu(cards: [card.id], current: shelfID.map { .shelf($0) } ?? .favorites) }
                    }
                }
                .padding(12)
            }
        }
    }
}

/// Name of a folder and, for a smart one, what it looks for.
struct ShelfSheet: View {
    @State var shelf: Shelf
    let saved: (UUID) -> Void

    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss

    private var rule: Binding<DocumentRule> {
        Binding(get: { shelf.rule ?? DocumentRule() }, set: { shelf.rule = $0 })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Folder").font(Theme.display(17))
            Form {
                TextField("Name", text: $shelf.name)
                Toggle("Smart folder, filled by rules", isOn: Binding(get: { shelf.isSmart },
                                                                      set: { shelf.rule = $0 ? DocumentRule() : nil }))
                if shelf.isSmart {
                    picker("Type", rule.kind, DocumentKind.allCases, \.title)
                    Picker("Box or pack", selection: rule.product) {
                        Text("Any").font(Theme.row).tag(String?.none)
                        ForEach(products, id: \.self) { Text(term($0)).font(Theme.row).tag(String?.some($0)) }
                    }
                    picker("Language", rule.language, DocumentLanguage.allCases, \.title)
                    picker("Origin", rule.origin, DocumentOrigin.allCases, \.title)
                    picker("Contains", rule.contains, DocumentContent.allCases, \.title)
                    TextField("Name, tag or note has", text: rule.text)
                    Text("\(store.db.documents.filter(shelf.holds).count) documents").foregroundStyle(.secondary)
                }
            }
            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Save") {
                    shelf.name = shelf.name.trimmingCharacters(in: .whitespaces)
                    if let index = store.db.shelves.firstIndex(where: { $0.id == shelf.id }) {
                        store.db.shelves[index] = shelf
                    } else {
                        store.db.shelves.append(shelf)
                    }
                    saved(shelf.id)
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(shelf.name.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .padding()
        .frame(width: 460)
    }

    private var products: [String] {
        Set(store.db.documents.map(\.properties.product)).filter { !$0.isEmpty }
            .sorted { DocumentProperties.order(of: $0) < DocumentProperties.order(of: $1) }
    }

    private func picker<Value: Hashable & Identifiable>(_ title: LocalizedStringKey, _ selection: Binding<Value?>,
                                                        _ values: [Value], _ name: KeyPath<Value, String>) -> some View {
        Picker(title, selection: selection) {
            Text("Any").font(Theme.row).tag(Value?.none)
            ForEach(values) { Text($0[keyPath: name]).font(Theme.row).tag(Value?.some($0)) }
        }
    }
}
