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
    public static let items = ["library.json", "catalog.json", "cards", "pdf", "tiles", "tokens", "components", "fonts", "backgrounds", "gallery", "mats", "dice.json"]

    public enum Failure: Error, Equatable {
        case notADataFolder, destinationExists, insideLibrary
    }

    /// Fails unless the folder holds a library index that can be read.
    public static func check(_ folder: URL) throws {
        guard let data = try? Data(contentsOf: folder.appending(path: "library.json")),
              (try? JSONDecoder().decode(Database.self, from: data)) != nil else { throw Failure.notADataFolder }
    }

    /// An earlier export, or an empty folder, is replaced: the old one is handed to `discard` once the new
    /// copy is complete. Any other folder is left alone.
    public static func export(library: URL, to destination: URL, discard: (URL) throws -> Void) throws {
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
            try copy(from: library, to: fresh)
            if replacing { try discard(destination) }
            try files.moveItem(at: fresh, to: destination)
        } catch {
            // Half a copy would look like a whole one.
            try? files.removeItem(at: fresh)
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
    public static func setAside(_ library: URL) throws -> URL? {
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

    private static func copy(from source: URL, to destination: URL) throws {
        for item in items where FileManager.default.fileExists(atPath: source.appending(path: item).path) {
            try FileManager.default.copyItem(at: source.appending(path: item), to: destination.appending(path: item))
        }
    }

    private static func isInside(_ url: URL, _ folder: URL) -> Bool {
        let path = url.standardizedFileURL.resolvingSymlinksInPath().pathComponents
        let base = folder.standardizedFileURL.resolvingSymlinksInPath().pathComponents
        return path.starts(with: base)
    }
}
