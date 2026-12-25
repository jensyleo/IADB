//
//  TilesView.swift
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

/// The map tiles kept in the "tiles" folder of the library, box by box.
struct TilesView: View {
    @Environment(Store.self) private var store
    @State private var names: [String] = []
    @State private var side = "a"
    @State private var page = "tiles"
    @State private var opened: Tile?
    @AppStorage("onlyMine") private var onlyMine = false

    private struct Tile: Identifiable {
        /// File name without the side, such as "core-set-01".
        let id: String
        let box: String
        let number: String

        /// The code printed on the tile: its number and the face that is up.
        func code(_ side: String) -> String { number + side.uppercased() }
    }

    private static let boxes: [(slug: String, name: String)] = [
        ("core-set", "Core Box"), ("twin-shadows", "Twin Shadows"), ("return-to-hoth", "Return to Hoth"),
        ("the-bespin-gambit", "The Bespin Gambit"), ("jabbas-realm", "Jabba's Realm"),
        ("heart-of-the-empire", "Heart of the Empire"), ("tyrants-of-lothal", "Tyrants of Lothal"),
    ]

    var body: some View {
        let mine = onlyMine && !store.db.owned.isEmpty
            ? Ownership(owned: store.db.owned, products: store.catalog.products) : nil
        VStack(spacing: 8) {
            Segments(title: "Page", selection: $page, options: [("tiles", "Tiles"), ("maps", "Skirmish Maps")])
            if page == "maps" {
                SkirmishMapsView()
            } else {
            HStack {
                Segments(title: "Side", selection: $side, options: [("a", "Side A"), ("b", "Side B")])
                Spacer()
                if !store.db.owned.isEmpty { Toggle("Only mine", isOn: $onlyMine) }
            }
            if names.isEmpty {
                EmptyNotice(title: "No Tiles Yet", symbol: "map", detail: "Put your tile images in the “tiles” folder of the library.")
                    .frame(maxHeight: .infinity)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 12) {
                        ForEach(Self.boxes.filter { mine?.covers(product: $0.name) != false }, id: \.slug) { box in
                            let tiles = tiles(of: box.slug, name: box.name)
                            if !tiles.isEmpty {
                                Text(term(box.name)).sectionTitle()
                                LazyVGrid(columns: [GridItem(.adaptive(minimum: 120), spacing: 10)], spacing: 10) {
                                    ForEach(tiles) { cell($0) }
                                }
                            }
                        }
                    }
                    .padding(8)
                }
            }
            }
        }
        .padding()
        .onAppear { names = store.tileNames() }
        .sheet(item: $opened) { tile in
            VStack(spacing: 12) {
                Text("\(term(tile.box)) · \(tile.code(side))").font(Theme.display(17))
                if let image = store.tile("\(tile.id)-\(side)", pixels: 1600) {
                    Image(nsImage: image).resizable().interpolation(.high).scaledToFit()
                }
                HStack {
                    Button("Turn Over") { side = side == "a" ? "b" : "a" }
                    Button("Done") { opened = nil }.keyboardShortcut(.defaultAction)
                    .closesOnEscape { opened = nil }
                }
            }
            .padding()
            .frame(width: 640, height: 640)
        }
    }

    private func tiles(of slug: String, name: String) -> [Tile] {
        names.filter { $0.hasPrefix(slug + "-") && $0.hasSuffix("-a") }.sorted().map { file in
            let id = String(file.dropLast(2))
            return Tile(id: id, box: name, number: String(id.dropFirst(slug.count + 1)))
        }
    }

    private func cell(_ tile: Tile) -> some View {
        Button { opened = tile } label: {
            VStack(spacing: 4) {
                if let image = store.tile("\(tile.id)-\(side)", pixels: 300) {
                    Image(nsImage: image).resizable().scaledToFit().frame(height: 110)
                }
                Text(tile.code(side)).font(Theme.callout.bold()).textSelection(.enabled)
            }
            .frame(maxWidth: .infinity)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("\(term(tile.box)) · \(tile.code(side))"))
    }
}
