//
//  Store.swift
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
import ImageIO
import AppKit
import Observation
import PDFKit
import UniformTypeIdentifiers

enum ImportError: LocalizedError {
    case unreadable(String)
    case locked(String)

    var errorDescription: String? {
        switch self {
        case .unreadable(let name): String(localized: "Could not read “\(name)”.")
        case .locked(let name): String(localized: "“\(name)” is password protected.")
        }
    }
}

/// Owns the user's private library: a JSON index, copies of the PDFs and card images.
@MainActor @Observable
final class Store {
    var db = Database() {
        didSet {
            guard db != oldValue else { return }
            if db.cards != oldValue.cards { storedIndex = nil }
            if !replacing && db.session != oldValue.session {
                // Writing the log changes `db` again; that change is not logged.
                replacing = true
                defer { replacing = false }
                db.session.record(since: oldValue.session)
            }
            save()
        }
    }
    /// Set while the data is being read, which is not something that happened at the table.
    @ObservationIgnored private var replacing = false
    var errorMessage: String?
    /// Progress while the text of the cards is being read; nil when it is not.
    private(set) var reading: (done: Int, total: Int)?
    /// How far a copy of the data is, in bytes. Kept here so that it outlives the settings window.
    var copying: (done: Int64, total: Int64)?
    @ObservationIgnored var copyTask: Task<Void, any Error>?
    var cancellingCopy = false

    func cancelCopy() {
        guard let copyTask else { return }
        cancellingCopy = true
        copyTask.cancel()
    }
    @ObservationIgnored private var readingTask: Task<Void, Never>?
    /// Progress or result of the last image import.
    private(set) var importStatus: String?
    private(set) var catalog = Catalog() {
        didSet { storedIndex = nil }
    }

    var cardIndex: CardIndex {
        _ = (db.cards.count, catalog)  // observed, so views follow changes
        if let storedIndex { return storedIndex }
        let index = CardIndex(cards: db.cards, catalog: catalog.entries)
        storedIndex = index
        return index
    }

    private(set) var root: URL
    /// The chosen data folder cannot be reached, a NAS that is not mounted for instance. Nothing is
    /// written until it can, so that an empty library never takes the place of the real one.
    private(set) var unavailable = false
    /// Whether `root` is a folder the player chose.
    private(set) var external: Bool
    @ObservationIgnored let defaults: UserDefaults
    /// Goes up when all the data is replaced, so that views drop what they had cached.
    private(set) var dataVersion = 0
    /// A cache filled while views draw, so it must not be observed.
    /// Bounded: thousands of decoded cards would take more memory than the Mac has.
    @ObservationIgnored private let images: NSCache<NSString, NSImage> = {
        let cache = NSCache<NSString, NSImage>()
        cache.totalCostLimit = 350_000_000
        return cache
    }()
    /// Building it reads every card, so it is built once and dropped when cards or catalog change.
    @ObservationIgnored private var storedIndex: CardIndex?
    @ObservationIgnored private var tokenImages: [String: NSImage] = [:]
    @ObservationIgnored private var storedDice: [UUID: CardDice]?

    init(root: URL? = nil, external: Bool? = nil, defaults: UserDefaults = .standard) {
        // A folder given by the caller is not the chosen one, whatever the preferences say.
        let isExternal = external ?? (root == nil && Store.chosenRoot() != nil)
        self.root = root ?? Store.defaultRoot
        self.external = isExternal
        self.defaults = defaults
        unavailable = isExternal && !hasLibrary
        guard !unavailable else { return }
        createFolders()
        load()
        loadCatalog()
    }

    private var hasLibrary: Bool { FileManager.default.fileExists(atPath: indexURL.path) }

    /// Reads and writes another folder from now on; nil goes back to the one in Application Support.
    func use(_ folder: URL?) {
        if let folder { defaults.set(folder.path, forKey: Store.locationKey) } else { defaults.removeObject(forKey: Store.locationKey) }
        external = folder != nil
        root = folder ?? Store.localRoot
        reload()
    }

