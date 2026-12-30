//
//  Theme.swift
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

/// The look of a tabletop space campaign, from colours and fonts that ship with macOS; no artwork or logos.
enum Theme {
    static let background = Color(red: 0.051, green: 0.039, blue: 0.035)
    static let panel = Color(red: 0.102, green: 0.098, blue: 0.11)
    /// Hologram blue, for frames.
    static let line = Color(red: 0.27, green: 0.66, blue: 0.95)
    /// Opening-crawl gold, for titles and whatever is selected.
    static let accent = Color(red: 1, green: 0.8, blue: 0.2)
    /// The red stripe of the cards, for the main action.
    static let stripe = Color(red: 0.65, green: 0.184, blue: 0.169)
    static let strain = Color(red: 0.27, green: 0.66, blue: 0.95)
    static let danger = Color(red: 0.95, green: 0.22, blue: 0.2)
    static let warning = Color(red: 1, green: 0.52, blue: 0.16)

    /// The alphabet of the films, offered as a third language for those who can read it. Text stays
    /// English underneath; only the letters change. Read once: changing it restarts the app.
    private(set) nonisolated(unsafe) static var aurebesh = false
    private(set) nonisolated(unsafe) static var hasAurebeshFont = false
    static let aurebeshKey = "aurebesh"

    private static func alien(_ size: CGFloat) -> Font { .custom("AurebeshAF-Canon", size: size) }

    /// A DIN face for titles and a serif for text, as the game's cards have.
    static func display(_ size: CGFloat) -> Font {
        aurebesh ? alien(size * 0.7) : .custom("DINAlternate-Bold", size: size * 0.86)
    }
    static func text(_ size: CGFloat, bold: Bool = false) -> Font {
        aurebesh ? alien(size * 0.88) : .custom(bold ? "Palatino-Bold" : "Palatino-Roman", size: size)
    }
    /// The figure cards on the table keep their own lettering: Libre Franklin, and the player's Star Jedi.
    static func plate(_ size: CGFloat) -> Font {
        aurebesh ? alien(size * 0.7) : .custom("LibreFranklin-Thin_Bold", size: size * 0.82)
    }
    static func plateText(_ size: CGFloat, bold: Bool = false) -> Font {
        aurebesh ? alien(size * 0.88) : .custom(bold ? "LibreFranklin-Thin_Bold" : "LibreFranklin-Thin_Regular", size: size)
    }

    static var body: Font { text(12.5) }
    static var caption: Font { text(11) }
    static var caption2: Font { text(10) }
    static var callout: Font { text(12) }
    /// For rows and pickers, which do not take the environment's font by themselves.
    static var row: Font? { text(13) }
    static var number: Font { text(15) }

    /// Makes the bundled fonts and the player's own available to this process.
    static func registerFonts(library: URL) {
        let own = (try? FileManager.default.contentsOfDirectory(at: library.appending(path: "fonts"),
                                                                includingPropertiesForKeys: nil)) ?? []
        let bundled = Bundle.main.urls(forResourcesWithExtension: "ttf", subdirectory: nil) ?? []
        for url in bundled + own where ["ttf", "otf"].contains(url.pathExtension.lowercased()) {
            CTFontManagerRegisterFontsForURL(url as CFURL, .process, nil)
        }
        hasAurebeshFont = NSFont(name: "AurebeshAF-Canon", size: 12) != nil
        aurebesh = hasAurebeshFont && UserDefaults.standard.bool(forKey: aurebeshKey)
    }

    static func color(for category: CardCategory) -> Color {
        switch category {
        case .weapon, .enemy, .villain: danger
        case .item, .equipment, .reward: warning
        case .command, .agenda, .deployment: Color(red: 0.69, green: 0.42, blue: 1)
        case .mission, .ally: Color(red: 0.27, green: 0.88, blue: 0.63)
        default: line
        }
    }
}

/// Rectangle with the top-left and bottom-right corners cut off.
struct Chamfered: InsettableShape {
    var cut: CGFloat = 14
    var inset: CGFloat = 0

    func path(in rect: CGRect) -> Path {
        let r = rect.insetBy(dx: inset, dy: inset)
        var path = Path()
        path.move(to: CGPoint(x: r.minX + cut, y: r.minY))
        path.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        path.addLine(to: CGPoint(x: r.maxX, y: r.maxY - cut))
        path.addLine(to: CGPoint(x: r.maxX - cut, y: r.maxY))
        path.addLine(to: CGPoint(x: r.minX, y: r.maxY))
        path.addLine(to: CGPoint(x: r.minX, y: r.minY + cut))
        path.closeSubpath()
        return path
    }

