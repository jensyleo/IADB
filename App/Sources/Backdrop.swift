//
//  Backdrop.swift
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

import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// What is behind the table. Every scene is drawn by the app; `picture` shows one of the player's own files.
enum Backdrop: String, CaseIterable {
    case box, space, battle, hoth, bespin, tatooine, coruscant, lothal, gallery, picture

    static let key = "backdrop", motionKey = "backdropMotion", pictureKey = "backdropPicture", dimKey = "backdropDim",
               panelKey = "panelOpacity"
    /// What the gallery shows and for how long.
    static let galleryHeroesKey = "galleryHeroes", galleryBackgroundsKey = "galleryBackgrounds",
               gallerySecondsKey = "gallerySeconds", galleryRevisionKey = "galleryRevision"

    var title: LocalizedStringKey {
        switch self {
        case .box: "Box of the Mission"
        case .space: "Deep Space"
        case .battle: "Space Battle"
        case .gallery: "Game Gallery"
        case .hoth: "Hoth"
        case .bespin: "Bespin"
        case .tatooine: "Tatooine"
        case .coruscant: "Coruscant"
        case .lothal: "Lothal"
        case .picture: "My Pictures"
        }
    }

    /// The name a picture is listed by: its file name, with the kind at its start in the app's language.
    static func label(_ file: String) -> LocalizedStringKey {
        let name = (file as NSString).deletingPathExtension
        if name.hasPrefix("Map - ") { return "Map: \(String(name.dropFirst(6)))" }
        if name.hasPrefix("Box - ") { return "Box: \(String(name.dropFirst(6)))" }
        if name.hasPrefix("Cover - ") { return "Cover: \(String(name.dropFirst(8)))" }
        return "\(name)"
    }

    static func folder(in library: URL) -> URL { library.appending(path: "backgrounds") }

    static func galleryFolder(in library: URL) -> URL { library.appending(path: "gallery") }

    static func pictures(in library: URL) -> [String] { images(in: folder(in: library)) }

    static func images(in folder: URL) -> [String] {
        let files = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        return files.filter { UTType(filenameExtension: ($0 as NSString).pathExtension)?.conforms(to: .image) == true }
            .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }
}

struct BackdropView: View {
    @Environment(Store.self) private var store
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.controlActiveState) private var activity
    @AppStorage(Backdrop.key) private var chosen = Backdrop.box
    @AppStorage(Backdrop.motionKey) private var motion = true
    @AppStorage(Backdrop.pictureKey) private var pictureName = ""
    @AppStorage(Backdrop.dimKey) private var dim = 0.35
    @State private var picture: NSImage?

    var body: some View {
        // A missing picture leaves the sky rather than a blank window.
        let scene = (chosen == .picture || chosen == .box) && picture == nil ? .space : chosen
        ZStack {
            Theme.background
            if scene == .gallery {
                Gallery(moving: motion && !reduceMotion && activity != .inactive)
            } else if scene == .picture || scene == .box, let picture {
                Color.clear.overlay {
                    Image(nsImage: picture).resizable().scaledToFill()
                }
                .clipped()
            } else {
                Canvas { Scenery.still(scene, in: &$0, size: $1) }
                // Nothing moves, and nothing is spent, while the window is in the background.
                TimelineView(.animation(minimumInterval: 1 / 20, paused: !motion || reduceMotion || activity == .inactive)) { timeline in
                    let time = timeline.date.timeIntervalSinceReferenceDate
                    Canvas { Scenery.moving(scene, in: &$0, size: $1, time: time) }
                }
            }
            Color.black.opacity(dim)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onChange(of: file, initial: true) {
            picture = file.isEmpty ? nil : NSImage(contentsOf: Backdrop.folder(in: store.root).appending(path: file))
            // A box cover has its titles at the top and the foot: only the art between them is shown.
            if chosen == .box, let cover = picture?.cgImage(forProposedRect: nil, context: nil, hints: nil),
               let art = cover.cropping(to: CGRect(x: 0, y: Double(cover.height) * 0.32,
                                                   width: Double(cover.width), height: Double(cover.height) * 0.52)) {
                picture = NSImage(cgImage: art, size: NSSize(width: art.width, height: art.height))
            }
        }
    }

    /// The picture to show: the one chosen, or the cover of the box the mission being played comes from.
    private var file: String {
        guard chosen == .box else { return pictureName }
        let box = store.db.session.missionCard.flatMap { store.cardIndex.facets[$0]?.values[.box]?.first?.name }
        let covers = Backdrop.pictures(in: store.root).filter { $0.hasPrefix("Cover - ") }
        let cover = { (name: String) in covers.first { ($0 as NSString).deletingPathExtension == "Cover - \(name)" } }
        return box.flatMap(cover) ?? cover("Core Set") ?? ""
    }
}

