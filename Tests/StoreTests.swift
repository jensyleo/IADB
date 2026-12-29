//
//  StoreTests.swift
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
import PDFKit
import Testing
@testable import IADB
import IADBCore

@MainActor
struct StoreTests {
    private let root = FileManager.default.temporaryDirectory.appending(path: "iadb-tests-\(UUID())")

    private func samplePDF() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appending(path: "sample-\(UUID()).pdf")
        var box = CGRect(x: 0, y: 0, width: 200, height: 300)
        let context = try #require(CGContext(url as CFURL, mediaBox: &box, nil))
        context.beginPDFPage(nil)
        context.fill(CGRect(x: 0, y: 150, width: 100, height: 150))
        context.endPDFPage()
        context.closePDF()
        return url
    }

    @Test func exportsErasesAndLoadsEverythingBack() async throws {
        let store = Store(root: root.appending(path: "library"))
        store.importPDF(at: try samplePDF())
        store.db.session.mission = "Aftermath"
        let before = store.db
        let pack = root.appending(path: "pack")
        let remove = { (url: URL) in try FileManager.default.removeItem(at: url) }

        try await store.exportData(to: pack)
        try store.eraseData(discard: remove)
        #expect(store.db == Database())
        try await store.loadData(from: pack, discard: remove)

        #expect(store.db == before)
        #expect(FileManager.default.fileExists(atPath: store.pdfURL(before.documents[0]).path))
    }

    @Test func aPartialBackupLeavesTheRestAlone() async throws {
        let store = Store(root: root.appending(path: "library"))
        store.importPDF(at: try samplePDF())
        let model = store.root.appending(path: "models/figure.stl")
        try FileManager.default.createDirectory(at: model.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("old".utf8).write(to: model)
        let pack = root.appending(path: "pack")
        let remove: @Sendable (URL) throws -> Void = { try FileManager.default.removeItem(at: $0) }

        try await store.exportData(to: pack, parts: [.documents], discard: remove)
        #expect(!FileManager.default.fileExists(atPath: pack.appending(path: "models").path))
        try await store.loadData(from: pack, discard: remove)
        #expect(FileManager.default.fileExists(atPath: model.path))

        try await store.exportData(to: pack, discard: remove)
        try Data("new".utf8).write(to: model)
        try await store.exportData(to: pack, parts: [.documents], discard: remove)
        #expect(try Data(contentsOf: pack.appending(path: "models/figure.stl")) == Data("old".utf8))
    }

    @Test func replacesAnEarlierExportButNoOtherFolder() async throws {
        let store = Store(root: root.appending(path: "library"))
        store.importPDF(at: try samplePDF())
        let pack = root.appending(path: "pack")
        let remove: @Sendable (URL) throws -> Void = { try FileManager.default.removeItem(at: $0) }
        try await store.exportData(to: pack, discard: remove)
        store.db.session.mission = "Aftermath"
        try await store.exportData(to: pack, discard: remove)
        #expect(try Data(contentsOf: pack.appending(path: "library.json")) == Data(contentsOf: store.root.appending(path: "library.json")))

        let other = root.appending(path: "other")
        try FileManager.default.createDirectory(at: other, withIntermediateDirectories: true)
        try Data().write(to: other.appending(path: "keep.txt"))
        await #expect(throws: DataPack.Failure.destinationExists) { try await store.exportData(to: other, discard: remove) }
        #expect(FileManager.default.fileExists(atPath: other.appending(path: "keep.txt").path))
    }

    @Test func refusesAFolderThatIsNotData() async throws {
        let store = Store(root: root.appending(path: "library"))
        store.importPDF(at: try samplePDF())
        await #expect(throws: DataPack.Failure.notADataFolder) {
            try await store.loadData(from: root.appending(path: "nothing"))
        }
        #expect(store.db.documents.count == 1)
    }

    @Test func importsAndPersistsADocument() throws {
        let store = Store(root: root)
        store.importPDF(at: try samplePDF())
        #expect(store.errorMessage == nil)
        #expect(Store(root: root).db.documents.map(\.pageCount) == [1])
    }

    @Test func rejectsAFileThatIsNotAPDF() throws {
        let bad = FileManager.default.temporaryDirectory.appending(path: "bad-\(UUID()).pdf")
        try Data("nope".utf8).write(to: bad)
        let store = Store(root: root)
        store.importPDF(at: bad)
        #expect(store.db.documents.isEmpty)
        #expect(store.errorMessage != nil)
    }

    @Test func cropsFromTheTopLeftAndSavesTheCard() throws {
        let store = Store(root: root)
        store.importPDF(at: try samplePDF())
        let page = try #require(PDFDocument(url: store.pdfURL(store.db.documents[0]))?.page(at: 0))
        let image = try #require(PDFCropper.render(page, scale: 2))
        let cut = try #require(PDFCropper.crop(image, to: CGRect(x: 0, y: 0, width: 0.5, height: 0.5)))
        let pixel = try #require(NSBitmapImageRep(cgImage: cut).colorAt(x: cut.width / 2, y: cut.height / 2))
        #expect(pixel.usingColorSpace(.deviceRGB)!.redComponent < 0.1)

        let card = Card(name: "Sample", category: .item)
        store.add(card, image: cut)
        let reloaded = Store(root: root)
        #expect(reloaded.db.cards == [card])
        #expect(reloaded.image(for: card.id) != nil)
    }

    @Test func movesTheDataToAnotherFolderAndComesBack() async throws {
        let root = URL.temporaryDirectory.appending(path: UUID().uuidString)
        let defaults = try #require(UserDefaults(suiteName: UUID().uuidString))
        let local = root.appending(path: "library"), nas = root.appending(path: "nas")
        try FileManager.default.createDirectory(at: nas, withIntermediateDirectories: true)
        try Data("x".utf8).write(to: nas.appending(path: "other.txt"))
        let store = Store(root: local, external: false, defaults: defaults)
        #expect(try await store.moveData(to: nas) == local)
        #expect(store.copying == nil)
        #expect(store.root.lastPathComponent == "IADB-Data")
        #expect(Store.chosenRoot(defaults)?.path == store.root.path)
        #expect(FileManager.default.fileExists(atPath: store.root.appending(path: "library.json").path))
    }

    @Test func writesNothingWhileTheDataFolderIsMissing() {
        let missing = URL.temporaryDirectory.appending(path: UUID().uuidString)
        let store = Store(root: missing, external: true)
        store.reload()
        #expect(store.unavailable)
        #expect(!FileManager.default.fileExists(atPath: missing.path))
    }

    @Test func keepsADamagedLibraryAside() throws {
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        try Data("{".utf8).write(to: root.appending(path: "library.json"))
        let store = Store(root: root)
        #expect(store.errorMessage != nil)
        let files = try FileManager.default.contentsOfDirectory(atPath: root.path)
        #expect(files.contains { $0.hasPrefix("library-damaged-") })
    }

    @Test func importsAFolderWithEverythingOnce() async throws {
        let folder = URL.temporaryDirectory.appending(path: UUID().uuidString)
        try FileManager.default.createDirectory(at: folder.appending(path: "Rules"), withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: try samplePDF(), to: folder.appending(path: "Rules/guide.pdf"))
        let png = try #require(Data(base64Encoded: "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg=="))
        try png.write(to: folder.appending(path: "card.png"))
        try Data().write(to: folder.appending(path: "song.mp3"))

        let store = Store(root: URL.temporaryDirectory.appending(path: UUID().uuidString))
        await store.importFiles([folder])
        await store.importFiles([folder])
        #expect(store.db.cards.count == 1)
        #expect(store.db.documents.count == 1)
        #expect(store.db.documents.first?.folder?.hasSuffix("Rules") == true)
        #expect(store.image(for: store.db.cards[0].id) != nil)
    }

}

struct CopyCancelTests {
    @Test func aCancelledCopyLeavesNothingBehind() async throws {
        let root = URL.temporaryDirectory.appending(path: UUID().uuidString)
        let library = root.appending(path: "library"), disk = root.appending(path: "disk")
        try FileManager.default.createDirectory(at: library.appending(path: "cards"), withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: disk, withIntermediateDirectories: true)
        try Data("x".utf8).write(to: library.appending(path: "cards/a.png"))
        let copy = Task.detached {
            withUnsafeCurrentTask { $0?.cancel() }
            try DataPack.export(library: library, to: disk.appending(path: "data")) { _ in }
        }
        await #expect(throws: CancellationError.self) { try await copy.value }
        #expect(try FileManager.default.contentsOfDirectory(atPath: disk.path).isEmpty)
    }
}
