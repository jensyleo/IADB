//
//  IADBApp.swift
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
import UniformTypeIdentifiers

@main
struct IADBApp: App {
    @State private var store = Store()

    init() {
        Theme.registerFonts(library: Store.defaultRoot)
        AppKitLettering.install(aurebesh: Theme.aurebesh)
    }

    var body: some Scene {
        Window("IADB", id: "main") {
            Group {
                if store.unavailable { UnavailableData() } else { RootView() }
            }
                .environment(store)
                .environment(\.font, Theme.body)
                .preferredColorScheme(.dark)
                .tint(Theme.accent)
                .frame(minWidth: 1000, minHeight: 640)
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentMinSize)
        .defaultSize(width: 1280, height: 820)
        .commands {
            CommandGroup(replacing: .appInfo) {
                AboutMenuButton()
                Button("Uninstall IADB…") { Uninstaller.confirmAndUninstall() }
            }
            CommandGroup(after: .newItem) {
                Button("Import Files…") { chooseFiles(into: store) }
                    .keyboardShortcut("i")
                    .disabled(store.unavailable)
            }
            CommandGroup(replacing: .help) {
                HelpMenuButton()
                    .keyboardShortcut("?")
            }
            PanelCommands(store: store)
        }

        Window("About IADB", id: "about") {
            AboutView()
                .environment(store)
                .environment(\.font, Theme.body)
                .preferredColorScheme(.dark)
        }
        .windowResizability(.contentSize)

        Window("IADB Help", id: "help") {
            HelpView()
                .environment(\.font, Theme.body)
        }
    }
}

private struct HelpMenuButton: View {
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button("IADB Help") { openWindow(id: "help") }
    }
}

/// Shown instead of the app while the chosen data folder cannot be reached.
private struct UnavailableData: View {
    @Environment(Store.self) private var store

    var body: some View {
        VStack(spacing: 12) {
            EmptyNotice(title: "Data Folder Not Available", symbol: "externaldrive.badge.xmark",
                        detail: "Connect the disk or NAS that holds your data, then try again.")
                .fixedSize(horizontal: false, vertical: true)
            Text(verbatim: store.root.path(percentEncoded: false)).font(Theme.caption).foregroundStyle(.secondary)
            HStack {
                Button("Try Again") { store.reload() }.keyboardShortcut(.defaultAction)
                Button("Choose Folder…", action: choose)
                Button("Use This Mac") { store.use(nil) }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.background)
    }

    private func choose() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.message = String(localized: "Choose the folder that holds your data.")
        guard panel.runModal() == .OK, let url = panel.url else { return }
        let folder = DataPack.home(in: url)
        if (try? DataPack.check(folder)) != nil { store.use(folder) }
    }
}

/// One panel for everything the app can read: files or whole folders.
@MainActor
func chooseFiles(into store: Store) {
    let panel = NSOpenPanel()
    panel.canChooseFiles = true
    panel.canChooseDirectories = true
    panel.allowsMultipleSelection = true
    panel.allowedContentTypes = [.image, .pdf, .json, .folder]
    panel.message = String(localized: "Choose card images, rulebooks, PDFs or whole folders.")
    panel.prompt = String(localized: "Import")
    guard panel.runModal() == .OK else { return }
    Task { await store.importFiles(panel.urls) }
}

struct RootView: View {
    enum Section: Hashable {
        case table, campaign, rules, manuals, library, heroes, figures, models, tiles, markers, dice, components, collection, documents, resources, favorites
        case shelf(UUID)

        var title: LocalizedStringKey {
            switch self {
            case .table: "Game Table"
            case .campaign: "Campaign"
            case .rules: "Rulebooks"
            case .manuals: "Manuals by Box"
            case .library: "Cards"
            case .documents: "All Documents"
            case .heroes: "Heroes"
            case .figures: "Figures"
            case .models: "3D Library"
            case .tiles: "Tiles and Maps"
            case .markers: "Tokens and Conditions"
            case .dice: "Dice"
            case .components: "Components"
            case .collection: "My Collection"
            case .resources: "Resources"
            case .favorites, .shelf: "Favorites"
            }
        }