/// Stars stretching past for a moment when a new round starts.
struct HyperspaceJump: View {
    let round: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(Backdrop.motionKey) private var motion = true
    @State private var start: Date?
    private static let length = 1.1

    var body: some View {
        ZStack {
            if let start {
                TimelineView(.animation) { timeline in
                    let progress = min(1, timeline.date.timeIntervalSince(start) / Self.length)
                    Canvas { context, size in
                        var random = Scatter(seed: 42)
                        let centre = CGPoint(x: size.width / 2, y: size.height / 2)
                        let reach = hypot(size.width, size.height) / 2
                        for _ in 0..<260 {
                            let angle = random.next() * 2 * .pi
                            let near = (0.04 + 0.5 * random.next() + progress * progress) * reach
                            let far = near + progress * reach * 0.55
                            var streak = Path()
                            streak.move(to: CGPoint(x: centre.x + cos(angle) * near, y: centre.y + sin(angle) * near))
                            streak.addLine(to: CGPoint(x: centre.x + cos(angle) * far, y: centre.y + sin(angle) * far))
                            context.stroke(streak, with: .color(Color(red: 0.75, green: 0.88, blue: 1)), lineWidth: 0.6 + 1.6 * progress)
                        }
                    }
                    .background(Theme.background.opacity(0.75 * sin(progress * .pi)))
                    .opacity(sin(progress * .pi))
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onChange(of: round) { old, new in
            guard new == old + 1, motion, !reduceMotion else { return }
            let now = Date.now
            start = now
            Task {
                try? await Task.sleep(for: .seconds(Self.length))
                if start == now { start = nil }
            }
        }
    }
}

/// A repeatable run of numbers in 0..<1, so a scene keeps its shape between frames.
private struct Scatter {
    var seed: UInt64

    mutating func next() -> Double {
        seed = seed &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return Double(seed >> 33) / Double(1 << 31)
    }
}

private func rgb(_ r: Double, _ g: Double, _ b: Double, _ a: Double = 1) -> Color {
    Color(red: r / 255, green: g / 255, blue: b / 255, opacity: a)
}

private func dot(_ x: Double, _ y: Double, _ side: Double) -> Path {
    Path(ellipseIn: CGRect(x: x - side / 2, y: y - side / 2, width: side, height: side))
}

/// `value` brought back into 0..<span, so whatever leaves one side comes in at the other.
private func wrap(_ value: Double, _ span: Double) -> Double {
    let rest = value.truncatingRemainder(dividingBy: span)
    return rest < 0 ? rest + span : rest
}

private enum Scenery {
    static func still(_ scene: Backdrop, in context: inout GraphicsContext, size: CGSize) {
        let w = size.width, h = size.height
        switch scene {
        case .space, .picture, .gallery, .box:
            sky(&context, size, [rgb(4, 5, 9), rgb(9, 18, 42), rgb(4, 5, 9)])
            glow(&context, at: CGPoint(x: w * 0.82, y: h * 0.16), radius: 4, color: rgb(190, 214, 255))
            nebula(&context, size, [rgb(96, 64, 160, 0.20), rgb(40, 110, 170, 0.18), rgb(160, 60, 110, 0.12)])
            planet(&context, size)
        case .battle:
            sky(&context, size, [rgb(3, 3, 8), rgb(18, 10, 30), rgb(5, 4, 10)])
            nebula(&context, size, [rgb(190, 70, 40, 0.20), rgb(70, 60, 150, 0.22), rgb(40, 90, 130, 0.14)])
            planet(&context, size)
        case .hoth:
            sky(&context, size, [rgb(8, 16, 34), rgb(52, 82, 118), rgb(150, 178, 204)])
            ridge(&context, size, base: h * 0.74, height: h * 0.2, step: w / 9, seed: 7, color: rgb(78, 104, 138))
            ridge(&context, size, base: h * 0.85, height: h * 0.12, step: w / 7, seed: 11, color: rgb(128, 156, 186))
            ridge(&context, size, base: h * 0.95, height: h * 0.05, step: w / 5, seed: 3, color: rgb(188, 208, 228))
        case .bespin:
            sky(&context, size, [rgb(30, 24, 66), rgb(146, 74, 104), rgb(232, 146, 92)])
            city(&context, size)
        case .tatooine:
            sky(&context, size, [rgb(58, 34, 56), rgb(170, 88, 52), rgb(236, 164, 82)])
            for (x, y, radius) in [(0.70, 0.52, 42.0), (0.80, 0.61, 27.0)] {
                glow(&context, at: CGPoint(x: w * x, y: h * y), radius: radius, color: rgb(255, 226, 160))
            }
            dune(&context, size, top: h * 0.72, swing: h * 0.06, shift: 0.4, color: rgb(160, 96, 50))
            dune(&context, size, top: h * 0.83, swing: h * 0.05, shift: 2.4, color: rgb(112, 64, 34))
            dune(&context, size, top: h * 0.92, swing: h * 0.03, shift: 4.1, color: rgb(70, 40, 24))
        case .coruscant:
            sky(&context, size, [rgb(6, 8, 24), rgb(36, 28, 68), rgb(150, 82, 74)])
            skyline(&context, size, base: h, tallest: h * 0.5, width: 34, seed: 5, color: rgb(34, 30, 62), lit: 0.10)
            skyline(&context, size, base: h, tallest: h * 0.32, width: 54, seed: 9, color: rgb(14, 14, 32), lit: 0.14)
        case .lothal:
            sky(&context, size, [rgb(10, 26, 40), rgb(48, 108, 104), rgb(208, 176, 108)])
            glow(&context, at: CGPoint(x: w * 0.22, y: h * 0.22), radius: 34, color: rgb(214, 236, 230))
            var random = Scatter(seed: 21)
            for index in 0..<6 {
                let x = w * (Double(index) + 0.2 + random.next() * 0.6) / 6
                let tall = h * (0.12 + random.next() * 0.24), half = 22 + random.next() * 30
                var spire = Path()
                spire.move(to: CGPoint(x: x - half, y: h * 0.86))
                spire.addQuadCurve(to: CGPoint(x: x, y: h * 0.86 - tall), control: CGPoint(x: x - half * 0.25, y: h * 0.82))
                spire.addQuadCurve(to: CGPoint(x: x + half, y: h * 0.86), control: CGPoint(x: x + half * 0.25, y: h * 0.82))
                context.fill(spire, with: .color(rgb(40, 62, 62)))
            }
            dune(&context, size, top: h * 0.84, swing: h * 0.025, shift: 1.2, color: rgb(72, 90, 48))
            dune(&context, size, top: h * 0.92, swing: h * 0.02, shift: 3.3, color: rgb(40, 52, 30))
        }
    }

    static func moving(_ scene: Backdrop, in context: inout GraphicsContext, size: CGSize, time: Double) {
        let w = size.width, h = size.height
        switch scene {
        case .space, .picture, .gallery, .box:
            stars(&context, size, time: time, count: Int(w * h / 2600))
            shootingStar(&context, size, time: time)
            ship(&context, at: CGPoint(x: wrap(time * 11, w + 600) - 300, y: h * 0.27), length: 74, forward: true,
                 hull: rgb(110, 124, 150), engine: rgb(130, 200, 255))
        case .battle:
            stars(&context, size, time: time, count: Int(w * h / 4200))
            battle(&context, size, time: time)
        case .hoth:
            aurora(&context, size, time: time)
            var random = Scatter(seed: 13)
            for _ in 0..<320 {
                let depth = 0.3 + random.next()
                let x = random.next() * w, y = random.next() * h
                let sway = sin(time * 0.7 + x) * 14 * depth
                context.fill(dot(wrap(x + time * 26 * depth + sway, w), wrap(y + time * 34 * depth, h), 1.2 + 2 * depth),
                             with: .color(.white.opacity(0.3 + 0.4 * depth)))
            }
        case .bespin:
            for index in 0..<3 {
                let step = Double(index)
                ship(&context, at: CGPoint(x: wrap(time * (26 + step * 9) + step * 500, w + 200) - 100,
                                           y: h * (0.3 + step * 0.11) + sin(time * 0.8 + step) * 6),
                     length: 26 - step * 4, forward: true, hull: rgb(70, 40, 76), engine: rgb(255, 196, 140))
            }
            var random = Scatter(seed: 17)
            context.addFilter(.blur(radius: 24))
            for _ in 0..<14 {
                let depth = 0.4 + random.next()
                let width = 180 + random.next() * 280
                let x = wrap(random.next() * w + time * 7 * depth, w + width * 2) - width
                let y = h * (0.45 + random.next() * 0.55)
                for part in 0..<3 {
                    context.fill(Path(ellipseIn: CGRect(x: x + Double(part) * width * 0.25, y: y - (part == 1 ? 22 : 0),
                                                        width: width * 0.55, height: 46 * depth)),
                                 with: .color(rgb(255, 206, 178, 0.14 + 0.12 * depth)))
                }
            }
        case .tatooine:
            // Moisture masts out in the dunes, each with a lamp that blinks.
            for (index, place) in [0.16, 0.31, 0.58, 0.9].enumerated() {
                let x = w * place, y = h * (0.76 + 0.02 * Double(index % 3))
                context.fill(Path(CGRect(x: x, y: y - 46, width: 3, height: 46)), with: .color(rgb(50, 30, 24)))
                context.fill(Path(CGRect(x: x - 6, y: y - 34, width: 15, height: 3)), with: .color(rgb(50, 30, 24)))
                context.fill(dot(x + 1.5, y - 48, 4), with: .color(rgb(255, 190, 110, 0.5 + 0.5 * sin(time * 1.6 + Double(index) * 2))))
            }
            var random = Scatter(seed: 19)
            for _ in 0..<90 {
                let depth = 0.3 + random.next()
                let x = wrap(random.next() * w + time * 90 * depth, w)
                let y = h * (0.68 + random.next() * 0.32) + sin(time + x / 60) * 4
                context.fill(Path(CGRect(x: x, y: y, width: 7 * depth, height: 1)), with: .color(rgb(255, 214, 150, 0.45)))
            }
        case .coruscant:
            for (place, pace) in [(0.24, 0.23), (0.71, 0.17)] {
                let foot = CGPoint(x: w * place, y: h), swing = sin(time * pace) * w * 0.12
                var beam = Path()
                beam.move(to: foot)
                beam.addLine(to: CGPoint(x: foot.x + swing - 46, y: 0))
                beam.addLine(to: CGPoint(x: foot.x + swing + 46, y: 0))
                context.fill(beam, with: .linearGradient(Gradient(colors: [rgb(190, 210, 255, 0.13), .clear]),
                                                         startPoint: foot, endPoint: CGPoint(x: foot.x, y: 0)))
            }
            var random = Scatter(seed: 23)
            for lane in 0..<26 {
                let forward = lane % 2 == 0
                let speed = 40 + random.next() * 110
                let y = h * (0.35 + random.next() * 0.5)
                let x = wrap(random.next() * w + time * speed * (forward ? 1 : -1), w + 60) - 30
                context.fill(Path(CGRect(x: x, y: y, width: 16, height: 1.6)),
                             with: .color(forward ? rgb(255, 190, 90, 0.85) : rgb(130, 200, 255, 0.85)))
            }
        case .lothal:
            var random = Scatter(seed: 29)
            for blade in stride(from: 0.0, to: w, by: 9) {
                let tall = 14 + random.next() * 30
                let lean = sin(time * 1.3 + blade / 90) * 8
                var grass = Path()
                grass.move(to: CGPoint(x: blade, y: h))
                grass.addQuadCurve(to: CGPoint(x: blade + lean, y: h - tall), control: CGPoint(x: blade, y: h - tall / 2))
                context.stroke(grass, with: .color(rgb(132, 150, 74, 0.8)), lineWidth: 1.4)
            }
            for _ in 0..<50 {
                let phase = random.next() * 6
                let x = random.next() * w + sin(time * 0.4 + phase) * 26
                let y = h * (0.6 + random.next() * 0.38) + cos(time * 0.5 + phase) * 14
                context.fill(dot(x, y, 2.4), with: .color(rgb(240, 236, 150, 0.35 + 0.35 * sin(time * 2 + phase * 3))))
            }
        }
    }

    private static func nebula(_ context: inout GraphicsContext, _ size: CGSize, _ colors: [Color]) {
        var random = Scatter(seed: 31)
        context.drawLayer { layer in
            layer.addFilter(.blur(radius: 70))
            for index in 0..<12 {
                let wide = size.width * (0.12 + random.next() * 0.25)
                let x = size.width * random.next(), y = size.height * random.next() * 0.8
                layer.fill(Path(ellipseIn: CGRect(x: x - wide / 2, y: y - wide / 4, width: wide, height: wide / 2)),
                           with: .color(colors[index % colors.count]))
            }
        }
    }

    private static func aurora(_ context: inout GraphicsContext, _ size: CGSize, time: Double) {
        context.drawLayer { layer in
            layer.addFilter(.blur(radius: 18))
            for (index, color) in [rgb(80, 220, 180, 0.22), rgb(110, 150, 255, 0.20)].enumerated() {
                var ribbon = Path()
                let top = size.height * (0.14 + 0.09 * Double(index))
                ribbon.move(to: CGPoint(x: 0, y: top))
                for x in stride(from: 0, through: size.width + 40, by: 40) {
                    ribbon.addLine(to: CGPoint(x: x, y: top + sin(x / 190 + time * 0.25 + Double(index) * 2) * 28))
                }
                layer.stroke(ribbon, with: .color(color), lineWidth: 34)
            }
        }
    }

    /// A small craft of the app's own design: a wedge with two engines.
    private static func ship(_ context: inout GraphicsContext, at centre: CGPoint, length: Double, forward: Bool,
                             hull: Color, engine: Color) {
        let way = forward ? 1.0 : -1.0, high = length * 0.34
        func point(_ along: Double, _ across: Double) -> CGPoint {
            CGPoint(x: centre.x + along * length * way, y: centre.y + across * high)
        }
        var body = Path()
        body.addLines([point(0.5, 0), point(-0.1, -0.35), point(-0.5, -0.9), point(-0.34, -0.2), point(-0.5, 0),
                       point(-0.34, 0.2), point(-0.5, 0.9), point(-0.1, 0.35)])
        body.closeSubpath()
        context.fill(body, with: .color(hull))
        for across in [-0.55, 0.55] {
            let flame = point(-0.52, across)
            context.fill(dot(flame.x, flame.y, length * 0.09), with: .color(engine))
        }
    }

    /// Two fleets passing each other and trading fire.
    private static func battle(_ context: inout GraphicsContext, _ size: CGSize, time: Double) {
        let w = size.width, h = size.height
        var random = Scatter(seed: 37)
        for index in 0..<14 {
            let ours = index % 2 == 0
            let length = 22 + random.next() * 46
            let pace = 16 + random.next() * 44
            let start = random.next() * w, lane = h * (0.08 + random.next() * 0.78)
            let x = wrap(start + time * pace * (ours ? 1 : -1), w + 300) - 150
            let y = lane + sin(time * 0.6 + start) * 9
            ship(&context, at: CGPoint(x: x, y: y), length: length, forward: ours,
                 hull: ours ? rgb(176, 132, 96) : rgb(112, 122, 140), engine: ours ? rgb(255, 170, 80) : rgb(130, 200, 255))
            // Each ship fires in bursts at its own rhythm.
            let beat = wrap(time + start / 90, 2.2 + random.next() * 2)
            guard beat < 1 else { continue }
            for shot in 0..<3 {
                let gone = beat * 520 - Double(shot) * 34
                guard gone > 0 else { continue }
                let from = x + (length * 0.6 + gone) * (ours ? 1 : -1)
                context.fill(Path(roundedRect: CGRect(x: from, y: y - 1, width: 18, height: 2.2), cornerRadius: 1),
                             with: .color(ours ? rgb(255, 80, 64) : rgb(90, 255, 130)))
            }
        }
        let every = 1.7, turn = (time / every).rounded(.down), age = (time - turn * every) / every
        var blast = Scatter(seed: UInt64(turn))
        _ = blast.next()
        let centre = CGPoint(x: w * blast.next(), y: h * blast.next() * 0.8)
        context.drawLayer { layer in
            layer.addFilter(.blur(radius: 4 + 10 * age))
            layer.fill(dot(centre.x, centre.y, 12 + 60 * age), with: .color(rgb(255, 180, 90, max(0, 0.8 - age * 1.2))))
        }
    }

    private static func sky(_ context: inout GraphicsContext, _ size: CGSize, _ colors: [Color]) {
        context.fill(Path(CGRect(origin: .zero, size: size)),
                     with: .linearGradient(Gradient(colors: colors), startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))
    }

    private static func stars(_ context: inout GraphicsContext, _ size: CGSize, time: Double, count: Int) {
        var random = Scatter(seed: 1977)
        for _ in 0..<count {
            let x = random.next() * size.width, y = random.next() * size.height
            let bright = random.next()
            let side = bright > 0.985 ? 2.6 : bright > 0.9 ? 1.6 : 0.9
            // The brighter stars are the nearer ones, so they pass faster.
            context.fill(dot(wrap(x - time * (1 + bright * bright * 7), size.width), y, side),
                         with: .color(.white.opacity(0.2 + 0.65 * bright)))
        }
    }

    private static func shootingStar(_ context: inout GraphicsContext, _ size: CGSize, time: Double) {
        let every = 7.0, turn = (time / every).rounded(.down)
        let age = time - turn * every
        guard age < 0.9 else { return }
        var random = Scatter(seed: UInt64(turn))
        _ = random.next()
        let x = size.width * (0.2 + random.next() * 0.7), y = size.height * random.next() * 0.5
        let head = CGPoint(x: x - age * 420, y: y + age * 160)
        var trail = Path()
        trail.move(to: head)
        trail.addLine(to: CGPoint(x: head.x + 80, y: head.y - 30))
        context.stroke(trail, with: .linearGradient(Gradient(colors: [.white.opacity(1 - age), .clear]),
                                                     startPoint: head, endPoint: CGPoint(x: head.x + 80, y: head.y - 30)), lineWidth: 1.6)
    }

    private static func planet(_ context: inout GraphicsContext, _ size: CGSize) {
        let radius = size.width * 1.2
        let edge = Path(ellipseIn: CGRect(x: size.width * 0.35 - radius, y: size.height - 70, width: radius * 2, height: radius * 2))
        context.drawLayer { layer in
            layer.addFilter(.blur(radius: 14))
            layer.stroke(edge, with: .color(Theme.line.opacity(0.55)), lineWidth: 10)
        }
        context.fill(edge, with: .color(rgb(8, 13, 23)))
        context.stroke(edge, with: .color(Theme.line.opacity(0.5)), lineWidth: 1)
    }

    private static func glow(_ context: inout GraphicsContext, at centre: CGPoint, radius: Double, color: Color) {
        context.drawLayer { layer in
            layer.addFilter(.blur(radius: radius * 0.8))
            layer.fill(dot(centre.x, centre.y, radius * 3), with: .color(color.opacity(0.45)))
        }
        context.fill(dot(centre.x, centre.y, radius * 2), with: .color(color))
    }

    private static func ridge(_ context: inout GraphicsContext, _ size: CGSize, base: Double, height: Double,
                              step: Double, seed: UInt64, color: Color) {
        var random = Scatter(seed: seed)
        var path = Path()
        path.move(to: CGPoint(x: 0, y: size.height))
        path.addLine(to: CGPoint(x: 0, y: base))
        for x in stride(from: step / 2, through: size.width + step, by: step) {
            path.addLine(to: CGPoint(x: x, y: base - height * (0.35 + 0.65 * random.next())))
            path.addLine(to: CGPoint(x: x + step / 2, y: base - height * 0.3 * random.next()))
        }
        path.addLine(to: CGPoint(x: size.width, y: size.height))
        context.fill(path, with: .color(color))
    }

    private static func dune(_ context: inout GraphicsContext, _ size: CGSize, top: Double, swing: Double,
                             shift: Double, color: Color) {
        var path = Path()
        path.move(to: CGPoint(x: 0, y: size.height))
        for x in stride(from: 0, through: size.width + 16, by: 16) {
            path.addLine(to: CGPoint(x: x, y: top + swing * sin(x / size.width * 7 + shift)))
        }
        path.addLine(to: CGPoint(x: size.width, y: size.height))
        context.fill(path, with: .color(color))
    }

    /// A platform city hanging over the clouds.
    private static func city(_ context: inout GraphicsContext, _ size: CGSize) {
        let x = size.width * 0.72, y = size.height * 0.56, color = GraphicsContext.Shading.color(rgb(62, 36, 74))
        context.fill(Path(ellipseIn: CGRect(x: x - 130, y: y - 14, width: 260, height: 28)), with: color)
        for (dx, tall, wide) in [(-80.0, 26.0, 22.0), (-40, 52, 14), (-8, 84, 18), (30, 40, 26), (76, 22, 18)] {
            context.fill(Path(roundedRect: CGRect(x: x + dx, y: y - tall, width: wide, height: tall), cornerRadius: wide / 2), with: color)
        }
        var stem = Path()
        stem.move(to: CGPoint(x: x - 46, y: y + 6))
        stem.addLine(to: CGPoint(x: x + 46, y: y + 6))
        stem.addLine(to: CGPoint(x: x + 5, y: y + 110))
        stem.addLine(to: CGPoint(x: x - 5, y: y + 110))
        stem.closeSubpath()
        context.fill(stem, with: color)
    }

    private static func skyline(_ context: inout GraphicsContext, _ size: CGSize, base: Double, tallest: Double,
                                width: Double, seed: UInt64, color: Color, lit: Double) {
        var random = Scatter(seed: seed)
        var x = 0.0
        while x < size.width {
            let wide = width * (0.5 + random.next()), tall = tallest * (0.25 + 0.75 * random.next())
            context.fill(Path(CGRect(x: x, y: base - tall, width: wide, height: tall)), with: .color(color))
            for wx in stride(from: x + 4, to: x + wide - 4, by: 7) {
                for wy in stride(from: base - tall + 6, to: base - 4, by: 9) where random.next() < lit {
                    context.fill(Path(CGRect(x: wx, y: wy, width: 2, height: 3)), with: .color(rgb(255, 208, 130, 0.7)))
                }
            }
            x += wide + 3
        }
    }
}

struct AmbienceSettings: View {
    @Environment(Store.self) private var store
    @AppStorage(Backdrop.key) private var chosen = Backdrop.box
    @AppStorage(Backdrop.motionKey) private var motion = true
    @AppStorage(Backdrop.pictureKey) private var pictureName = ""
    @AppStorage(Backdrop.dimKey) private var dim = 0.35
    @AppStorage(Backdrop.panelKey) private var panels = 0.82
    @AppStorage(Backdrop.galleryHeroesKey) private var galleryHeroes = true
    @AppStorage(Backdrop.galleryBackgroundsKey) private var galleryBackgrounds = true
    @AppStorage(Backdrop.gallerySecondsKey) private var gallerySeconds = 10
    @AppStorage(Backdrop.galleryRevisionKey) private var galleryRevision = 0
    @State private var pictures: [String] = []
    @State private var galleryCount = 0

    var body: some View {
        Form {
            Picker("Ambience", selection: $chosen) {
                ForEach(Backdrop.allCases, id: \.self) { Text($0.title).font(Theme.row).tag($0) }
            }
            if chosen == .gallery {
                Section("Game Gallery") {
                    LabeledContent("My gallery pictures", value: galleryCount.formatted())
                    HStack {
                        Button("Add Images…") { add(to: Backdrop.galleryFolder(in: store.root)) }
                        Button("Show Folder") { show(Backdrop.galleryFolder(in: store.root)) }
                    }
                    Toggle("Heroes from my library", isOn: $galleryHeroes)
                    Toggle("Pictures from the backgrounds folder", isOn: $galleryBackgrounds)
                    Picker("Each picture stays", selection: $gallerySeconds) {
                        ForEach([5, 10, 20, 60], id: \.self) { Text("\($0) seconds").font(Theme.row).tag($0) }
                    }
                    Text("The app brings no pictures. Yours stay in your data folder and travel with Export Data.")
                        .font(Theme.caption).foregroundStyle(.secondary)
                }
            }
            if chosen == .picture {
                if pictures.isEmpty {
                    Text("The folder is empty. Add your own pictures of the game; they stay on this Mac.")
                        .foregroundStyle(.secondary)
                } else {
                    Picker("Picture", selection: $pictureName) {
                        ForEach(pictures, id: \.self) { Text(Backdrop.label($0)).font(Theme.row).tag($0) }
                    }
                }
                HStack {
                    Button("Add Images…") { add(to: Backdrop.folder(in: store.root)) }
                    Button("Show Folder") { show(Backdrop.folder(in: store.root)) }
                }
            }
            Slider(value: $dim, in: 0...0.8) { Text("Dim the background") }
            Slider(value: $panels, in: 0.35...0.95) { Text("Panel opacity") }
            Toggle("Animations", isOn: $motion)
            Text("Animations also stop when Reduce Motion is on in System Settings.")
                .font(Theme.caption).foregroundStyle(.secondary)
        }
        .formStyle(.grouped)
        .onChange(of: chosen, initial: true) { reload() }
        // Pictures may have been dropped into the folder from Finder.
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in reload() }
    }

    private func reload() {
        pictures = Backdrop.pictures(in: store.root)
        if !pictures.contains(pictureName) { pictureName = pictures.first ?? "" }
        let count = Backdrop.images(in: Backdrop.galleryFolder(in: store.root)).count
        // Tells a gallery on screen that the folder changed.
        if count != galleryCount {
            galleryCount = count
            galleryRevision += 1
        }
    }

    private func create(_ folder: URL) {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    }

    private func show(_ folder: URL) {
        create(folder)
        NSWorkspace.shared.open(folder)
    }

    private func add(to folder: URL) {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.allowedContentTypes = [.image]
        guard panel.runModal() == .OK else { return }
        create(folder)
        for url in panel.urls {
            let copy = folder.appending(path: url.lastPathComponent)
            // A picture that is already there is kept.
            if !FileManager.default.fileExists(atPath: copy.path) { try? FileManager.default.copyItem(at: url, to: copy) }
        }
        reload()
    }
}