    func inset(by amount: CGFloat) -> Chamfered {
        var copy = self
        copy.inset += amount
        return copy
    }
}

extension View {
    func neonPanel() -> some View { modifier(NeonPanel()) }

    /// A large title.
    func starTitle(_ size: CGFloat) -> some View {
        font(Theme.display(size * 1.15))
    }

    /// A heading on a figure card, in the film lettering when the player has it in the data folder.
    func plateTitle(_ size: CGFloat) -> some View {
        let jedi = !Theme.aurebesh && NSFont(name: "StarJedi", size: 12) != nil
        return font(jedi ? .custom("StarJedi", size: size * 0.7) : Theme.plate(size)).textCase(.lowercase)
    }

    func sectionTitle() -> some View {
        font(Theme.display(16)).textCase(Theme.aurebesh ? nil : .uppercase).foregroundStyle(Theme.accent)
    }
}

/// A framed panel, as see-through as the player likes so the scene behind can show.
private struct NeonPanel: ViewModifier {
    @AppStorage(Backdrop.panelKey) private var opacity = 0.82

    func body(content: Content) -> some View {
        content
            .background(Theme.panel.opacity(opacity), in: Chamfered())
            .overlay(Chamfered().strokeBorder(Theme.line, lineWidth: 1))
            .clipShape(Chamfered())
    }
}

/// A segmented control. The system's own cannot change its lettering, so Aurebesh gets buttons instead.
struct Segments<Value: Hashable>: View {
    let title: LocalizedStringKey
    @Binding var selection: Value
    let options: [(value: Value, label: LocalizedStringKey)]

    var body: some View {
        if Theme.aurebesh {
            HStack(spacing: 4) {
                ForEach(options, id: \.value) { option in
                    Button(option.label) { selection = option.value }
                        .buttonStyle(NeonButtonStyle(selected: selection == option.value))
                }
            }
            .fixedSize()
        } else {
            Picker(title, selection: $selection) {
                ForEach(options, id: \.value) { Text($0.label).tag($0.value) }
            }
            .pickerStyle(.segmented).labelsHidden().fixedSize()
        }
    }
}

struct NeonButtonStyle: ButtonStyle {
    var selected = false
    /// The main action of a screen, in the cards' red.
    var primary = false
    /// Lettered as the figure cards are.
    var plate = false

    func makeBody(configuration: Configuration) -> some View {
        Face(configuration: configuration, selected: selected, primary: primary, plate: plate)
    }

    /// A view of its own, because only a view can tell that its button is disabled.
    private struct Face: View {
        let configuration: Configuration
        let selected: Bool
        let primary: Bool
        let plate: Bool
        @Environment(\.isEnabled) private var enabled

        var body: some View {
            let lit = enabled && (selected || configuration.isPressed)
            configuration.label
                // Aurebesh has a single case and is already wide: no capitals or spacing to add.
                .font(plate ? Theme.plate(15) : Theme.display(15)).textCase(Theme.aurebesh ? nil : .uppercase).kerning(Theme.aurebesh ? 0 : 1)
                // A long label shrinks rather than breaking in two.
                .lineLimit(1).minimumScaleFactor(0.7)
                .padding(.horizontal, 8)
                .frame(minWidth: 28, minHeight: 26)
                .foregroundStyle(!enabled ? Color(white: 0.5) : lit ? Theme.background : primary ? .white : Theme.accent)
                .background(!enabled ? Color(white: 0.22) : lit ? Theme.accent : primary ? Theme.stripe : Theme.panel,
                            in: Chamfered(cut: 7))
                .overlay(Chamfered(cut: 7).strokeBorder(enabled ? Theme.line : Color(white: 0.34), lineWidth: 1))
                .contentShape(.rect)
        }
    }
}

/// The game's own wordmark when the player has one in the data folder ("branding/logo.png"), else the app's name.
struct Wordmark: View {
    let size: CGFloat
    @Environment(Store.self) private var store

    var body: some View {
        if let logo = NSImage(contentsOf: store.root.appending(path: "branding/logo.png")) {
            Image(nsImage: logo).resizable().scaledToFit().frame(maxWidth: size * 4.4)
                .frame(minHeight: size * 1.6)
                .accessibilityLabel(Text(verbatim: "IADB"))
        } else {
            Text(verbatim: "IADB").font(Theme.display(size)).foregroundStyle(Theme.accent)
        }
    }
}
