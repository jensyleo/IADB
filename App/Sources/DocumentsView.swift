//
//  DocumentsView.swift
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
import PDFKit
import SwiftUI
import UniformTypeIdentifiers

/// The user's PDFs: the rulebooks, the manuals box by box, or everything.
struct DocumentsView: View {
    enum Scope: Equatable { case rules, manuals, all, favorites, shelf(UUID) }
    enum Grouping: String, CaseIterable {
        case folder, kind, product, language

        var title: LocalizedStringKey {
            switch self {
            case .folder: "Folder"
            case .kind: "Type"
            case .product: "Box or pack"
            case .language: "Language"
            }
        }
    }

    let scope: Scope

    @Environment(Store.self) private var store
    @State private var importing = false
    @State private var selection: Set<UUID> = []
    @State private var pendingDelete: PDFRecord?
    @State private var editing: Edited?
    @State private var newShelf: Shelf?
    @State private var query = ""
    @State private var language: DocumentLanguage?
    @State private var kind: DocumentKind?
    @State private var origin: DocumentOrigin?
    @AppStorage("allDocumentsGrouping") private var grouping = Grouping.product
    /// The document being read, over the covers.
    @State private var reading: UUID?
    @State private var replacing: PDFRecord?
    @AppStorage("onlyMine") private var onlyMine = false
    @State private var box: String?
    @State private var sheet: DocumentSheet?
    @State private var mode: GameMode?
    @AppStorage("oneDocumentEach") private var oneEach = false

    private var filtered: Bool {
        language != nil || origin != nil || box != nil || sheet != nil || mode != nil || !query.isEmpty
    }

    /// The rulebooks and the box manuals offer the same menus.
    private var filterable: Bool { scope == .rules || scope == .manuals }

    /// Whether a document belongs to this screen, before any of its menus narrows them.
    private func listed(_ properties: DocumentProperties) -> Bool {
        switch scope {
        case .rules: [.rulebook, .reference, .campaign].contains(properties.kind)
        case .manuals: !properties.product.isEmpty && properties.kind != .scenery
        case .all, .favorites, .shelf: true
        }
    }

    private struct Edited: Identifiable {
        let id = UUID()
        let documents: Set<UUID>
    }

    private struct Group_: Identifiable {
        let id: String
        let order: (Int, String)
        var records: [(record: PDFRecord, properties: DocumentProperties)]
    }

    private var used: Grouping {
        switch scope {
        case .rules: .kind
        case .manuals: .product
        case .all: grouping
        case .favorites, .shelf: .kind
        }
    }

    private func groups() -> [Group_] {
        var result: [String: Group_] = [:]
        // Folders are the user's own choice, so the collection filter leaves them whole.
        var filtersMine: Bool { if case .shelf = scope { false } else { scope != .favorites } }
        let mine = onlyMine && filtersMine && !store.db.owned.isEmpty
            ? Ownership(owned: store.db.owned, products: store.catalog.products) : nil
        var records = store.db.documents
        if oneEach {
            // Chosen among what the other menus leave, so a language or origin still finds its copy.
            let spanish = Bundle.main.preferredLocalizations.first?.hasPrefix("es") == true
            let matching = records.filter {
                (language == nil || $0.properties.language == language) && (origin == nil || $0.properties.origin == origin)
            }
            let chosen = DocumentName.oneEach(matching, prefer: spanish ? .spanish : .english)
            records = records.filter { chosen.contains($0.id) }
        }
        for record in records {
            let properties = record.properties
            guard listed(properties) else { continue }
            switch scope {
            case .favorites where !store.db.favorites.holds(record): continue
            case .shelf(let id) where store.db.shelves.first(where: { $0.id == id })?.holds(record) != true: continue
            default: break
            }
            if mine?.covers(product: properties.product) == false { continue }
            guard language == nil || properties.language == language,
                  kind == nil || properties.kind == kind,
                  origin == nil || properties.origin == origin,
                  box == nil || properties.product == box,
                  sheet == nil || DocumentName.sheet(record) == sheet,
                  mode == nil || properties.mode == mode || properties.mode == .both,
                  query.isEmpty || record.name.localizedStandardContains(query)
                    || (store.documentNames[record.id] ?? "").localizedStandardContains(query)
                    || properties.product.localizedStandardContains(query)
                    || term(properties.product).localizedStandardContains(query)
                    || properties.notes.localizedStandardContains(query)
                    || properties.tags.contains(where: { $0.localizedStandardContains(query) })
                    || (record.folder ?? "").localizedStandardContains(query)
            else { continue }
            let title: String
            var order = (0, "")
            switch used {
            case .folder:
                // The imported folder itself says nothing; the end of the path does.
                let folder = record.folder ?? String(localized: "My Documents")
                title = folder.split(separator: "/").suffix(2).joined(separator: " › ")
                order = (0, folder)
            case .kind:
                title = properties.kind.title
                order = (DocumentKind.allCases.firstIndex(of: properties.kind) ?? 0, "")
            case .product:
                title = properties.product.isEmpty ? String(localized: "No box") : term(properties.product)
                order = DocumentProperties.order(of: properties.product)
            case .language:
                title = properties.language.title
                order = (0, title)
            }
            result["\(order)\(title)", default: Group_(id: "\(order)\(title)", order: (order.0, order.1 + title), records: [])]
                .records.append((record, properties))
        }
        return result.values
            .map { group in
                var sorted = group
                let names = store.documentNames
                sorted.records.sort { (names[$0.record.id] ?? "").localizedStandardCompare(names[$1.record.id] ?? "") == .orderedAscending }
                return sorted
            }
            .sorted { $0.order.0 != $1.order.0 ? $0.order.0 < $1.order.0 : $0.order.1.localizedStandardCompare($1.order.1) == .orderedAscending }
    }

