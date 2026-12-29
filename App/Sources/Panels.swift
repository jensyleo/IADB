//
//  Panels.swift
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

/// Where the sizes and visibility of panels are remembered.
enum PanelKey {
    static let showSide = "showSidePanel", showLog = "showGameLog"
    static let side = "sidePanelWidth", empire = "empirePanelWidth", log = "gameLogHeight",
               documents = "documentsListWidth", heroes = "heroesListWidth"
    static let sizes = [side, empire, log, documents, heroes]
}

/// Named arrangements of the game table: which panels show, their sizes and the player mat.
struct LayoutMenu: View {
    private static let storage = "tableLayouts"
    private static let keys = ["showPlayerMat", "showHeroPanel", "playerMat",
                               PanelKey.showSide, PanelKey.showLog, PanelKey.side, PanelKey.empire, PanelKey.log]

    @State private var layouts = UserDefaults.standard.dictionary(forKey: Self.storage) as? [String: [String: NSNumber]] ?? [:]
    @State private var naming = false
    @State private var name = ""

    var body: some View {
        let names = layouts.keys.sorted { $0.localizedStandardCompare($1) == .orderedAscending }
        Menu("Layouts", systemImage: "rectangle.3.group") {
            ForEach(names, id: \.self) { layout in
                Button(layout) { apply(layout) }
            }
            if !names.isEmpty { Divider() }
            Button("Save Current Layout…") {
                name = ""
                naming = true
            }
            if !names.isEmpty {
                Menu("Delete Layout") {
                    ForEach(names, id: \.self) { layout in
                        Button(layout, role: .destructive) {
                            layouts[layout] = nil
                            UserDefaults.standard.set(layouts, forKey: Self.storage)
                        }
                    }
                }
            }
        }
        .labelStyle(.iconOnly).menuIndicator(.hidden).fixedSize()
        .help("Layouts")
        .alert("Save Current Layout…", isPresented: $naming) {
            TextField("Name", text: $name)
            Button("Save", action: save)
            Button("Cancel", role: .cancel) {}
        }
    }

    /// A layout saved under a name already in use replaces it.
    private func save() {
        let title = name.trimmingCharacters(in: .whitespaces)
        guard !title.isEmpty else { return }
        layouts[title] = Dictionary(uniqueKeysWithValues: Self.keys.compactMap { key in
            (UserDefaults.standard.object(forKey: key) as? NSNumber).map { (key, $0) }
        })
        UserDefaults.standard.set(layouts, forKey: Self.storage)
    }

    /// What was never changed when the layout was saved goes back to how it starts.
    private func apply(_ layout: String) {
        guard let saved = layouts[layout] else { return }
        for key in Self.keys {
            if let value = saved[key] {
                UserDefaults.standard.set(value, forKey: key)
            } else {
                UserDefaults.standard.removeObject(forKey: key)
            }
        }
    }
}

/// A thin bar between two panels; dragging it resizes the one the binding belongs to.
struct ResizeHandle: View {
    @Binding var length: Double
    let range: ClosedRange<Double>
    /// The bar between two columns; otherwise between two rows.
    var columns = true
    /// The resized panel is after the bar, so dragging towards it makes it smaller.
    var trailing = false

    @State private var start: Double?

    var body: some View {
        Color.clear
            .frame(width: columns ? 8 : nil, height: columns ? nil : 8)
            .overlay {
                Capsule().fill(Theme.line.opacity(0.5))
                    .frame(width: columns ? 2 : 36, height: columns ? 36 : 2)
            }
            .contentShape(Rectangle())
            .pointerStyle(columns ? .columnResize : .rowResize)
            .gesture(DragGesture(minimumDistance: 1, coordinateSpace: .global)
                .onChanged { drag in
                    let from = start ?? min(range.upperBound, max(range.lowerBound, length))
                    start = from
                    let moved = columns ? drag.translation.width : drag.translation.height
                    length = min(range.upperBound, max(range.lowerBound, from + (trailing ? -moved : moved)))
                }
                .onEnded { _ in start = nil })
            .accessibilityHidden(true)
    }
}

/// A box, pack or trait name from the catalog, in the language of the interface. The catalog is
/// written in English; names without a translation, such as characters, stay as they are.
func term(_ name: String) -> String {
    Bundle.main.localizedString(forKey: name, value: name, table: "GameTerms")
}

/// A card name with the words the app or the catalog added to it in the language of the interface.
/// The name printed on the card stays as it is.
func shownName(_ name: String) -> String {
    if let condition = PlayerCondition.allCases.first(where: { $0.rawValue.caseInsensitiveCompare(name) == .orderedSame }) {
        return condition.title
    }
    var result = name
    let added = [
        "(Wounded)": "(\(String(localized: "Wounded")))", "(Elite)": "(\(String(localized: "Elite")))",
        "(Unique)": "(\(String(localized: "Unique")))", "(Único)": "(\(String(localized: "Unique")))",
        "· Campaign": "· \(String(localized: "Campaign"))", "· Skirmish": "· \(String(localized: "Skirmish"))",
        "· Regular": "· \(String(localized: "Regular"))", "Alternate Art": String(localized: "Alternate Art"),
        "(Back)": "(\(String(localized: "Back")))", "(Front)": "(\(String(localized: "Front")))",
    ]
    for (word, shown) in added { result = result.replacingOccurrences(of: word, with: shown) }
    return result
}

