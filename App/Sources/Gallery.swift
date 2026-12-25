//
//  Gallery.swift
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

/// Scenes and characters from the player's own library, one after another. The app ships no pictures.
struct Gallery: View {
    let moving: Bool
    @Environment(Store.self) private var store
    @AppStorage(Backdrop.galleryHeroesKey) private var withHeroes = true
    @AppStorage(Backdrop.galleryBackgroundsKey) private var withBackgrounds = true
    @AppStorage(Backdrop.gallerySecondsKey) private var seconds = 10
    @AppStorage(Backdrop.galleryRevisionKey) private var revision = 0
    @State private var slides: [Slide] = []
    @State private var index = 0
    @State private var shown: Frame?

    private enum Slide: Hashable {
        /// A file in the gallery or backgrounds folder.
        case file(URL)
        /// A hero sheet, of which only the illustration is shown.
        case hero(UUID)
    }

    private struct Frame: Identifiable {
        let id: Int
        let image: NSImage
    }

    var body: some View {
        ZStack {
            if let shown {
                Picture(image: shown.image, leading: shown.id % 2 == 0, moving: moving, seconds: Double(seconds))
                    .id(shown.id)
                    .transition(.opacity)
            }
        }
        .onChange(of: store.db.cards, initial: true) { collect() }
        .onChange(of: [withHeroes, withBackgrounds]) { restart() }
        .onChange(of: revision) { restart() }
        .task(id: moving ? seconds : 0) {
            if shown == nil { show() }
            while moving, !Task.isCancelled {
                try? await Task.sleep(for: .seconds(seconds))
                guard !Task.isCancelled else { return }
                index += 1
                withAnimation(.easeInOut(duration: 1.6)) { show() }
            }
        }
    }

    private func restart() {
        collect()
        index = 0
        shown = nil
        show()
    }

    private func collect() {
        let cards = store.cardIndex
        let heroes = !withHeroes ? [] : HeroKit.roster(cards: store.db.cards, catalog: store.catalog.entries, index: cards)
            .map { Slide.hero($0.sheet.id) }
        func files(in folder: URL) -> [Slide] {
            Backdrop.images(in: folder).map { .file(folder.appending(path: $0)) }
        }
        // The player's own gallery comes first, spread among everything else.
        let own = files(in: Backdrop.galleryFolder(in: store.root))
        let places = withBackgrounds ? files(in: Backdrop.folder(in: store.root)) : []
        var mixed: [Slide] = []
        for turn in 0..<max(own.count, heroes.count, places.count) {
            if turn < own.count { mixed.append(own[turn]) }
            if turn < heroes.count { mixed.append(heroes[turn]) }
            if turn < places.count { mixed.append(places[turn]) }
        }
        slides = mixed
    }

    private func show() {
        guard !slides.isEmpty else { return }
        let image: NSImage? = switch slides[index % slides.count] {
        case .file(let url): Store.displayImage(url, pixels: 2000)
        case .hero(let id): store.image(for: id).map(Self.illustration)
        }
        guard let image else { return }
        shown = Frame(id: index, image: image)
    }

    /// The drawing on a hero sheet: the upper left, clear of the name and the rules.
    private static func illustration(_ sheet: NSImage) -> NSImage {
        guard let whole = sheet.cgImage(forProposedRect: nil, context: nil, hints: nil),
              let part = whole.cropping(to: CGRect(x: Double(whole.width) * 0.02, y: Double(whole.height) * 0.04,
                                                   width: Double(whole.width) * 0.62, height: Double(whole.height) * 0.65)) else { return sheet }
        return NSImage(cgImage: part, size: NSSize(width: part.width, height: part.height))
    }

    /// A blurred wash of the picture fills the window and the picture itself drifts slowly on one side.
    private struct Picture: View {
        let image: NSImage
        let leading: Bool
        let moving: Bool
        let seconds: Double
        @State private var drifted = false

        var body: some View {
            GeometryReader { space in
                ZStack {
                    Image(nsImage: image).resizable().scaledToFill()
                        .frame(width: space.size.width, height: space.size.height)
                        .blur(radius: 36, opaque: true)
                        .opacity(0.55)
                    Image(nsImage: image).resizable().scaledToFit()
                        .frame(width: space.size.width * 0.82, height: space.size.height,
                               alignment: leading ? .leading : .trailing)
                        .scaleEffect(drifted ? 1.08 : 1)
                        .offset(x: (drifted ? 26 : -26) * (leading ? 1 : -1))
                        .frame(width: space.size.width, alignment: leading ? .leading : .trailing)
                }
                .clipped()
            }
            .onAppear {
                guard moving else { return }
                withAnimation(.linear(duration: seconds + 2)) { drifted = true }
            }
        }
    }
}
