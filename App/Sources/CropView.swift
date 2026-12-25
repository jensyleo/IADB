//
//  CropView.swift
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

/// Shows one PDF page at a time; drag over it to cut out a card.
struct CropView: View {
    let record: PDFRecord

    @Environment(Store.self) private var store
    @State private var document: PDFDocument?
    @State private var pageIndex = 0
    @State private var pageImage: CGImage?
    @State private var selection: CGRect?
    @State private var name = ""
    @State private var category = CardCategory.heroClass
    @State private var expansion = ""
    @State private var tags = ""
    @State private var saving = false
    @State private var savedName: String?
    @State private var catalogID: String?

    var body: some View {
        VStack(spacing: 0) {
            HSplitView {
                thumbnails.frame(width: 110)
                page.frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            Divider()
            form.padding(10)
        }
        .onAppear {
            document = PDFDocument(url: store.pdfURL(record))
            expansion = record.expansion
            show(0)
        }
    }

    private var thumbnails: some View {
        ScrollView {
            LazyVStack {
                ForEach(0..<record.pageCount, id: \.self) { index in
                    Button { show(index) } label: {
                        VStack(spacing: 2) {
                            if let image = document?.page(at: index)?.thumbnail(of: CGSize(width: 80, height: 110), for: .cropBox) {
                                Image(nsImage: image)
                            }
                            Text("\(index + 1)").font(Theme.caption)
                        }
                        .padding(4)
                        .background(index == pageIndex ? Color.accentColor.opacity(0.35) : .clear, in: .rect(cornerRadius: 6))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, 6)
        }
    }

    @ViewBuilder private var page: some View {
        if let pageImage {
            Image(decorative: pageImage, scale: 1)
                .resizable()
                .scaledToFit()
                .overlay {
                    GeometryReader { proxy in
                        let size = proxy.size
                        ZStack(alignment: .topLeading) {
                            Color.clear.contentShape(.rect)
                            if let selection {
                                Rectangle()
                                    .stroke(.cyan, lineWidth: 2)
                                    .background(Color.cyan.opacity(0.15))
                                    .frame(width: selection.width * size.width, height: selection.height * size.height)
                                    .offset(x: selection.minX * size.width, y: selection.minY * size.height)
                            }
                        }
                        .gesture(DragGesture(minimumDistance: 2).onChanged { value in
                            let a = value.startLocation, b = value.location
                            let rect = CGRect(x: min(a.x, b.x) / size.width, y: min(a.y, b.y) / size.height,
                                              width: abs(a.x - b.x) / size.width, height: abs(a.y - b.y) / size.height)
                            selection = rect.intersection(CGRect(x: 0, y: 0, width: 1, height: 1))
                            savedName = nil
                        })
                    }
                }
                .padding()
        } else {
            Text("The page could not be displayed.")
        }
    }

    private var form: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                TextField("Card name", text: $name)
                CatalogPicker { entry in
                    catalogID = entry.id
                    name = entry.displayName
                    category = entry.category
                    tags = entry.tagLine
                }
                Picker("Category", selection: $category) {
                    ForEach(CardCategory.allCases) { Text($0.title).font(Theme.row).tag($0) }
                }
                .fixedSize()
            }
            HStack {
                TextField("Expansion", text: $expansion)
                TextField("Tags", text: $tags)
                Button("Save Card") { Task { await saveCard() } }
                    .buttonStyle(.borderedProminent)
                    .disabled(!canSave)
            }
            Group {
                if let savedName {
                    Text("“\(savedName)” saved.")
                } else {
                    Text("Drag over the page to mark the card.")
                }
            }
                .font(Theme.caption).foregroundStyle(.secondary)
        }
    }

    private var canSave: Bool {
        guard let selection, selection.width > 0.02, selection.height > 0.02 else { return false }
        return !saving && !name.trimmingCharacters(in: .whitespaces).isEmpty
    }

    private func show(_ index: Int) {
        pageIndex = index
        selection = nil
        pageImage = document?.page(at: index).flatMap { PDFCropper.render($0, scale: 3) }
    }

    private func saveCard() async {
        guard let pageImage, let selection, let cut = PDFCropper.crop(pageImage, to: selection) else { return }
        saving = true
        defer { saving = false }
        var card = Card(name: name, category: category, expansion: expansion, tags: tags,
                        sourceName: record.name, sourcePage: pageIndex + 1)
        card.catalogID = catalogID
        card.text = await PDFCropper.recognizeText(in: cut)
        store.add(card, image: cut)
        savedName = name
        name = ""
        if catalogID != nil { tags = "" }
        catalogID = nil
        self.selection = nil
    }
}
