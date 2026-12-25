//
//  DataSettings.swift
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
import IADBCore
import SwiftUI

extension Store {
    func exportData(to destination: URL,
                    discard: @escaping @Sendable (URL) throws -> Void = { try Store.moveToTrash($0) }) async throws {
        let library = root
        try await Task.detached { try DataPack.export(library: library, to: destination, discard: discard) }.value
    }

    /// Replaces everything with the content of a data folder. The old data goes to the Trash.
    func loadData(from pack: URL, discard: (URL) throws -> Void = Store.moveToTrash) async throws {
        let library = root
        let staged = try await Task.detached { try DataPack.stage(pack, in: library) }.value
        let old = try DataPack.setAside(library)
        try DataPack.install(staged, into: library)
        reload()
        if let old { try discard(old) }
    }

    func eraseData(discard: (URL) throws -> Void = Store.moveToTrash) throws {
        let old = try DataPack.setAside(root)
        reload()
        if let old { try discard(old) }
    }

    nonisolated static func moveToTrash(_ url: URL) throws {
        try FileManager.default.trashItem(at: url, resultingItemURL: nil)
    }
}

struct DataSettings: View {
    @Environment(Store.self) private var store
    @State private var busy = false
    @State private var outcome: String?
    @State private var erasing = false
    @State private var unread = 0
    @State private var incoming: URL?

    var body: some View {
        Form {
            Section {
                LabeledContent("Cards", value: store.db.cards.count.formatted())
                LabeledContent("Documents", value: store.db.documents.count.formatted())
            }
            Section {
                Button("Export Data…", action: export)
                Button("Load Data Folder…", action: choose)
                Button("Erase All Data…", role: .destructive) { erasing = true }
                Text("A data folder holds your cards, documents, pictures, fonts and the game in progress. IADB ships without any of it.")
                    .font(Theme.caption).foregroundStyle(.secondary)
            }
            .disabled(busy)
            Section {
                if let reading = store.reading {
                    ProgressView(value: Double(reading.done), total: Double(reading.total)) {
                        Text("Read \(reading.done) of \(reading.total) cards")
                    }
                    Button("Stop") { store.stopReading() }
                } else {
                    LabeledContent("Cards still to read", value: unread.formatted())
                    Button("Read Card Text") { store.readCardTexts() }.disabled(unread == 0 || busy)
                }
                Text("Reads what each card says, on this Mac, so that cards can be searched and filtered by ability. You can keep using the app, or stop and continue later.")
                    .font(Theme.caption).foregroundStyle(.secondary)
            }
            .onChange(of: store.reading == nil, initial: true) { unread = store.unreadCards.count }
            .onChange(of: store.dataVersion) { unread = store.unreadCards.count }
            if busy { ProgressView() }
        }
        .formStyle(.grouped)
        // An alert cannot be missed; a line under the buttons fell below the window.
        .alert(outcome ?? "", isPresented: Binding(get: { outcome != nil }, set: { if !$0 { outcome = nil } })) {
            Button("OK") {}
        }
        .confirmationDialog("Erase all data?", isPresented: $erasing) {
            Button("Erase All Data", role: .destructive) {
                run(String(localized: "All data was moved to the Trash.")) { try store.eraseData() }
            }
        } message: {
            Text("Cards, documents, pictures, fonts and the game in progress are moved to the Trash. Export them first if you want to load them again.")
        }
        .confirmationDialog("Replace the current data?", isPresented: Binding(get: { incoming != nil }, set: { if !$0 { incoming = nil } }),
                            presenting: incoming) { folder in
            Button("Load and Replace", role: .destructive) { load(folder) }
        } message: { _ in
            Text("The data you have now is moved to the Trash.")
        }
    }

    private func export() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "IADB-Data"
        panel.message = String(localized: "Keep this folder private: it holds your own copies of the game.")
        guard panel.runModal() == .OK, let url = panel.url else { return }
        run(String(localized: "Data exported to \(url.path).")) { try await store.exportData(to: url) }
    }

    private func choose() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.message = String(localized: "Choose a folder made with Export Data.")
        guard panel.runModal() == .OK, let url = panel.url else { return }
        if store.db.cards.isEmpty && store.db.documents.isEmpty { load(url) } else { incoming = url }
    }

    private func load(_ folder: URL) {
        run(String(localized: "Data loaded.")) { try await store.loadData(from: folder) }
    }

    private func run(_ success: String, _ work: @escaping () async throws -> Void) {
        busy = true
        outcome = nil
        Task {
            do {
                try await work()
                outcome = success
            } catch let failure as DataPack.Failure {
                outcome = switch failure {
                case .notADataFolder: String(localized: "That folder is not an IADB data folder.")
                case .destinationExists: String(localized: "That folder already exists and is not an IADB data folder. Choose another name.")
                case .insideLibrary: String(localized: "Choose a folder outside the app's own data.")
                }
            } catch {
                outcome = error.localizedDescription
            }
            busy = false
        }
    }
}

/// Which panels of the table are on screen, the same switches as the View menu.
private struct PanelSettings: View {
    @AppStorage(PanelKey.showSide) private var showSide = true
    @AppStorage(PanelKey.showLog) private var showLog = false
    @AppStorage(PowerToken.houseRulesKey) private var houseRules = false

    var body: some View {
        Form {
            Section("Game Table") {
                Toggle("Side Panel", isOn: $showSide)
                Toggle("Game Log", isOn: $showLog)
                Button("Reset Panel Sizes") { PanelKey.sizes.forEach(UserDefaults.standard.removeObject(forKey:)) }
            }
            Section("House rules") {
                Toggle("No limit on Power tokens", isOn: $houseRules)
                Text("The official rules let a figure hold 2 Power tokens and spend 1 in each attack. Turn this on to hold and spend as many as you like.")
                    .font(Theme.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}

/// The settings, over the main window until Done or Esc.
struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            TabView {
                Tab("Ambience", systemImage: "sparkles") { AmbienceSettings() }
                Tab("View", systemImage: "rectangle.split.3x1") { PanelSettings() }
                Tab("Data", systemImage: "externaldrive") { DataSettings() }
            }
            Divider()
            HStack {
                Spacer()
                Button("Done") { dismiss() }.keyboardShortcut(.defaultAction)
            }
            .padding(12)
        }
        .padding(.top, 8)
        .frame(width: 560, height: 620)
        .closesOnEscape { dismiss() }
        .letteredButtons()
    }
}
