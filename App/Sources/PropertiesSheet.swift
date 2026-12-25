//
//  PropertiesSheet.swift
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

/// Classifies one document, or several at once: only what is changed is applied to them.
struct PropertiesSheet: View {
    let ids: Set<UUID>

    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var kind: DocumentKind?
    @State private var product: String?
    @State private var language: DocumentLanguage?
    @State private var origin: DocumentOrigin?
    @State private var mode: GameMode?
    @State private var contents: Set<DocumentContent> = []
    @State private var tags = ""
    @State private var notes = ""
    @State private var loaded = false

    private var one: PDFRecord? {
        ids.count == 1 ? store.db.documents.first { ids.contains($0.id) } : nil
    }

    private var products: [String] {
        let used = Set(store.db.documents.map(\.properties.product))
        return Set(DocumentProperties.boxes + used).filter { !$0.isEmpty }
            .sorted { DocumentProperties.order(of: $0) < DocumentProperties.order(of: $1) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(one.flatMap { store.documentNames[$0.id] } ?? String(localized: "\(ids.count) documents selected")).font(Theme.display(17)).lineLimit(2)
            Form {
                picker("Type", $kind, DocumentKind.allCases, \.title)
                Picker("Box or pack", selection: $product) {
                    if one == nil { Text("Keep as is").font(Theme.row).tag(String?.none) }
                    Text("No box").font(Theme.row).tag(String?.some(""))
                    ForEach(products, id: \.self) { Text(term($0)).font(Theme.row).tag(String?.some($0)) }
                }
                picker("Language", $language, DocumentLanguage.allCases, \.title)
                picker("Origin", $origin, DocumentOrigin.allCases, \.title)
                picker("Game mode", $mode, GameMode.allCases, \.title)
                if one != nil {
                    LabeledContent("Contains") {
                        HStack {
                            ForEach(DocumentContent.allCases) { item in
                                Toggle(item.title, isOn: Binding(get: { contents.contains(item) }, set: {
                                    if $0 { contents.insert(item) } else { contents.remove(item) }
                                }))
                            }
                        }
                    }
                }
                TextField(one == nil ? "Add tags" : "Tags", text: $tags, prompt: Text("Separated by commas"))
                if one != nil {
                    TextField("Notes", text: $notes, axis: .vertical).lineLimit(3...6)
                }
            }
            HStack {
                Button("Restore Automatic") {
                    store.resetProperties(ids)
                    dismiss()
                }
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Save") { save() }.keyboardShortcut(.defaultAction)
            }
        }
        .padding()
        .frame(width: 480)
        .onAppear(perform: load)
    }

    private func picker<Value: Hashable & Identifiable>(_ title: LocalizedStringKey, _ selection: Binding<Value?>,
                                                        _ values: [Value], _ name: KeyPath<Value, String>) -> some View {
        Picker(title, selection: selection) {
            if one == nil { Text("Keep as is").font(Theme.row).tag(Value?.none) }
            ForEach(values) { Text($0[keyPath: name]).font(Theme.row).tag(Value?.some($0)) }
        }
    }

    private func load() {
        guard !loaded, let properties = one?.properties else { return }
        loaded = true
        kind = properties.kind
        product = properties.product
        language = properties.language
        origin = properties.origin
        mode = properties.mode
        contents = properties.contents
        tags = properties.tags.joined(separator: ", ")
        notes = properties.notes
    }

    private func save() {
        let written = tags.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        let single = one != nil
        store.edit(ids) { properties in
            if let kind { properties.kind = kind }
            if let product { properties.product = product }
            if let language { properties.language = language }
            if let origin { properties.origin = origin }
            if let mode { properties.mode = mode }
            if single {
                properties.contents = contents
                properties.tags = written
                properties.notes = notes
            } else {
                properties.tags += written.filter { !properties.tags.contains($0) }
            }
        }
        dismiss()
    }
}