    @ViewBuilder
    private var filterMenus: some View {
        let present = store.db.documents.filter { listed($0.properties) }
        let boxes = Set(present.map(\.properties.product))
            .sorted { DocumentProperties.order(of: $0) < DocumentProperties.order(of: $1) }
        let sheets = Set(present.compactMap { DocumentName.sheet($0) })
        HStack(spacing: 4) {
            Picker("Box or pack", selection: $box) {
                Text("Any box").font(Theme.row).tag(String?.none)
                ForEach(boxes, id: \.self) { name in
                    Text(name.isEmpty ? String(localized: "No box") : term(name)).font(Theme.row).tag(String?.some(name))
                }
            }
            Picker("Game mode", selection: $mode) {
                Text("Any mode").font(Theme.row).tag(GameMode?.none)
                ForEach([GameMode.campaign, .skirmish]) { Text($0.title).font(Theme.row).tag(GameMode?.some($0)) }
            }
        }
        .labelsHidden()
        Picker("Document", selection: $sheet) {
            Text("Any document").font(Theme.row).tag(DocumentSheet?.none)
            ForEach(DocumentSheet.allCases.filter(sheets.contains)) { Text($0.title).font(Theme.row).tag(DocumentSheet?.some($0)) }
        }
        .labelsHidden()
        Toggle("One version of each", isOn: $oneEach)
            .help("Hides repeated editions, translations and scans, keeping the official one in your language")
    }