/// What a screen says when it has nothing to show.
struct EmptyNotice: View {
    let title: LocalizedStringKey
    let symbol: String
    var detail: LocalizedStringKey?

    var body: some View {
        ContentUnavailableView {
            Label(title, systemImage: symbol).lettered()
        } description: {
            if let detail { Text(detail).lettered() }
        }
    }
}

extension View {
    /// SwiftUI gives lists, empty states and buttons a font of their own; in Aurebesh it is set on
    /// the text itself. Elsewhere nothing changes.
    @ViewBuilder func lettered() -> some View {
        if let font = Theme.row { self.font(font) } else { self }
    }

    /// In Aurebesh the system's buttons would keep their Latin letters, so the app's own are used.
    @ViewBuilder func letteredButtons() -> some View {
        if Theme.aurebesh { buttonStyle(NeonButtonStyle()) } else { self }
    }

    /// Esc runs `action`, whatever has the keyboard focus.
    func closesOnEscape(_ action: @escaping () -> Void) -> some View {
        background {
            Button("Close", action: action).keyboardShortcut(.cancelAction)
                .opacity(0).frame(width: 0, height: 0).accessibilityHidden(true)
        }
    }
}

/// What has happened in this game, newest at the bottom.
struct GameLogPanel: View {
    @Environment(Store.self) private var store

    private var text: String {
        store.db.session.log.map { "R\($0.round)  \($0.date.formatted(date: .omitted, time: .shortened))  \($0.text)" }
            .joined(separator: "\n")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("Game Log").sectionTitle()
                Spacer()
                Button("Copy", systemImage: "doc.on.doc") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(text, forType: .string)
                }
                .help("Copy")
                Button("Clear", systemImage: "trash") { store.db.session.log = [] }
                    .help("Clear")
            }
            .labelStyle(.iconOnly).buttonStyle(.borderless)
            .disabled(store.db.session.log.isEmpty)
            ScrollView {
                Text(store.db.session.log.isEmpty ? String(localized: "Nothing has happened yet.") : text)
                    .font(Theme.callout.monospacedDigit())
                    .foregroundStyle(store.db.session.log.isEmpty ? .secondary : .primary)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .defaultScrollAnchor(.bottom)
        }
        .padding(10)
    }
}

/// View, Go and Game menus.
struct PanelCommands: Commands {
    @AppStorage(PanelKey.showSide) private var showSide = true
    @AppStorage(PanelKey.showLog) private var showLog = false

    let store: Store

    var body: some Commands {
        CommandGroup(replacing: .appSettings) {
            Button("Settings…") { NotificationCenter.default.post(name: .showSettings, object: nil) }
                .keyboardShortcut(",")
        }
        CommandGroup(after: .sidebar) {
            Toggle("Side Panel", isOn: $showSide).keyboardShortcut("s", modifiers: [.command, .option])
            Toggle("Game Log", isOn: $showLog).keyboardShortcut("l")
            Button("Reset Panel Sizes") {
                PanelKey.sizes.forEach(UserDefaults.standard.removeObject(forKey:))
            }
            Divider()
        }
        CommandMenu("Go") {
            ForEach(Array(RootView.Section.numbered.enumerated()), id: \.offset) { index, section in
                Button(section.title) { NotificationCenter.default.post(name: .goToSection, object: index) }
                    // ⌘1 to ⌘9, and ⌘0 for the tenth.
                    .keyboardShortcut(KeyEquivalent(Character("\((index + 1) % 10)")))
            }
            Divider()
            ForEach(Array(RootView.Section.others.enumerated()), id: \.offset) { index, section in
                Button(section.title) {
                    NotificationCenter.default.post(name: .goToSection, object: RootView.Section.numbered.count + index)
                }
            }
        }
        CommandMenu("Game") {
            Button("Find Card…") { NotificationCenter.default.post(name: .findCard, object: nil) }.keyboardShortcut("f")
            Button("End Round") { store.db.session.endRound() }.keyboardShortcut("e")
        }
    }
}

extension Notification.Name {
    static let goToSection = Notification.Name("IADBGoToSection")
    static let findCard = Notification.Name("IADBFindCard")
    static let showSettings = Notification.Name("IADBShowSettings")
}

/// The About window: what the app is, its version and what it is not.
struct AboutView: View {
    @Environment(\.dismiss) private var dismiss

    private var version: String { Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "—" }

    var body: some View {
        VStack(spacing: 10) {
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 96, height: 96)
            Text(verbatim: "iadb").font(Theme.logo(40)).foregroundStyle(Theme.accent)
            Text("Version \(version)").foregroundStyle(.secondary)
            Text("A digital game table for your own board game cards.")
                .multilineTextAlignment(.center)
            Text("Unofficial fan project. It is not affiliated with or endorsed by the owners of the game, and it brings no game material.")
                .font(Theme.callout).foregroundStyle(.secondary).multilineTextAlignment(.center)
            Text("Copyright © 2026 Jensy Leonardo Martínez Cruz. Free software under the GNU General Public License v3.0, with NO WARRANTY.")
                .font(Theme.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
            Button("Done") { dismiss() }.keyboardShortcut(.defaultAction)
        }
        .padding(24)
        .frame(width: 400)
        .closesOnEscape { dismiss() }
        .letteredButtons()
    }
}

struct AboutMenuButton: View {
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button("About IADB") { openWindow(id: "about") }
    }
}