        /// The sections the Go menu reaches, in the order of the sidebar.
        static var numbered: [Section] { [.table, .rules, .manuals, .library, .heroes, .figures, .tiles, .markers, .collection, .documents] }
        /// The rest of them, listed after those without a shortcut.
        static var others: [Section] { [.campaign, .models, .dice, .components, .resources] }

        var icon: String {
            switch self {
            case .table: "rectangle.3.group"
            case .campaign: "flag"
            case .rules: "book"
            case .manuals: "shippingbox"
            case .library: "square.grid.2x2"
            case .documents: "doc.richtext"
            case .heroes: "person.2"
            case .figures: "figure.stand"
            case .models: "cube"
            case .tiles: "map"
            case .markers: "hexagon"
            case .dice: "die.face.5"
            case .components: "puzzlepiece"
            case .collection: "checklist"
            case .resources: "link"
            case .favorites: "star"
            case .shelf: "folder"
            }
        }
    }

    private static let groups: [(title: LocalizedStringKey, id: String, sections: [Section])] = [
        ("Play", "play", [.table, .campaign]),
        ("Rules", "rules", [.rules, .manuals]),
        ("Collection", "collection", [.library, .heroes, .figures, .models, .tiles, .markers, .dice, .components, .collection]),
        ("Manage", "manage", [.documents, .resources]),
    ]

    @Environment(Store.self) private var store
    @State private var section: Section? = .table
    @State private var showingSettings = false
    @State private var searching = false
    @State private var editedShelf: Shelf?
    @State private var doomedShelf: Shelf?

