//
//  PDFReader.swift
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

/// The system PDF viewer with a thumbnail sidebar, for reading whole documents.
struct PDFReader: NSViewRepresentable {
    let url: URL
    /// The page to open at, counted from 1.
    var page = 1

    func makeNSView(context: Context) -> NSStackView {
        let view = PDFView()
        view.document = PDFDocument(url: url)
        view.displayMode = .singlePageContinuous
        view.autoScales = true
        view.backgroundColor = .clear
        if page > 1, let start = view.document?.page(at: page - 1) {
            // The view has no size yet, so it moves once it has been laid out.
            DispatchQueue.main.async { view.go(to: start) }
        }

        let thumbnails = PDFThumbnailView()
        thumbnails.pdfView = view
        thumbnails.thumbnailSize = CGSize(width: 70, height: 96)
        thumbnails.backgroundColor = .clear
        thumbnails.widthAnchor.constraint(equalToConstant: 100).isActive = true
        view.setContentHuggingPriority(.defaultLow, for: .horizontal)

        let stack = NSStackView(views: [thumbnails, view])
        stack.spacing = 0
        stack.distribution = .fill
        return stack
    }

    func updateNSView(_ nsView: NSStackView, context: Context) {}
}

struct DocumentDetail: View {
    let record: PDFRecord

    @Environment(Store.self) private var store
    @State private var cutting = false

    var body: some View {
        VStack(spacing: 0) {
            Segments(title: "Mode", selection: $cutting, options: [(false, "Read"), (true, "Cut Out Cards")])
            .padding(6)
            if cutting {
                CropView(record: record)
            } else {
                PDFReader(url: store.pdfURL(record))
            }
        }
    }
}
