//
//  DocumentCovers.swift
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
import PDFKit
import SwiftUI

/// A document shown by its first page.
struct DocumentCover: View {
    let url: URL
    let title: String
    let detail: String
    let language: String
    let missing: Bool
    let selected: Bool
    /// Changes when the file is replaced, so the picture is drawn again.
    let size: Int

    @State private var image: NSImage?

    @MainActor private static let cache = NSCache<NSString, NSImage>()

    var body: some View {
        VStack(spacing: 6) {
            ZStack {
                if let image {
                    Image(nsImage: image).resizable().interpolation(.high).scaledToFit()
                        .shadow(color: .black.opacity(0.7), radius: 5, x: 3, y: 5)
                } else {
                    Image(systemName: "doc.richtext").font(.system(size: 40)).foregroundStyle(.secondary)
                }
            }
            .frame(height: 200)
            .frame(maxWidth: .infinity)
            .overlay(alignment: .topTrailing) {
                Text(verbatim: language)
                    .font(Theme.caption2.bold())
                    .padding(.horizontal, 6).padding(.vertical, 2)
                    .background(.black.opacity(0.8), in: .capsule)
                    // Gold: there is no copy of it in the other language yet.
                    .overlay(Capsule().stroke(missing ? Theme.accent : .clear, lineWidth: 1.5))
            }
            Text(title).font(Theme.row).lineLimit(2, reservesSpace: true).multilineTextAlignment(.center)
            Text(detail).font(Theme.caption2).foregroundStyle(.secondary).lineLimit(1)
        }
        .padding(8)
        .background(selected ? Theme.accent.opacity(0.25) : .black.opacity(0.35), in: .rect(cornerRadius: 10))
        .contentShape(.rect)
        .task(id: "\(url.path) \(size)") { await load() }
    }

    private func load() async {
        let name = "\(url.path) \(size)" as NSString
        if let cached = Self.cache.object(forKey: name) {
            image = cached
            return
        }
        let url = url
        let page = await Task.detached(priority: .utility) { () -> CGImage? in
            PDFDocument(url: url)?.page(at: 0)?.thumbnail(of: CGSize(width: 400, height: 400), for: .cropBox)
                .cgImage(forProposedRect: nil, context: nil, hints: nil)
        }.value
        guard let page else { return }
        let made = NSImage(cgImage: page, size: NSSize(width: page.width, height: page.height))
        Self.cache.setObject(made, forKey: name)
        image = made
    }
}
