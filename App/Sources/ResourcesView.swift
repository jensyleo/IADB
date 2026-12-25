//
//  ResourcesView.swift
//  IADB
//
//  Copyright (C) 2026 jensyleo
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

/// The links the player wants at hand: those of the catalog and the ones added here.
/// Where the content of the app comes from is listed in the Help.
struct ResourcesView: View {
    @Environment(Store.self) private var store
    @State private var query = ""
    @State private var adding = false
    @State private var pendingDelete: CatalogResource?

    private struct Item: Identifiable {
        let resource: CatalogResource
        let mine: Bool
        var id: String { "\(mine) \(resource.url)" }
    }

    /// The order of the known groups; any other goes after them.
    private static let order = ["Official Rules", "Tools", "Community", "Campaign", "Fan Content"]

    private static func symbol(_ group: String) -> String {
        switch group {
        case "Official Rules": "book.fill"
        case "Tools": "wrench.and.screwdriver.fill"
        case "Community": "person.3.fill"
        case "Campaign": "map.fill"
        case "Fan Content": "heart.fill"
        case "My Links": "star.fill"
        default: "link"
        }
    }

    /// Groups and notes of the catalog are written in English and translated like the rest of the app.
    /// What the player types has no translation and shows as it is.
    private static func shown(_ text: String) -> String {
        String(localized: String.LocalizationValue(text))
    }

    private var groups: [(name: String, items: [Item])] {
        // Shared Google Drive folders and sheets of the catalog are not shown; they stay in the library.
        let catalog = store.catalog.resources
            .filter { !["drive.google.com", "docs.google.com"].contains(URL(string: $0.url)?.host()) }
            .map { Item(resource: $0, mine: false) }
        let q = query.trimmingCharacters(in: .whitespaces)
        let items = (catalog + store.db.links.map { Item(resource: $0, mine: true) }).filter { item in
            q.isEmpty || [Self.shown(item.resource.title), Self.shown(item.resource.group), Self.shown(item.resource.note), item.resource.url]
                .contains { $0.localizedStandardContains(q) }
        }
        return Dictionary(grouping: items) { $0.mine ? "My Links" : $0.resource.group }
            .map { (name: $0.key, items: $0.value) }
            .sorted { rank($0.name) == rank($1.name) ? $0.name < $1.name : rank($0.name) < rank($1.name) }
    }

    private func rank(_ group: String) -> Int {
        group == "My Links" ? -1 : Self.order.firstIndex(of: group) ?? Self.order.count
    }

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                TextField("Search", text: $query).frame(maxWidth: 320)
                Spacer()
                Button("Add Link…", systemImage: "plus") { adding = true }
            }
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 250), spacing: 12, alignment: .top)], alignment: .leading, spacing: 12) {
                    ForEach(groups, id: \.name) { group in
                        SwiftUI.Section {
                            ForEach(group.items) { card($0, symbol: Self.symbol(group.name)) }
                        } header: {
                            Text(Self.shown(group.name)).sectionTitle()
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.top, 8)
                        }
                    }
                }
                .padding(.bottom, 12)
            }
        }
        .padding(12)
        .sheet(isPresented: $adding) { LinkSheet() }
        .confirmationDialog("Delete “\(pendingDelete?.title ?? "")”?",
                            isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }),
                            presenting: pendingDelete) { resource in
            Button("Delete", role: .destructive) { store.db.links.removeAll { $0.url == resource.url } }
        }
    }

    @ViewBuilder private func card(_ item: Item, symbol: String) -> some View {
        let resource = item.resource
        if let url = URL(string: resource.url) {
            Link(destination: url) {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: symbol).font(.title2).foregroundStyle(Theme.accent).frame(width: 30)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(Self.shown(resource.title)).font(Theme.row).lineLimit(2, reservesSpace: true)
                        Text(resource.note.isEmpty ? url.host() ?? resource.url : Self.shown(resource.note))
                            .font(Theme.caption).foregroundStyle(.secondary).lineLimit(2, reservesSpace: true)
                    }
                    .multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                }
                .padding(12)
                .background(.black.opacity(0.4), in: .rect(cornerRadius: 10))
                .contentShape(.rect)
                .lettered()
            }
            .buttonStyle(.plain)
            .help(resource.url)
            .contextMenu {
                Button("Copy Address") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(resource.url, forType: .string)
                }
                if item.mine {
                    Button("Delete…", role: .destructive) { pendingDelete = resource }
                }
            }
        }
    }
}

private struct LinkSheet: View {
    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var address = ""
    @State private var note = ""

    /// Only web addresses: a link must not open files or run another app.
    private var url: String? {
        let typed = address.trimmingCharacters(in: .whitespaces)
        let full = typed.contains("://") ? typed : "https://" + typed
        guard let url = URL(string: full), ["http", "https"].contains(url.scheme?.lowercased()),
              url.host()?.contains(".") == true else { return nil }
        return full
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Add Link").sectionTitle()
            TextField("Name", text: $title)
            TextField("Address", text: $address)
            TextField("Note", text: $note)
            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Add") {
                    guard let url else { return }
                    store.db.links.removeAll { $0.url == url }
                    store.db.links.append(CatalogResource(title: title.trimmingCharacters(in: .whitespaces), url: url, note: note))
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(url == nil || title.trimmingCharacters(in: .whitespaces).isEmpty)
            }
        }
        .padding(18)
        .frame(width: 420)
    }
}
