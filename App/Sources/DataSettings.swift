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
    func exportData(to destination: URL, parts: Set<DataPack.Part> = Set(DataPack.Part.allCases),
                    discard: @escaping @Sendable (URL) throws -> Void = { try Store.moveToTrash($0) }) async throws {
        try await copyData(to: destination, parts: parts, discard: discard)
    }

    /// One copy at a time: a second one to the same place would only get in the way of the first.
    private func copyData(to destination: URL, parts: Set<DataPack.Part> = Set(DataPack.Part.allCases),
                          discard: @escaping @Sendable (URL) throws -> Void) async throws {
        guard copying == nil else { throw CancellationError() }
        copying = (0, 0)
        defer { copying = nil; copyTask = nil; cancellingCopy = false }
        let library = root
        let task = Task.detached {
            try DataPack.export(library: library, to: destination, parts: parts, progress: { done, total in
                Task { @MainActor in
                    // Late reports, after the copy ended or out of order, are ignored.
                    if let current = self.copying, done >= current.done { self.copying = (done, total) }
                }
            }, discard: discard)
        }
        copyTask = task
        try await task.value
    }

    /// Keeps the data in another folder. One that already holds data is used as it is; otherwise the
    /// current data is copied there first. Returns the folder left behind when a copy was made.
    @discardableResult
    func moveData(to chosen: URL) async throws -> URL? {
        let destination = DataPack.home(in: chosen)
        if (try? DataPack.check(destination)) != nil {
            use(destination)
            return nil
        }
        let library = root
        // A library that was never saved has no index, and the folder would not be recognised.
        try JSONEncoder().encode(db).write(to: library.appending(path: "library.json"), options: .atomic)
        try await copyData(to: destination) { try FileManager.default.removeItem(at: $0) }
        use(destination)
        return library
    }

    /// Replaces everything with the content of a data folder. The old data goes to the Trash.
    func loadData(from pack: URL, discard: (URL) throws -> Void = Store.moveToTrash) async throws {
        let library = root
        let staged = try await Task.detached { try DataPack.stage(pack, in: library) }.value
        let carried = DataPack.items.filter { FileManager.default.fileExists(atPath: staged.appending(path: $0).path) }
        let old = try DataPack.setAside(library, items: carried)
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
    @State private var leftover: URL?
    @State private var choosingParts = false

    var body: some View {
        Form {
            Section {
                LabeledContent("Cards", value: store.db.cards.count.formatted())
                LabeledContent("Documents", value: store.db.documents.count.formatted())
            }
            Section("Data Location") {
                Text(verbatim: store.root.path(percentEncoded: false)).font(Theme.caption).textSelection(.enabled)
                if let copying = store.copying {
                    ProgressView(value: Double(copying.done), total: Double(max(copying.total, 1))) {
                        Text("Copying data: \(copying.done.formatted(.byteCount(style: .file))) of \(copying.total.formatted(.byteCount(style: .file)))")
                    }
                    Text("Keep IADB open until the copy ends. You can close this window.")
                        .font(Theme.caption).foregroundStyle(.secondary)
                    Button(store.cancellingCopy ? "Cancelling…" : "Cancel Copy") { store.cancelCopy() }
                        .disabled(store.cancellingCopy)
                }
                Button("Change Location…", action: relocate)
                if store.external {
                    Button("Use This Mac") { store.use(nil) }
                }
                Text("The data can live on another disk or a NAS. A folder that already holds IADB data is used as it is; otherwise the current data is copied there.")
                    .font(Theme.caption).foregroundStyle(.secondary)
            }
            .disabled(busy || store.copying != nil)
            Section {
                Button("Export Data…") { choosingParts = true }
                Button("Load Data Folder…", action: choose)
                Button("Erase All Data…", role: .destructive) { erasing = true }
                Text("A data folder holds your cards, documents, pictures, fonts and the game in progress. IADB ships without any of it.")
                    .font(Theme.caption).foregroundStyle(.secondary)
            }
            .disabled(busy || store.copying != nil)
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
            if busy && store.copying == nil { ProgressView() }
        }
        .formStyle(.grouped)
        .sheet(isPresented: $choosingParts) { BackupParts(library: store.root, export: export) }
        // An alert cannot be missed; a line under the buttons fell below the window.
        .alert(outcome ?? "", isPresented: Binding(get: { outcome != nil }, set: { if !$0 { outcome = nil } })) {
            Button("OK") {}
        }
        .confirmationDialog("Move the old copy to the Trash?", isPresented: Binding(get: { leftover != nil }, set: { if !$0 { leftover = nil } }),
                            presenting: leftover) { folder in
            Button("Move to Trash", role: .destructive) {
                run(String(localized: "The old copy was moved to the Trash.")) {
                    // Only the app's own items: the folder itself may hold other things.
                    if let old = try DataPack.setAside(folder) { try Store.moveToTrash(old) }
                }
            }
            Button("Keep It", role: .cancel) {}
        } message: { folder in
            Text("The data is now in the new location. The old copy is still in \(folder.path(percentEncoded: false)).")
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
            Text("What that folder holds replaces yours, which is moved to the Trash. What it does not hold stays.")
        }
    }

    private func relocate() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.message = String(localized: "Choose where to keep the data, on this Mac, another disk or a NAS.")
        guard panel.runModal() == .OK, let url = panel.url else { return }
        busy = true
        Task {
            do { leftover = try await store.moveData(to: url) }
            catch is CancellationError { outcome = String(localized: "The copy was cancelled. Nothing changed.") }
            catch { outcome = error.localizedDescription }
            busy = false
        }
    }

    private func export(_ parts: Set<DataPack.Part>) {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "IADB-Data"
        panel.message = String(localized: "Keep this folder private: it holds your own copies of the game.")
        guard panel.runModal() == .OK, let url = panel.url else { return }
        run(String(localized: "Data exported to \(url.path).")) { try await store.exportData(to: url, parts: parts) }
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
            } catch is CancellationError {
                outcome = String(localized: "The copy was cancelled. Nothing changed.")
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

/// What goes into a backup. The library and the game in progress always do.
private struct BackupParts: View {
    let library: URL
    let export: (Set<DataPack.Part>) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var parts = Set(DataPack.Part.allCases)
    @State private var sizes: [DataPack.Part: Int64]?

    var body: some View {
        VStack(spacing: 0) {
            Form {
                Section("What to back up") {
                    ForEach(DataPack.Part.allCases, id: \.self) { part in
                        Toggle(isOn: Binding(get: { parts.contains(part) },
                                             set: { if $0 { parts.insert(part) } else { parts.remove(part) } })) {
                            LabeledContent {
                                if let sizes { Text(sizes[part, default: 0].formatted(.byteCount(style: .file))) }
                                else { ProgressView().controlSize(.small) }
                            } label: { Text(title(part)) }
                        }
                    }
                    Text("The list of your cards and documents and the game in progress are always included. What you leave out stays as it was in an earlier backup.")
                        .font(Theme.caption).foregroundStyle(.secondary)
                }
            }
            .formStyle(.grouped)
            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Continue…") { dismiss(); export(parts) }.keyboardShortcut(.defaultAction)
            }
            .padding()
        }
        .frame(width: 460, height: 430)
        .task {
            let library = library
            sizes = await Task.detached { DataPack.sizes(in: library) }.value
        }
    }

    private func title(_ part: DataPack.Part) -> LocalizedStringKey {
        switch part {
        case .models: "3D Library"
        case .cards: "Cards"
        case .documents: "Documents"
        case .table: "Tiles, tokens and components"
        case .pictures: "Fonts, backgrounds and gallery"
        case .audio: "Audio"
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
                Tab("Audio", systemImage: "speaker.wave.2") { AudioSettings() }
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
