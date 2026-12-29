//
//  CollectionView.swift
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

/// The boxes and packs the user has, shown as a display case. Lists elsewhere can be narrowed to them.
struct CollectionView: View {
    @Environment(Store.self) private var store
    @AppStorage("onlyMine") private var onlyMine = false
    @State private var shown = "all"
    @State private var art: [String: NSImage] = [:]
    @State private var enlarged: CatalogProduct?
    @State private var removing: Set<String>?

    private static let kinds: [(type: String, title: LocalizedStringKey)] = [
        ("Core Game", "Core box"), ("Expansion", "Expansions"), ("Ally Pack", "Ally packs"),
        ("Villain Pack", "Villain packs"), ("Skirmish Map Mat", "Skirmish map mats"), ("Accessory", "Accessories"),
        ("App", "Apps"),
    ]

    var body: some View {
        let products = store.catalog.products
        if products.isEmpty {
            EmptyNotice(title: "No Catalog Yet", symbol: "checklist", detail: "Press Import Files and choose a folder with catalog JSON files.")
        } else {
            let have = products.count { owns($0) }
            let units = products.reduce(0) { $0 + store.db.copies(of: $1.name) }
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("You have \(have) of \(products.count)").starTitle(21)
                    ProgressView(value: Double(have), total: Double(products.count))
                        .tint(Theme.accent).frame(maxWidth: 220)
                        .accessibilityHidden(true)
                    if units > have {
                        Text("\(units) units with copies").font(Theme.callout).foregroundStyle(.secondary)
                    }
                    Spacer()
                    Toggle("Show only what I have", isOn: $onlyMine).disabled(store.db.owned.isEmpty)
                }
                if store.db.owned.isEmpty {
                    Text("Click a box or pack to mark that you have it.").font(Theme.callout).foregroundStyle(.secondary)
                }
                Segments(title: "Show", selection: $shown, options: [("all", "All"), ("mine", "In my collection"), ("missing", "Missing")])
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 18) {
                        ForEach(Self.kinds, id: \.type) { section($0.type, title: $0.title) }
                    }
                    .padding(.vertical, 8)
                }
            }
            .padding()
            .onChange(of: store.dataVersion, initial: true) { loadArt() }
            .confirmationDialog("Remove this group from your collection?",
                                isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } })) {
                Button("Remove", role: .destructive) { for product in store.catalog.products where removing?.contains(product.name) == true { set(0, of: product) } }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("The number of copies you recorded will be lost.")
            }
            .sheet(item: $enlarged) { product in
                VStack(spacing: 12) {
                    Text(term(product.name)).font(Theme.display(17))
                    if let image = art[product.id] {
                        Image(nsImage: image).resizable().interpolation(.high).scaledToFit()
                    }
                    HStack {
                        copyStepper(product)
                        Spacer()
                        Button("Done") { enlarged = nil }.keyboardShortcut(.defaultAction)
                            .closesOnEscape { enlarged = nil }
                    }
                }
                .padding()
                .frame(width: 640, height: 640)
            }
        }
    }

    private func owns(_ product: CatalogProduct) -> Bool { store.db.owned.contains(product.name) }

    /// The core box comes with two figure packs, the only ones the catalog has without a code.
    private func set(_ count: Int, of product: CatalogProduct) {
        let packs = product.type == "Core Game"
            ? store.catalog.products.filter { $0.code.isEmpty && $0.type.hasSuffix("Pack") }.map(\.name) : []
        store.db.setCopies(count, of: product.name, including: packs)
    }

    private func copyStepper(_ product: CatalogProduct) -> some View {
        let count = store.db.copies(of: product.name)
        return Stepper(value: Binding(get: { count }, set: { set($0, of: product) }), in: 0...99) {
            Text("Copies: \(count)").font(Theme.callout.monospacedDigit())
        }
        .fixedSize()
        .accessibilityLabel(Text(verbatim: term(product.name)))
        .accessibilityValue(Text("Copies: \(count)"))
    }

    @ViewBuilder
    private func section(_ type: String, title: LocalizedStringKey) -> some View {
        let items = store.catalog.products.filter { $0.type == type }.sorted { ($0.wave, $0.code) < ($1.wave, $1.code) }
        let visible = items.filter { shown == "all" || owns($0) == (shown == "mine") }
        if !visible.isEmpty {
            let names = Set(items.map(\.name))
            HStack {
                Text(title).sectionTitle()
                Text(verbatim: "\(items.count { owns($0) })/\(items.count)").font(Theme.callout.bold()).foregroundStyle(Theme.accent)
                Spacer()
                Button("All") { for product in items where !owns(product) { set(1, of: product) } }
                Button("None") { removing = names }
                    .disabled(store.db.owned.isDisjoint(with: names))
            }
            .buttonStyle(.borderless)
            .lettered()
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 150, maximum: 210), spacing: 14, alignment: .top)], spacing: 14) {
                ForEach(visible) { cell($0) }
            }
        }
    }

    private func cell(_ product: CatalogProduct) -> some View {
        let mine = owns(product)
        let details = [product.code, product.wave > 0 ? String(localized: "Wave \(product.wave)") : "", String(product.releaseDate.prefix(4))]
            .filter { !$0.isEmpty }.joined(separator: " · ")
        let count = store.db.copies(of: product.name)
        return Button { set(mine ? 0 : 1, of: product) } label: {
            VStack(spacing: 6) {
                Group {
                    if let image = art[product.id] {
                        Image(nsImage: image).resizable().interpolation(.high).scaledToFit()
                    } else {
                        Image(systemName: "shippingbox").font(.system(size: 46)).foregroundStyle(.secondary)
                    }
                }
                .frame(height: 160).frame(maxWidth: .infinity)
                .grayscale(mine ? 0 : 1).opacity(mine ? 1 : 0.7)
                Text(term(product.name)).font(Theme.callout.bold()).multilineTextAlignment(.center).lineLimit(2, reservesSpace: true)
                Text(verbatim: details).font(Theme.caption).foregroundStyle(.secondary)
                Color.clear.frame(height: 20)
            }
            .padding(10)
            .background(.white.opacity(mine ? 0.08 : 0.03), in: .rect(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(mine ? Theme.accent : .white.opacity(0.12), lineWidth: mine ? 2 : 1))
            .overlay(alignment: .topTrailing) {
                if mine {
                    HStack(spacing: 4) {
                        if count > 1 { Text(verbatim: "×\(count)").font(Theme.callout.bold()).foregroundStyle(Theme.accent) }
                        Image(systemName: "checkmark.circle.fill").font(.title2).foregroundStyle(.black, Theme.accent)
                    }
                    .padding(6)
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .overlay(alignment: .topLeading) {
            if art[product.id] != nil {
                Button { enlarged = product } label: { Image(systemName: "plus.magnifyingglass").padding(6) }
                    .buttonStyle(.plain).padding(4).help("Enlarge").accessibilityLabel(Text("Enlarge"))
            }
        }
        .accessibilityLabel(Text(verbatim: "\(term(product.name)), \(details)"))
        .accessibilityAddTraits(mine ? .isSelected : [])
        .overlay(alignment: .bottom) { copyStepper(product).controlSize(.small).opacity(mine ? 1 : 0).disabled(!mine).padding(.bottom, 6) }
    }

    /// The box picture of each product: one the user put in "components/covers", the cover among the
    /// cards, the figures cut from its rules sheet, or the picture of a map mat.
    private func loadArt() {
        let covers = ProductArt.covers(in: store.db.cards)
        let backgrounds = Backdrop.folder(in: store.root)
        let mats = Backdrop.images(in: backgrounds).filter { $0.hasPrefix("Map - ") }
        var found: [String: NSImage] = [:]
        for product in store.catalog.products {
            let key = ImageMatcher.key(product.name)
            var image = store.component("covers/\(key)") ?? covers[ProductArt.key(product.name)].flatMap { store.image(for: $0) }
            if image == nil {
                let folder = product.name.lowercased().split { !$0.isLetter && !$0.isNumber }.joined(separator: "-")
                image = store.component("\(folder)/figures")
            }
            if image == nil, product.type == "Skirmish Map Mat",
               let mat = mats.first(where: { ImageMatcher.key(String($0.dropFirst(6).prefix { $0 != "." })).hasPrefix(key) }) {
                image = NSImage(contentsOf: backgrounds.appending(path: mat))
            }
            found[product.id] = image
        }
        art = found
    }
}

/// Where the content gathered for the app comes from. Only public websites are listed.
struct WebSource: Identifiable {
    let name: String
    let address: String
    let gave: String.LocalizationValue
    var id: String { address }

    static let all = [
        WebSource(name: "cards.boardwars.eu", address: "https://cards.boardwars.eu/",
                  gave: "Card pictures and skirmish maps"),
        WebSource(name: "boardwars.eu", address: "https://boardwars.eu/ally-and-villain-packs-for-star-wars-imperial-assault/",
                  gave: "Photos of painted figures for the Wave 11 packs, by hobbyists of BoardGameGeek"),
        WebSource(name: "lvisintini/imperial-assault-data", address: "https://github.com/lvisintini/imperial-assault-data",
                  gave: "Card and component data, map tiles, mission and epilogue cards"),
        WebSource(name: "Asmodee", address: "https://cdn.svc.asmodee.net/production-asmodeees/uploads/2025/01/SWI01ES_Learn-to-Play_ES_RED.pdf",
                  gave: "Official rules in Spanish"),
        WebSource(name: "Fantasy Flight Games", address: "https://www.fantasyflightgames.com/",
                  gave: "Official rulebooks and rules sheets in English"),
        WebSource(name: "Mundo Imperial Assault", address: "https://telegra.ph/Recursos-para-Imperial-Assault-06-01",
                  gave: "Index of community resources, shared in its Telegram group"),
        WebSource(name: "Steam: Legends of the Alliance", address: "https://store.steampowered.com/app/703980/",
                  gave: "Cover of the companion app"),
        WebSource(name: "Steam Workshop: Imperial Assault Skirmish", address: "https://steamcommunity.com/sharedfiles/filedetails/?id=2058709108",
                  gave: "Painted figures and sounds of the Tabletop Simulator mod"),
        WebSource(name: "Steam Workshop: Imperial Assault Campaign", address: "https://steamcommunity.com/sharedfiles/filedetails/?id=2031812602",
                  gave: "Painted figures and tokens of the Tabletop Simulator mod"),
        WebSource(name: "VASSAL: Star Wars Imperial Assault", address: "https://vassalengine.org/wiki/Module:Star_Wars:_Imperial_Assault",
                  gave: "Dice and attack sounds"),
        WebSource(name: "Kenney: Casino Audio", address: "https://kenney.nl/assets/casino-audio",
                  gave: "Dice sounds (CC0)"),
        WebSource(name: "GlowPuff/ImperialCommander2", address: "https://github.com/GlowPuff/ImperialCommander2",
                  gave: "Mission, reward and item texts, also in Spanish"),
        WebSource(name: "skirmishgames/Star-Wars-Imperial-Assault", address: "https://github.com/skirmishgames/Star-Wars-Imperial-Assault",
                  gave: "Map tiles, figures and markers"),
        WebSource(name: "Imperial Assault Data", address: "https://lvisintini.github.io/imperial-assault-data/",
                  gave: "Web browser for that card and component data"),
        WebSource(name: "boardwars.eu: skirmish maps", address: "https://boardwars.eu/ia-maps/",
                  gave: "Printable skirmish maps"),
        WebSource(name: "Imperial Assault Toolkit", address: "https://swia.skirmishgames.app/",
                  gave: "Community cards from the IA Continuity Project (unofficial)"),
        WebSource(name: "FFG Forum Archive", address: "https://ffg-forum-archive.entropicdreams.com/topic/253553-imperial-assault-printable-skirmish-map-project/",
                  gave: "Forum thread of the printable skirmish map project"),
        WebSource(name: "LibHunt: imperial-assault", address: "https://www.libhunt.com/topic/imperial-assault",
                  gave: "List of software projects about the game"),
        WebSource(name: "nickv2002/Imperial-Assault-Skirmish-Map-Project", address: "https://github.com/nickv2002/Imperial-Assault-Skirmish-Map-Project",
                  gave: "Print sheets of the skirmish maps"),
        WebSource(name: "GitHub: star-wars-imperial-assault", address: "https://github.com/topics/star-wars-imperial-assault",
                  gave: "GitHub projects about the game"),
        WebSource(name: "Table Talks (YouTube)", address: "https://www.youtube.com/watch?v=eQ6naozvsLo",
                  gave: "Pictures of the Luke Skywalker and Darth Vader packs"),
        WebSource(name: "eBay", address: "https://www.ebay.com/itm/177107280100",
                  gave: "Photos of the core box"),
        WebSource(name: "Miniature Market", address: "https://www.miniaturemarket.com",
                  gave: "Box and pack pictures"),
        WebSource(name: "Asmodee Canada", address: "https://shop.asmodee.ca",
                  gave: "Box and pack pictures"),
        WebSource(name: "Board Game Bliss", address: "https://www.boardgamebliss.com",
                  gave: "Box, pack and map pictures"),
        WebSource(name: "Game Nerdz", address: "https://www.gamenerdz.com",
                  gave: "Box and pack pictures"),
        WebSource(name: "The Dork Den", address: "https://thedorkden.com",
                  gave: "Skirmish map pictures"),
        WebSource(name: "401 Games", address: "https://store.401games.ca",
                  gave: "Skirmish map pictures"),
    ]
}
