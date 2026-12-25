//  SPDX-License-Identifier: GPL-3.0-or-later
//  Copyright (C) 2026 Jensy Leonardo Martínez Cruz

import IADBCore
import PDFKit
import SwiftUI

/// Finds a mission in the user's campaign guides, where its map and rules are printed.
struct MissionGuideSheet: View {
    let mission: String

    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var found: [Place]?
    @State private var shown: Place?

    struct Place: Identifiable, Hashable, Sendable {
        let document: UUID
        let page: Int
        var id: String { "\(document) \(page)" }
    }

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                Text(mission).font(Theme.display(17))
                Spacer()
                Button("Done") { dismiss() }.keyboardShortcut(.cancelAction)
            }
            if let found {
                if found.isEmpty {
                    EmptyNotice(title: "Not Found in Your Guides", symbol: "magnifyingglass",
                                detail: "Guides made of pictures, with no text, cannot be searched.")
                        .frame(maxHeight: .infinity)
                } else {
                    Picker("Page", selection: $shown) {
                        ForEach(found) { place in
                            Text("\(name(place.document)) · \(place.page)").tag(Optional(place))
                        }
                    }
                    if let shown, let record = record(shown.document) {
                        PDFReader(url: store.pdfURL(record), page: shown.page).id(shown)
                    }
                }
            } else {
                ProgressView("Searching…").frame(maxHeight: .infinity)
            }
        }
        .padding()
        .frame(width: 900, height: 700)
        .task {
            // A mission card's name may carry its side, as in "Name (A)".
            let wanted = mission.replacingOccurrences(of: #"\s*[\(\[][^\)\]]*[\)\]]"#, with: "", options: .regularExpression)
            let guides = store.db.documents
                .filter { $0.name.range(of: #"(?i)campaign.?guide|campaignguide|gu[ií]a.?de.?campa|misiones"#, options: .regularExpression) != nil }
                .map { ($0.id, store.pdfURL($0)) }
            let places = await Task.detached(priority: .userInitiated) { Self.search(wanted, in: guides) }.value
            found = places
            shown = places.first
        }
    }

    private func record(_ id: UUID) -> PDFRecord? { store.db.documents.first { $0.id == id } }

    private func name(_ id: UUID) -> String { store.documentNames[id] ?? record(id)?.name ?? "" }

    private nonisolated static func search(_ text: String, in guides: [(UUID, URL)]) -> [Place] {
        guard text.count >= 3 else { return [] }
        return guides.flatMap { id, url -> [Place] in
            guard let document = PDFDocument(url: url) else { return [] }
            return (0..<document.pageCount)
                .filter { document.page(at: $0)?.string?.localizedStandardContains(text) == true }
                .map { Place(document: id, page: $0 + 1) }
        }
    }
}
