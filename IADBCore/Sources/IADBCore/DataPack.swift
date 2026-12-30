//
//  DataPack.swift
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

import Foundation

/// The player's data as one folder, laid out like the library itself. It is how a game is moved,
/// kept aside or restored; the app never carries any of it.
public enum DataPack {
    public static let items = ["library.json", "catalog.json", "cards", "pdf", "tiles", "tokens", "components", "fonts", "backgrounds", "branding", "gallery", "mats", "models", "dice.json", "audio"]

    /// The parts that can be left out of a backup. The indexes always travel: without them it is not one.
    public enum Part: String, CaseIterable, Sendable {
        case models, cards, documents, table, pictures, audio

        public var items: [String] {
            switch self {
            case .models: ["models"]
            case .cards: ["cards"]
            case .documents: ["pdf"]
            case .table: ["tiles", "tokens", "components", "mats"]
            case .pictures: ["fonts", "backgrounds", "branding", "gallery"]
            case .audio: ["audio"]
            }
        }
    }

    /// What a backup of these parts holds.
    public static func items(of parts: Set<Part>) -> [String] {
        let left = Set(Part.allCases.filter { !parts.contains($0) }.flatMap(\.items))
        return items.filter { !left.contains($0) }
    }

    /// The size of each part, in bytes. Slow on a network disk, so call it away from the interface.
    public static func sizes(in library: URL) -> [Part: Int64] {
        var sizes: [Part: Int64] = [:]
        for part in Part.allCases {
            for item in part.items {
                let url = library.appending(path: item)
                let inner = (try? FileManager.default.subpathsOfDirectory(atPath: url.path)) ?? []
                sizes[part, default: 0] += inner.reduce(0) { $0 + size(of: url.appending(path: $1)) }
            }
        }
        return sizes
    }

    public enum Failure: Error, Equatable {
        case notADataFolder, destinationExists, insideLibrary
    }

    /// Fails unless the folder holds a library index that can be read.
    public static func check(_ folder: URL) throws {
        guard let data = try? Data(contentsOf: folder.appending(path: "library.json")),
              (try? JSONDecoder().decode(Database.self, from: data)) != nil else { throw Failure.notADataFolder }
    }

    /// The folder to keep the data in when `chosen` is picked: the chosen one if it already holds data or is
    /// empty, otherwise a folder of the app's own inside it, so that other files are never touched.
    public static func home(in chosen: URL) -> URL {
        if (try? check(chosen)) != nil { return chosen }
        let names = (try? FileManager.default.contentsOfDirectory(atPath: chosen.path)) ?? []
        return names.allSatisfy { $0.hasPrefix(".") } ? chosen : chosen.appending(path: "IADB-Data")
    }

    /// An earlier export, or an empty folder, is replaced: the old one is handed to `discard` once the new
    /// copy is complete. Any other folder is left alone.
    /// With only some parts, what the earlier backup holds of the other ones stays as it was.
    public static func export(library: URL, to destination: URL, parts: Set<Part> = Set(Part.allCases),
                              progress: ((_ done: Int64, _ total: Int64) -> Void)? = nil,
                              discard: (URL) throws -> Void) throws {
        let files = FileManager.default
        guard !isInside(destination, library) else { throw Failure.insideLibrary }
        let replacing = files.fileExists(atPath: destination.path)
        if replacing {
            let empty = (try? files.contentsOfDirectory(atPath: destination.path))?.allSatisfy { $0 == ".DS_Store" } == true
            guard empty || (try? check(destination)) != nil, !isInside(library, destination) else {
                throw Failure.destinationExists
            }
        }
        let fresh = destination.deletingLastPathComponent().appending(path: ".iadb-export-\(UUID())")
        try files.createDirectory(at: fresh, withIntermediateDirectories: true)
        do {
            let wanted = items(of: parts)
            try copy(from: library, to: fresh, items: wanted, progress: progress)
            if replacing, wanted.count < items.count {
                for item in wanted where files.fileExists(atPath: fresh.appending(path: item).path) {
                    let old = destination.appending(path: item)
                    if files.fileExists(atPath: old.path) { try discard(old) }
                    try files.moveItem(at: fresh.appending(path: item), to: old)
                }
                try files.removeItem(at: fresh)
            } else {
                if replacing { try discard(destination) }
                try files.moveItem(at: fresh, to: destination)
            }
        } catch {
            // Half a copy would look like a whole one. A network disk may need a second go to empty a folder.
            for _ in 1...3 where files.fileExists(atPath: fresh.path) { try? files.removeItem(at: fresh) }
            throw error
        }
    }

