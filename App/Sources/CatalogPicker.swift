//
//  CatalogPicker.swift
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

/// Button that opens a searchable list of catalog entries and reports the chosen one.
struct CatalogPicker: View {
    let onPick: (CatalogEntry) -> Void

    @Environment(Store.self) private var store
    @State private var presented = false
    @State private var query = ""

    var body: some View {
        Button("Choose from Catalog…") {
            query = ""
            presented = true
        }
        .fixedSize()
        .disabled(store.catalog.entries.isEmpty)
        .help(store.catalog.entries.isEmpty ? "Import a catalog first." : "Fill in the card from the catalog.")
        .popover(isPresented: $presented) { list }
    }

    private var list: some View {
        let matches = store.catalog.entries
            .filter { $0.matches(query) }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
        return VStack(spacing: 6) {
            TextField("Search", text: $query)
            List(matches) { entry in
                Button {
                    onPick(entry)
                    presented = false
                } label: {
                    VStack(alignment: .leading) {
                        Text(shownName(entry.displayName))
                        Text([entry.category.title, ([entry.group] + entry.traits).filter { !$0.isEmpty }.map(term).joined(separator: ", ")].filter { !$0.isEmpty }.joined(separator: " · "))
                            .font(Theme.caption).foregroundStyle(.secondary).lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .lettered()
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(10)
        .frame(width: 340, height: 360)
    }
}

/// Numbers the catalog knows about a card, as one line.
struct CatalogFacts: View {
    let catalogID: String?

    @Environment(Store.self) private var store

    var body: some View {
        if let entry = store.catalog.entries.first(where: { $0.id == catalogID }) {
            let line = entry.facts
            LabeledContent("Catalog") {
                Text(line.isEmpty ? shownName(entry.displayName) : "\(shownName(entry.displayName)) · \(line)")
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