    var body: some View {
        NavigationSplitView {
            List(selection: $section) {
                ForEach(Self.groups, id: \.id) { group in
                    SwiftUI.Section {
                        ForEach(group.sections, id: \.self) { item in
                            Label(item.title, systemImage: item.icon).font(Theme.row).lineLimit(1).minimumScaleFactor(0.7).tag(item)
                                .listItemTint(Theme.accent)
                        }
                    } header: {
                        Text(group.title).sectionTitle()
                    }
                }
                SwiftUI.Section {
                    Label("Favorites", systemImage: "star").font(Theme.row).lineLimit(1).minimumScaleFactor(0.7).tag(Section.favorites)
                        .listItemTint(Theme.accent)
                    ForEach(store.db.shelves) { shelf in
                        Label(shelf.name, systemImage: shelf.isSmart ? "folder.badge.gearshape" : "folder")
                            .font(Theme.row)
                            .listItemTint(Theme.accent)
                            .tag(Section.shelf(shelf.id))
                            .contextMenu {
                                Button("Edit Folder…") { editedShelf = shelf }
                                Button("Delete Folder…", role: .destructive) { doomedShelf = shelf }
                            }
                    }
                    Button { editedShelf = Shelf(name: "") } label: { Label("New Folder…", systemImage: "plus").font(Theme.row) }
                        .buttonStyle(.plain).foregroundStyle(.secondary)
                } header: {
                    Text("My Folders").sectionTitle()
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.background)
            .navigationSplitViewColumnWidth(min: 215, ideal: 225)
            .safeAreaInset(edge: .top) {
                Wordmark(size: 44)
                    .frame(maxWidth: .infinity).padding(.horizontal, 10).padding(.vertical, 6)
            }
            .safeAreaInset(edge: .bottom) {
                VStack(alignment: .leading, spacing: 6) {
                    if let status = store.importStatus {
                        Text(status).font(Theme.caption).foregroundStyle(.secondary)
                    }
                    LanguagePicker()
                    Button { showingSettings = true } label: { Label("Settings…", systemImage: "gearshape").font(Theme.row) }
                    Button { chooseFiles(into: store) } label: { Label("Import Files…", systemImage: "square.and.arrow.down").font(Theme.row) }
                        .controlSize(.large)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(10)
                // Opaque, so the folders scrolled underneath do not show through.
                .background(Theme.background)
            }
        } detail: {
            Group {
                switch section ?? .table {
                case .table: TableView()
                case .campaign: CampaignView()
                case .library: LibraryView()
                case .heroes: HeroesView()
                case .figures: FiguresView()
                case .models: ModelsView()
                case .tiles: TilesView()
                case .markers: MarkersView()
                case .dice: DiceView()
                case .components: ComponentsView()
                case .collection: CollectionView()
                case .resources: ResourcesView()
                case .favorites: ShelfView(shelfID: nil).id(Section.favorites)
                case .shelf(let id): ShelfView(shelfID: id).id(id)
                case .rules: DocumentsView(scope: .rules).id(RootView.Section.rules)
                case .manuals: DocumentsView(scope: .manuals).id(RootView.Section.manuals)
                case .documents: DocumentsView(scope: .all).id(RootView.Section.documents)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            // Lists and text need a calmer backdrop than the table, whose panels already carry one.
            .background(Theme.background.opacity((section ?? .table) == .table ? 0 : 0.78))
            .background(BackdropView())
            .toolbarBackground(.hidden, for: .windowToolbar)
            .id(store.dataVersion)
        }
        .onReceive(NotificationCenter.default.publisher(for: .goToSection)) { note in
            if let index = note.object as? Int { section = (Section.numbered + Section.others)[index] }
        }
        .onReceive(NotificationCenter.default.publisher(for: .showSettings)) { _ in showingSettings = true }
        .sheet(isPresented: $showingSettings) { SettingsView().environment(store) }
        .onReceive(NotificationCenter.default.publisher(for: .findCard)) { _ in searching = true }
        .sheet(isPresented: $searching) { SearchSheet().environment(store) }
        .letteredButtons()
        .overlay { HyperspaceJump(round: store.db.session.round) }
        .soundtrack(store)
        .sheet(item: $editedShelf) { shelf in
            ShelfSheet(shelf: shelf) { section = .shelf($0) }
        }
        .confirmationDialog("Delete the folder “\(doomedShelf?.name ?? "")”?",
                            isPresented: Binding(get: { doomedShelf != nil }, set: { if !$0 { doomedShelf = nil } }),
                            presenting: doomedShelf) { shelf in
            Button("Delete", role: .destructive) {
                if section == .shelf(shelf.id) { section = .documents }
                store.db.shelves.removeAll { $0.id == shelf.id }
            }
        } message: { _ in
            Text("Only the folder is removed; its documents and cards stay in the library.")
        }
        #if DEBUG
        // Lets an import be run and checked without driving the interface.
        .task {
            // Runs export, erase and load in a row, on a copy of the library.
            guard let path = UserDefaults.standard.string(forKey: "DataCycle"),
                  UserDefaults.standard.string(forKey: "LibraryPath") != nil else { return }
            do {
                @MainActor func count() -> String { "cards=\(store.db.cards.count) documents=\(store.db.documents.count) players=\(store.db.session.players.count)" }
                let remove = { (url: URL) in try FileManager.default.removeItem(at: url) }
                print("DATA before \(count())")
                try await store.exportData(to: URL(filePath: path))
                try store.eraseData(discard: remove)
                print("DATA erased \(count())")
                try await store.loadData(from: URL(filePath: path), discard: remove)
                print("DATA loaded \(count())")
            } catch {
                print("DATA failed \(error)")
            }
            fflush(stdout)
        }
        .task {
            guard let path = UserDefaults.standard.string(forKey: "ImportPath") else { return }
            await store.importFiles([URL(filePath: path)])
            print("IMPORT \(store.importStatus ?? "") cards=\(store.db.cards.count) documents=\(store.db.documents.count) error=\(store.errorMessage ?? "-")")
            fflush(stdout)
        }
        #endif
        .dropDestination(for: URL.self) { urls, _ in
            Task { await store.importFiles(urls.filter(\.isFileURL)) }
            return true
        }
        .alert("IADB", isPresented: Binding(get: { store.errorMessage != nil }, set: { if !$0 { store.errorMessage = nil } })) {
            Button("OK") {}
        } message: {
            Text(store.errorMessage ?? "")
        }
    }
}