    /// Starts over from whatever is on disk now.
    func reload() {
        stopReading()
        unavailable = external && !hasLibrary
        guard !unavailable else { return }
        createFolders()
        images.removeAllObjects()
        tokenImages = [:]
        storedDice = nil
        catalog = Catalog()
        // Assigning saves, so what is on disk has to be read before anything is assigned.
        if FileManager.default.fileExists(atPath: indexURL.path) { load() } else {
            replacing = true
            db = Database()
            replacing = false
        }
        loadCatalog()
        Theme.registerFonts(library: root)
        dataVersion += 1
    }

    private func createFolders() {
        do {
            for folder in ["pdf", "cards"] {
                try FileManager.default.createDirectory(at: root.appending(path: folder), withIntermediateDirectories: true)
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    static var defaultRoot: URL {
        #if DEBUG
        if let path = UserDefaults.standard.string(forKey: "LibraryPath") { return URL(filePath: path) }
        #endif
        return chosenRoot() ?? localRoot
    }

    static let locationKey = "DataLocation"
    static var localRoot: URL { URL.applicationSupportDirectory.appending(path: "IADB") }

    static func chosenRoot(_ defaults: UserDefaults = .standard) -> URL? {
        defaults.string(forKey: locationKey).map { URL(filePath: $0, directoryHint: .isDirectory) }
    }

    private var indexURL: URL { root.appending(path: "library.json") }

    private func load() {
        replacing = true
        defer { replacing = false }
        guard FileManager.default.fileExists(atPath: indexURL.path) else { return }
        do {
            db = try JSONDecoder().decode(Database.self, from: Data(contentsOf: indexURL))
        } catch {
            // Keep the damaged file aside so the next save cannot destroy it.
            let backup = root.appending(path: "library-damaged-\(Int(Date.now.timeIntervalSince1970)).json")
            try? FileManager.default.moveItem(at: indexURL, to: backup)
            errorMessage = String(localized: "The library could not be read. A copy was saved as \(backup.lastPathComponent).")
        }
    }

    private func save() {
        guard !unavailable else { return }
        do {
            try JSONEncoder().encode(db).write(to: indexURL, options: .atomic)
        } catch {
            errorMessage = String(localized: "Could not save: \(error.localizedDescription)")
        }
    }

    // MARK: Card text

    /// Cards whose text is still to be read. Backs and covers have nothing worth reading.
    var unreadCards: [UUID] {
        let index = cardIndex
        return db.cards.filter { $0.needsReading && index.facets[$0.id]?.isExtra != true }.map(\.id)
    }

    /// Reads them on this Mac, a few at a time, saving as it goes so that stopping loses nothing.
    func readCardTexts() {
        guard readingTask == nil else { return }
        let waiting = unreadCards
        guard !waiting.isEmpty else { return }
        reading = (0, waiting.count)
        readingTask = Task {
            var done = 0
            while done < waiting.count, !Task.isCancelled {
                let batch = waiting[done..<min(done + 24, waiting.count)].map { ($0, imageURL($0)) }
                let texts = await Self.texts(of: batch)
                // Stopped, or the data was replaced under our feet.
                guard !Task.isCancelled else { break }
                var cards = db.cards
                for index in cards.indices {
                    guard let text = texts[cards[index].id] else { continue }
                    if cards[index].text.isEmpty { cards[index].text = text }
                    cards[index].textRead = true
                }
                db.cards = cards
                done += batch.count
                reading = (done, waiting.count)
            }
            if !Task.isCancelled {
                reading = nil
                readingTask = nil
            }
        }
    }

    // MARK: Document names

    @ObservationIgnored private var namedDocuments: ([PDFRecord], [UUID: String]) = ([], [:])

    /// Every document under the app's naming standard; the files keep their own names.
    var documentNames: [UUID: String] {
        let documents = db.documents
        if documents != namedDocuments.0 { namedDocuments = (documents, DocumentName.all(documents, product: term)) }
        return namedDocuments.1
    }

    // MARK: Heroes

    @ObservationIgnored private var sheetDice: [UUID: HeroDice?] = [:]

    /// The dice printed on the sheet a player uses.
    func printedDice(of player: Player, sheet: Card?) -> HeroDice? {
        guard let sheet else { return nil }
        if let known = sheetDice[sheet.id] { return known }
        let dice = image(for: sheet.id)?.cgImage(forProposedRect: nil, context: nil, hints: nil).flatMap(HeroDice.read)
        sheetDice[sheet.id] = dice
        return dice
    }

    /// The cards of a player that add something to the sheet.
    func bonuses(of player: Player) -> [(name: String, bonus: Attributes)] {
        player.cards.compactMap { item in
            guard item.state != .discarded, let card = card(item.cardID), card.category != .hero else { return nil }
            let bonus = CardBonus.found(in: card.text)
            return bonus == Attributes() ? nil : (card.name, bonus)
        }
    }

    /// Reads the abilities off a hero sheet. What the player has written is only replaced when asked.
    func readAbilities(of sheetID: UUID, again: Bool = false) async {
        guard let card = card(sheetID), again || card.abilities == nil,
              let image = image(for: sheetID)?.cgImage(forProposedRect: nil, context: nil, hints: nil),
              let box = HeroAbility.box(of: image) else { return }
        let found = HeroAbility.parse(await PDFCropper.recognizeText(in: box))
        guard let index = db.cards.firstIndex(where: { $0.id == sheetID }), again || db.cards[index].abilities == nil else { return }
        // Reading again keeps what the player wrote in Spanish.
        let written = db.cards[index].abilities ?? []
        db.cards[index].abilities = found.map { ability in
            var ability = ability
            if let old = written.first(where: { $0.title == ability.title }) {
                ability.spanish = old.spanish
                ability.spanishTitle = old.spanishTitle
            }
            return ability
        }
    }

    /// Reads the cards that heroes hold and have not been read yet, then applies what they add.
    func syncHeroCards() async {
        let held = Set(db.session.players.flatMap { $0.cards.map(\.cardID) })
        let waiting = db.cards.filter { held.contains($0.id) && $0.needsReading }.map { ($0.id, imageURL($0.id)) }
        if !waiting.isEmpty {
            let texts = await Self.texts(of: waiting)
            var cards = db.cards
            for index in cards.indices {
                guard let text = texts[cards[index].id] else { continue }
                if cards[index].text.isEmpty { cards[index].text = text }
                cards[index].textRead = true
            }
            db.cards = cards
        }
        for index in db.session.players.indices {
            let total = bonuses(of: db.session.players[index]).reduce(Attributes()) { $0 + $1.bonus }
            db.session.players[index].setBonus(total)
        }
    }

    func stopReading() {
        readingTask?.cancel()
        readingTask = nil
        reading = nil
    }

    /// Four images at once, away from the main thread.
    private nonisolated static func texts(of batch: [(UUID, URL)]) async -> [UUID: String] {
        await withTaskGroup(of: (UUID, String)?.self) { group in
            var texts: [UUID: String] = [:]
            var rest = batch.makeIterator()
            func add() {
                guard let (id, url) = rest.next() else { return }
                group.addTask {
                    guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
                          let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }
                    return (id, await PDFCropper.recognizeText(in: image))
                }
            }
            for _ in 0..<4 { add() }
            for await result in group {
                if let result { texts[result.0] = result.1 }
                add()
            }
            return texts
        }
    }

    // MARK: Catalog

    /// Kept apart from the library so table changes do not rewrite it.
    private var catalogURL: URL { root.appending(path: "catalog.json") }

    private func loadCatalog() {
        guard FileManager.default.fileExists(atPath: catalogURL.path) else { return }
        do {
            catalog = try JSONDecoder().decode(Catalog.self, from: Data(contentsOf: catalogURL))
            relink()
            unmarkUniques()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func unmarkUniques() {
        var clean = db
        guard clean.unmarkUniques(catalog.entries) else { return }
        // A correction of names, not something that happened in the game.
        replacing = true
        db = clean
        replacing = false
        save()
    }

    /// Gives their catalog data to cards imported before their file names were understood.
    private func relink() {
        var cards = db.cards
        guard ImageMatcher(catalog.entries).relink(&cards, catalog: catalog.entries) > 0 else { return }
        db.cards = cards
        save()
    }

    func importCatalog(from folder: URL) {
        let scoped = folder.startAccessingSecurityScopedResource()
        defer { if scoped { folder.stopAccessingSecurityScopedResource() } }
        do {
            let imported = try CatalogImporter.load(folder: folder)
            guard !imported.isEmpty else {
                errorMessage = String(localized: "No catalog files were found in that folder.")
                return
            }
            var merged = catalog
            merged.merge(imported)
            try JSONEncoder().encode(merged).write(to: catalogURL, options: .atomic)
            catalog = merged
            relink()
            unmarkUniques()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    // MARK: Documents

    func pdfURL(_ record: PDFRecord) -> URL { root.appending(path: "pdf/\(record.id).pdf") }

    func importPDF(at url: URL, folder: String? = nil) {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        do {
            let name = url.lastPathComponent
            guard let document = PDFDocument(url: url) else { throw ImportError.unreadable(name) }
            guard !document.isLocked else { throw ImportError.locked(name) }
            let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
            var record = PDFRecord(name: name, pageCount: document.pageCount, byteSize: size)
            record.folder = folder
            try FileManager.default.copyItem(at: url, to: pdfURL(record))
            db.documents.append(record)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Puts another file in a document's place. The old copy goes to the Trash.
    func replaceFile(of record: PDFRecord, with url: URL) {
        let scoped = url.startAccessingSecurityScopedResource()
        defer { if scoped { url.stopAccessingSecurityScopedResource() } }
        do {
            let name = url.lastPathComponent
            guard let document = PDFDocument(url: url) else { throw ImportError.unreadable(name) }
            guard !document.isLocked else { throw ImportError.locked(name) }
            let size = try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
            guard let position = db.documents.firstIndex(where: { $0.id == record.id }) else { return }
            // Copied aside first, so a failure leaves the old file where it was.
            let waiting = pdfURL(record).appendingPathExtension("new")
            try? FileManager.default.removeItem(at: waiting)
            try FileManager.default.copyItem(at: url, to: waiting)
            try? FileManager.default.trashItem(at: pdfURL(record), resultingItemURL: nil)
            try FileManager.default.moveItem(at: waiting, to: pdfURL(record))
            db.documents[position].pageCount = document.pageCount
            db.documents[position].byteSize = size
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Changes the properties of several documents at once.
    func edit(_ ids: Set<UUID>, _ change: (inout DocumentProperties) -> Void) {
        var documents = db.documents
        for index in documents.indices where ids.contains(documents[index].id) {
            var properties = documents[index].properties
            change(&properties)
            documents[index].properties = properties
        }
        db.documents = documents
    }

    func resetProperties(_ ids: Set<UUID>) {
        var documents = db.documents
        for index in documents.indices where ids.contains(documents[index].id) { documents[index].edited = nil }
        db.documents = documents
    }

    func delete(_ record: PDFRecord) {
        try? FileManager.default.removeItem(at: pdfURL(record))
        db.removeDocument(record.id)
    }

    // MARK: Cards

    func imageURL(_ id: UUID) -> URL { root.appending(path: "cards/\(id).png") }

    /// Pixels on the long side: enough for a card in a list, and for one shown large.
    static let smallPicture = 600, largePicture = 1200

    func cachedImage(for id: UUID, pixels: Int = Store.largePicture) -> NSImage? {
        images.object(forKey: "\(id) \(pixels)" as NSString)
    }

    func image(for id: UUID, pixels: Int = Store.largePicture) -> NSImage? {
        if let cached = cachedImage(for: id, pixels: pixels) { return cached }
        return Self.displayImage(imageURL(id), pixels: pixels).map { keep($0, for: id, pixels: pixels) }
    }

    /// The same picture, read away from the screen so that scrolling does not stop.
    func loadImage(for id: UUID, pixels: Int) async -> NSImage? {
        if let cached = cachedImage(for: id, pixels: pixels) { return cached }
        let url = imageURL(id)
        let decoded = await Task.detached(priority: .userInitiated) { Self.decode(url, pixels: pixels) }.value
        return decoded.map { keep(Self.picture($0), for: id, pixels: pixels) }
    }

    private func keep(_ image: NSImage, for id: UUID, pixels: Int) -> NSImage {
        images.setObject(image, forKey: "\(id) \(pixels)" as NSString,
                         cost: Int(image.size.width * image.size.height) * 4)
        return image
    }

    private nonisolated static func decode(_ url: URL, pixels: Int) -> CGImage? {
        let options = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                       kCGImageSourceCreateThumbnailWithTransform: true,
                       kCGImageSourceShouldCacheImmediately: true,
                       kCGImageSourceThumbnailMaxPixelSize: pixels] as CFDictionary
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options)
    }

    private static func picture(_ image: CGImage) -> NSImage {
        NSImage(cgImage: image, size: NSSize(width: image.width, height: image.height))
    }

    static func displayImage(_ url: URL, pixels: Int = Store.largePicture) -> NSImage? {
        decode(url, pixels: pixels).map(picture)
    }

    func add(_ card: Card, image: CGImage) {
        do {
            guard let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]) else {
                throw ImportError.unreadable(card.name)
            }
            try png.write(to: imageURL(card.id), options: .atomic)
            db.cards.append(card)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    // MARK: Import

    private struct Found {
        let url: URL
        /// Path relative to what the user chose, starting with its name.
        let path: String
        var folder: String { (path as NSString).deletingLastPathComponent }
    }

    private static let catalogMarkers = ["deployment-cards.json", "heroes.json", "command-cards.json", "resources.json"]

    /// Takes any mix of files and folders and puts each thing where it belongs:
    /// catalog data, PDF documents and card images. Anything already imported is skipped.
    func importFiles(_ urls: [URL]) async {
        let scoped = urls.filter { $0.startAccessingSecurityScopedResource() }
        defer { scoped.forEach { $0.stopAccessingSecurityScopedResource() } }
        importStatus = String(localized: "Looking for files…")
        await Task.yield()

        var catalogs: [URL] = []
        var pdfs: [Found] = []
        var images: [Found] = []
        var ignored = 0
        for url in urls {
            let chosen = url.standardizedFileURL
            var isFolder: ObjCBool = false
            guard FileManager.default.fileExists(atPath: chosen.path, isDirectory: &isFolder) else { continue }
            var files = [chosen]
            if isFolder.boolValue {
                let all = FileManager.default.enumerator(at: chosen, includingPropertiesForKeys: [.isRegularFileKey],
                                                         options: .skipsHiddenFiles)?.compactMap { $0 as? URL } ?? []
                files = all.filter { (try? $0.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true }
            }
            let base = chosen.pathComponents.count - 1
            for file in files {
                let found = Found(url: file, path: file.standardizedFileURL.pathComponents.dropFirst(base).joined(separator: "/"))
                let type = UTType(filenameExtension: file.pathExtension)
                if Self.catalogMarkers.contains(file.lastPathComponent) {
                    let parent = file.deletingLastPathComponent()
                    if !catalogs.contains(parent) { catalogs.append(parent) }
                } else if type?.conforms(to: .pdf) == true {
                    pdfs.append(found)
                } else if type?.conforms(to: .image) == true {
                    images.append(found)
                } else if file.pathExtension != "json" {
                    ignored += 1
                }
            }
        }

        // First, so that images can be matched against it.
        for folder in catalogs { importCatalog(from: folder) }
        var failed = 0
        let documents = await addDocuments(pdfs.sorted { $0.path < $1.path }, failed: &failed)
        let (cards, linked) = await addImages(images.sorted { $0.path < $1.path }, failed: &failed)
        importStatus = String(localized: "Added \(cards) cards (\(linked) matched to the catalog) and \(documents) documents. \(failed) unreadable, \(ignored) of other types ignored.")
    }

    private func addDocuments(_ files: [Found], failed: inout Int) async -> Int {
        let before = db.documents.count
        var known = Set(db.documents.map { "\($0.name)/\($0.byteSize)" })
        for (index, file) in files.enumerated() {
            let size = (try? file.url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
            guard known.insert("\(file.url.lastPathComponent)/\(size)").inserted else { continue }
            importStatus = String(localized: "Importing document \(index + 1) of \(files.count)…")
            await Task.yield()
            let count = db.documents.count
            importPDF(at: file.url, folder: file.folder.isEmpty ? nil : file.folder)
            if db.documents.count == count { failed += 1 }
        }
        // One summary at the end instead of an alert for the last damaged file.
        if failed > 0 { errorMessage = nil }
        return db.documents.count - before
    }

    private func addImages(_ files: [Found], failed: inout Int) async -> (added: Int, linked: Int) {
        var known = Set(db.cards.filter { $0.sourcePage == 0 }.map { ImageMatcher.identity(path: $0.sourceName) })
        let fresh = files.filter { known.insert(ImageMatcher.identity(path: $0.path)).inserted }
        let cards = ImageMatcher(catalog.entries).cards(paths: fresh.map(\.path))
        var added: [Card] = []
        for (index, (file, card)) in zip(fresh, cards).enumerated() {
            if index % 20 == 0 {
                importStatus = String(localized: "Importing image \(index + 1) of \(fresh.count)…")
                await Task.yield()
            }
            do {
                // Keeps the original bytes: re-encoding photographs as PNG makes them several times larger.
                // The reader identifies the format from the data, not from the extension.
                guard let source = CGImageSourceCreateWithURL(file.url as CFURL, nil),
                      CGImageSourceGetCount(source) > 0 else { throw ImportError.unreadable(file.url.lastPathComponent) }
                try FileManager.default.copyItem(at: file.url, to: imageURL(card.id))
                added.append(card)
            } catch {
                failed += 1
            }
        }
        let ids = Set(db.cards.map(\.id)).union(added.map(\.id))
        for index in added.indices where !ids.contains(added[index].backID ?? added[index].id) {
            added[index].backID = nil
        }
        db.cards.append(contentsOf: added)
        return (added.count, added.filter { $0.catalogID != nil }.count)
    }

    func delete(_ card: Card) {
        try? FileManager.default.removeItem(at: imageURL(card.id))
        for pixels in [Self.smallPicture, Self.largePicture] {
            images.removeObject(forKey: "\(card.id) \(pixels)" as NSString)
        }
        db.removeCard(card.id)
    }

    /// Catalog entries by identifier.
    var entries: [String: CatalogEntry] {
        Dictionary(catalog.entries.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    }

    /// Names, without extension, of the map tiles in the "tiles" folder of the library.
    func tileNames() -> [String] {
        let files = (try? FileManager.default.contentsOfDirectory(atPath: root.appending(path: "tiles").path)) ?? []
        return files.filter { $0.hasSuffix(".png") }.map { String($0.dropLast(4)) }
    }

    /// The scans are thousands of pixels wide, so they are read at the size they are shown.
    func tile(_ name: String, pixels: Int) -> NSImage? {
        let key = "tile \(name) \(pixels)" as NSString
        if let cached = images.object(forKey: key) { return cached }
        guard let image = Self.displayImage(root.appending(path: "tiles/\(name).png"), pixels: pixels) else { return nil }
        images.setObject(image, forKey: key, cost: Int(image.size.width * image.size.height) * 4)
        return image
    }

    /// Dice printed on each card, from the library's "dice.json".
    var cardDice: [UUID: CardDice] {
        if let storedDice { return storedDice }
        let dice = CardDice.read(root.appending(path: "dice.json"))
        storedDice = dice
        return dice
    }

    /// Picture of one face of a die, such as "components/dice/red-1.png".
    func diceFace(_ die: Die, _ index: Int) -> NSImage? { component("dice/\(die.rawValue)-\(index + 1)") }

    /// Picture of a piece of the game, kept by the user in the "components" folder of the library.
    func component(_ name: String) -> NSImage? {
        NSImage(contentsOf: root.appending(path: "components/\(name).png"))
    }

    /// Token artwork the user keeps in the "tokens" folder of the library, by file name.
    func token(_ name: String) -> NSImage? {
        if let cached = tokenImages[name] { return cached }
        let image = NSImage(contentsOf: root.appending(path: "tokens/\(name).png"))
        tokenImages[name] = image
        return image
    }

    func card(_ id: UUID) -> Card? { db.cards.first { $0.id == id } }
}
