//
//  SkirmishMapsView.swift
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

/// The skirmish maps of the library, those in the language of the interface first.
struct SkirmishMapsView: View {
    @Environment(Store.self) private var store
    @State private var maps: [SkirmishMap] = []
    @State private var query = ""
    @State private var opened: Card?

    var body: some View {
        let shown = maps.filter { query.isEmpty || $0.title.localizedStandardContains(query) }
        let spanishFirst = Bundle.main.preferredLocalizations.first?.hasPrefix("es") == true
        VStack(spacing: 8) {
            TextField("Search", text: $query)
            if maps.isEmpty {
                EmptyNotice(title: "No Maps Yet", symbol: "map", detail: "Import a folder of skirmish maps.")
                    .frame(maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 12) {
                        ForEach([spanishFirst, !spanishFirst], id: \.self) { spanish in
                            let group = shown.filter { $0.isSpanish == spanish }
                            if !group.isEmpty {
                                Text(spanish ? "Spanish" : "English").sectionTitle()
                                LazyVGrid(columns: [GridItem(.adaptive(minimum: 160), spacing: 12)], spacing: 12) {
                                    ForEach(group) { cell($0) }
                                }
                            }
                        }
                    }
                    .padding(8)
                }
            }
        }
        .onChange(of: store.db.cards, initial: true) { maps = SkirmishMap.list(store.db.cards) }
        .sheet(item: $opened) { LookView(card: $0) }
    }

    private func cell(_ map: SkirmishMap) -> some View {
        Button { opened = store.card(map.id) } label: {
            VStack(spacing: 4) {
                if let image = store.image(for: map.id) {
                    Image(nsImage: image).resizable().scaledToFit().frame(height: 200)
                }
                Text(map.title).font(Theme.caption).lineLimit(2).multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(map.title))
    }
}