    var body: some View {
        let shown = groups()
        let gaps = LanguageGaps(store.db.documents)
        covers(shown, gaps)
        .toolbar {
            Button("Import PDF", systemImage: "plus") { importing = true }
        }
        .sheet(item: $editing) { PropertiesSheet(ids: $0.documents) }
        // A second importer needs a view of its own.
        .background {
            Color.clear.fileImporter(isPresented: Binding(get: { replacing != nil }, set: { if !$0 { replacing = nil } }),
                                     allowedContentTypes: [.pdf]) { [replacing] result in
                if let replacing, let url = try? result.get() { store.replaceFile(of: replacing, with: url) }
            }
        }
        .sheet(item: $newShelf) { ShelfSheet(shelf: $0) { _ in } }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.pdf], allowsMultipleSelection: true) { result in
            do {
                let before = store.db.documents.count
                for url in try result.get() { store.importPDF(at: url) }
                if store.db.documents.count > before, let last = store.db.documents.last { selection = [last.id]; reading = last.id }
            } catch {
                store.errorMessage = error.localizedDescription
            }
        }
        .confirmationDialog("Delete “\(pendingDelete.flatMap { store.documentNames[$0.id] } ?? "")”?",
                            isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }),
                            presenting: pendingDelete) { record in
            Button("Delete", role: .destructive) {
                selection.remove(record.id)
                if reading == record.id { reading = nil }
                store.delete(record)
            }
        } message: { _ in
            Text("The copy stored in IADB is removed. Your original file and the cards already cut out are kept.")
        }
    }

    /// Every document, seen by its cover. A click opens it; a command click picks several.
    @ViewBuilder
    private func covers(_ shown: [Group_], _ gaps: LanguageGaps) -> some View {
        if let record = store.db.documents.first(where: { $0.id == reading }) {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Button("Back to the covers", systemImage: "chevron.left") { reading = nil }
                        .keyboardShortcut(.cancelAction)
                    Text(store.documentNames[record.id] ?? record.name).font(Theme.row).lineLimit(1)
                    Spacer()
                    Button("Edit Properties…") { editing = Edited(documents: [record.id]) }
                }
                .padding([.horizontal, .top], 8)
                DocumentDetail(record: record).id(record.id)
            }
        } else {
            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    TextField("Search", text: $query).frame(maxWidth: 260)
                        .onExitCommand { query = "" }
                    Group {
                        Picker("Language", selection: $language) {
                            Text("Any language").font(Theme.row).tag(DocumentLanguage?.none)
                            ForEach(DocumentLanguage.allCases) { Text($0.title).font(Theme.row).tag(DocumentLanguage?.some($0)) }
                        }
                        Picker("Origin", selection: $origin) {
                            Text("Any origin").font(Theme.row).tag(DocumentOrigin?.none)
                            ForEach(DocumentOrigin.allCases) { Text($0.title).font(Theme.row).tag(DocumentOrigin?.some($0)) }
                        }
                        if scope == .all {
                            Picker("Type", selection: $kind) {
                                Text("Any type").font(Theme.row).tag(DocumentKind?.none)
                                ForEach(DocumentKind.allCases) { Text($0.title).font(Theme.row).tag(DocumentKind?.some($0)) }
                            }
                        }
                    }
                    .labelsHidden()
                    .fixedSize()
                    Spacer(minLength: 0)
                }
                HStack(spacing: 8) {
                    if filterable {
                        filterMenus.fixedSize()
                    } else {
                        if scope == .all {
                            Picker("Group by", selection: $grouping) {
                                ForEach(Grouping.allCases, id: \.self) { Text($0.title).font(Theme.row).tag($0) }
                            }
                            .fixedSize()
                        }
                        Toggle("One version of each", isOn: $oneEach)
                            .help("Hides repeated editions, translations and scans, keeping the official one in your language")
                    }
                    if !store.db.owned.isEmpty, scope == .all || filterable { Toggle("Only mine", isOn: $onlyMine) }
                    if filterable, filtered {
                        Button("Clear Filters") {
                            query = ""
                            language = nil
                            origin = nil
                            box = nil
                            sheet = nil
                            mode = nil
                        }
                    }
                    if scope == .all, language != nil || kind != nil || origin != nil || !query.isEmpty {
                        Button("Save as Smart Folder…", systemImage: "folder.badge.plus") {
                            var rule = DocumentRule()
                            rule.language = language
                            rule.kind = kind
                            rule.origin = origin
                            rule.text = query
                            newShelf = Shelf(name: "", rule: rule)
                        }
                    }
                    Spacer()
                    Text("\(shown.reduce(0) { $0 + $1.records.count }) documents").font(Theme.caption).foregroundStyle(.secondary)
                    if !selection.isEmpty {
                        Button("Edit Properties…") { editing = Edited(documents: selection) }
                    }
                }
                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 170), spacing: 14, alignment: .top)], alignment: .leading, spacing: 14) {
                        ForEach(shown) { group in
                            SwiftUI.Section {
                                ForEach(group.records, id: \.record.id) { entry in
                                    cover(entry.record, entry.properties, missing: gaps.missing(for: entry.properties))
                                }
                            } header: {
                                Text(title(of: group)).sectionTitle()
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(.top, 8)
                            }
                        }
                    }
                    .padding(.bottom, 12)
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func cover(_ record: PDFRecord, _ properties: DocumentProperties, missing: DocumentLanguage?) -> some View {
        let name = store.documentNames[record.id] ?? record.name
        let lack = missing.map { String(localized: "Missing in \($0.title)") }
        return Button {
            if NSEvent.modifierFlags.contains(.command) {
                selection.formSymmetricDifference([record.id])
            } else {
                selection = []
                reading = record.id
            }
        } label: {
            DocumentCover(url: store.pdfURL(record),
                          // The number that tells two copies apart adds nothing under their covers.
                          title: name.replacingOccurrences(of: " · [0-9]+$", with: "", options: .regularExpression),
                          detail: [properties.kind.title, properties.origin.title].filter { !$0.isEmpty }.joined(separator: " · "),
                          language: properties.language == .spanish ? "ES" : "EN",
                          missing: missing != nil,
                          selected: selection.contains(record.id),
                          size: record.byteSize)
        }
        .buttonStyle(.plain)
        .help([record.name, lack].compactMap(\.self).joined(separator: "\n"))
        .accessibilityLabel(name)
        .contextMenu {
            let ids = selection.contains(record.id) ? selection : [record.id]
            Button("Edit Properties…") { editing = Edited(documents: ids) }
            Divider()
            ShelfMenu(documents: ids, current: currentShelf)
            Divider()
            if ids.count == 1 {
                Button("Replace File…") { replacing = record }
                Button("Delete…", role: .destructive) { pendingDelete = record }
            }
        }
    }

    /// The hand-filled folder being shown, so documents can be taken out of it.
    private var currentShelf: ShelfRef? {
        switch scope {
        case .favorites: .favorites
        case .shelf(let id): .shelf(id)
        default: nil
        }
    }

    private func title(of group: Group_) -> String {
        guard let first = group.records.first else { return "" }
        switch used {
        case .folder:
            return (first.record.folder ?? String(localized: "My Documents")).split(separator: "/").suffix(2).joined(separator: " › ")
        case .kind: return first.properties.kind.title
        case .product: return first.properties.product.isEmpty ? String(localized: "No box") : term(first.properties.product)
        case .language: return first.properties.language.title
        }
    }
}