    /// Copies a data folder next to the current data without touching it, so a failure loses nothing.
    public static func stage(_ pack: URL, in library: URL) throws -> URL {
        guard !isInside(pack, library), !isInside(library, pack) else { throw Failure.insideLibrary }
        try check(pack)
        let staged = library.appending(path: "incoming-\(UUID())")
        try FileManager.default.createDirectory(at: staged, withIntermediateDirectories: true)
        do {
            try copy(from: pack, to: staged)
        } catch {
            try? FileManager.default.removeItem(at: staged)
            throw error
        }
        return staged
    }

    /// Moves the current data into one folder beside the library and returns it, or nil if there was none.
    /// The caller decides what becomes of it.
    public static func setAside(_ library: URL, items: [String] = DataPack.items) throws -> URL? {
        let files = FileManager.default
        let present = items.filter { files.fileExists(atPath: library.appending(path: $0).path) }
        guard !present.isEmpty else { return nil }
        let stamp = Date.now.formatted(.iso8601.year().month().day().dateSeparator(.dash))
        let aside = library.deletingLastPathComponent()
            .appending(path: "IADB data \(stamp) \(UUID().uuidString.prefix(4))")
        try files.createDirectory(at: aside, withIntermediateDirectories: true)
        for item in present {
            try files.moveItem(at: library.appending(path: item), to: aside.appending(path: item))
        }
        return aside
    }

    public static func install(_ staged: URL, into library: URL) throws {
        for item in items where FileManager.default.fileExists(atPath: staged.appending(path: item).path) {
            try FileManager.default.moveItem(at: staged.appending(path: item), to: library.appending(path: item))
        }
        try FileManager.default.removeItem(at: staged)
    }

    /// Copies file by file, so that a long copy can say how far it is, in bytes.
    private static func copy(from source: URL, to destination: URL, items: [String] = DataPack.items,
                             progress: ((Int64, Int64) -> Void)? = nil) throws {
        let files = FileManager.default
        var pending: [(path: String, size: Int64)] = []
        for item in items {
            let url = source.appending(path: item)
            var folder: ObjCBool = false
            guard files.fileExists(atPath: url.path, isDirectory: &folder) else { continue }
            guard folder.boolValue else {
                pending.append((item, size(of: url)))
                continue
            }
            try files.createDirectory(at: destination.appending(path: item), withIntermediateDirectories: true)
            for inner in try files.subpathsOfDirectory(atPath: url.path) {
                let path = "\(item)/\(inner)"
                var isFolder: ObjCBool = false
                _ = files.fileExists(atPath: source.appending(path: path).path, isDirectory: &isFolder)
                if isFolder.boolValue {
                    try files.createDirectory(at: destination.appending(path: path), withIntermediateDirectories: true)
                } else {
                    pending.append((path, size(of: source.appending(path: path))))
                }
            }
        }
        let total = pending.reduce(0) { $0 + $1.size }
        var done: Int64 = 0
        progress?(done, total)
        for file in pending {
            // A copy run in a task can be cancelled between files.
            try Task.checkCancellation()
            try files.copyItem(at: source.appending(path: file.path), to: destination.appending(path: file.path))
            done += file.size
            progress?(done, total)
        }
    }

    private static func size(of file: URL) -> Int64 {
        Int64((try? file.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0)
    }

    private static func isInside(_ url: URL, _ folder: URL) -> Bool {
        let path = url.standardizedFileURL.resolvingSymlinksInPath().pathComponents
        let base = folder.standardizedFileURL.resolvingSymlinksInPath().pathComponents
        return path.starts(with: base)
    }
}
