//
//  Catalog.swift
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

/// Reference data about one game component. The app ships none: the user imports it.
public struct CatalogEntry: Codable, Identifiable, Hashable {
    public var id: String
    public var category: CardCategory
    public var name: String
    /// Hero, class, deck or affiliation the entry belongs to.
    public var group = ""
    public var type = ""
    public var traits: [String] = []
    public var cost: Int?
    public var experience: Int?
    public var health: Int?
    public var speed: Int?
    public var endurance: Int?
    public var elite = false
    public var unique = false

    public init(id: String, category: CardCategory, name: String) {
        self.id = id
        self.category = category
        self.name = name
    }

    public var displayName: String {
        // A unique character has a single version: saying it is elite tells nothing.
        elite && !unique ? "\(name) (\(String(localized: "Elite")))" : name
    }

    /// Group and traits as one comma separated line.
    public var tagLine: String {
        ([group] + traits).filter { !$0.isEmpty }.joined(separator: ", ")
    }

    public func matches(_ query: String) -> Bool {
        let q = query.trimmingCharacters(in: .whitespaces)
        if q.isEmpty { return true }
        return ([name, category.title, group, type] + traits).contains { $0.localizedStandardContains(q) }
    }
}

public struct CatalogProduct: Codable, Identifiable, Hashable {
    public var id: String
    public var name: String
    public var type = ""
    public var wave = 0
    public var code = ""
    public var releaseDate = ""
}

/// A link the user wants to keep at hand.
public struct CatalogResource: Codable, Identifiable, Hashable {
    public var title: String
    public var url: String
    public var group = ""
    public var note = ""

    public var id: String { url }

    public init(title: String, url: String, group: String = "", note: String = "") {
        self.title = title
        self.url = url
        self.group = group
        self.note = note
    }
}

public struct Catalog: Codable, Hashable {
    public var entries: [CatalogEntry] = []
    public var products: [CatalogProduct] = []
    public var resources: [CatalogResource] = []

    public var isEmpty: Bool { entries.isEmpty && products.isEmpty && resources.isEmpty }

    public init() {}

    /// Replaces each section that the newly imported catalog provides and keeps the others.
    public mutating func merge(_ other: Catalog) {
        if !other.entries.isEmpty { entries = other.entries }
        if !other.products.isEmpty { products = other.products }
        if !other.resources.isEmpty { resources = other.resources }
    }
}

public enum CatalogImporter {
    private typealias Row = [String: Any]

    public struct InvalidFile: LocalizedError {
        public let name: String
        public var errorDescription: String? { String(localized: "“\(name)” is not a valid catalog file.") }
    }

    /// Reads the files of the imperial-assault-data layout, plus an optional `resources.json`.
    /// Missing files are skipped.
    public static func load(folder: URL) throws -> Catalog {
        func rows(_ name: String) throws -> [Row] {
            let url = folder.appending(path: "\(name).json")
            guard FileManager.default.fileExists(atPath: url.path) else { return [] }
            guard let rows = try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [Row] else {
                throw InvalidFile(name: url.lastPathComponent)
            }
            return rows
        }
        func names(_ file: String) throws -> [String: String] {
            try rows(file).reduce(into: [:]) { result, row in
                if let id = row["id"] as? String, let name = row["name"] as? String { result[id] = name }
            }
        }

        let heroes = try names("heroes")
        let classes = try names("imperial-classes")
        let decks = try names("agenda-decks")

        var catalog = Catalog()

        // Optional: printed values of each hero sheet, which the data set does not include.
        var heroStats: [String: [String: Int]] = [:]
        let statsFile = folder.appending(path: "hero-stats.json")
        if FileManager.default.fileExists(atPath: statsFile.path) {
            guard let stats = try JSONSerialization.jsonObject(with: Data(contentsOf: statsFile)) as? [String: [String: Int]] else {
                throw InvalidFile(name: statsFile.lastPathComponent)
            }
            heroStats = stats
        }

        func add(_ file: String, _ category: CardCategory, _ fill: (Row, inout CatalogEntry) -> Void = { _, _ in }) throws {
            for row in try rows(file) {
                guard let id = row["id"] as? String, let name = row["name"] as? String else { continue }
                var entry = CatalogEntry(id: id, category: category, name: name)
                entry.type = row["type"] as? String ?? ""
                entry.traits = row["traits"] as? [String] ?? []
                entry.experience = row["xp"] as? Int
                entry.health = row["health"] as? Int
                entry.speed = row["speed"] as? Int
                fill(row, &entry)
                catalog.entries.append(entry)
            }
        }

        try add("heroes", .hero) { _, entry in
            entry.health = heroStats[entry.name]?["health"]
            entry.endurance = heroStats[entry.name]?["endurance"]
            entry.speed = heroStats[entry.name]?["speed"]
        }
        try add("deployment-cards", .deployment) { row, entry in
            entry.group = row["affiliation"] as? String ?? ""
            entry.type = row["description"] as? String ?? ""
            entry.cost = row["deployment_cost"] as? Int
            entry.elite = row["elite"] as? Bool ?? false
            entry.unique = row["unique"] as? Bool ?? false
        }
        try add("command-cards", .command) { row, entry in entry.cost = row["cost"] as? Int }
        try add("hero-class-cards", .heroClass) { row, entry in
            entry.group = (row["hero_id"] as? String).flatMap { heroes[$0] } ?? ""
        }
        try add("imperial-class-cards", .heroClass) { row, entry in
            entry.group = (row["class_id"] as? String).flatMap { classes[$0] } ?? ""
        }
        try add("agenda-cards", .agenda) { row, entry in
            entry.group = (row["agenda_id"] as? String).flatMap { decks[$0] } ?? ""
            entry.cost = row["influence"] as? Int
        }
        try add("upgrade-cards", .item) { row, entry in entry.cost = row["credits"] as? Int }
        try add("reward-cards", .reward) { row, entry in entry.group = row["for"] as? String ?? "" }
        try add("supply-cards", .equipment)
        try add("condition-cards", .condition)
        try add("companion-cards", .ally)

        catalog.products = try rows("sources").compactMap { row in
            guard let id = row["id"] as? String, let name = row["name"] as? String else { return nil }
            return CatalogProduct(id: id, name: name, type: row["type"] as? String ?? "",
                                  wave: row["wave"] as? Int ?? 0, code: row["product_code"] as? String ?? "",
                                  releaseDate: row["release_date"] as? String ?? "")
        }

        catalog.resources = try rows("resources").compactMap { row in
            guard let title = row["title"] as? String, let url = row["url"] as? String,
                  let scheme = URL(string: url)?.scheme?.lowercased(), ["http", "https"].contains(scheme)
            else { return nil }
            return CatalogResource(title: title, url: url, group: row["group"] as? String ?? "",
                                   note: row["note"] as? String ?? "")
        }
        return catalog
    }
}

extension Database {
    /// Libraries filled before unique characters lost the "(Elite)" mark still carry it in their
    /// names. Returns whether anything changed.
    @discardableResult
    public mutating func unmarkUniques(_ catalog: [CatalogEntry]) -> Bool {
        let uniques = catalog.filter { $0.elite && $0.unique }
        let marked = Dictionary(uniques.flatMap { entry in
            ["Elite", "Élite"].map { ("\(entry.name) (\($0))", entry.name) }
        }, uniquingKeysWith: { first, _ in first })
        var changed = false
        func clean(_ name: inout String) {
            // Whatever follows the mark, such as the number of a second figure, stays.
            guard let end = name.firstIndex(of: ")"), let plain = marked[String(name[...end])] else { return }
            name = plain + name[name.index(after: end)...]
            changed = true
        }
        for index in cards.indices { clean(&cards[index].name) }
        for index in session.allies.indices { clean(&session.allies[index].name) }
        for index in session.enemies.indices { clean(&session.enemies[index].name) }
        return changed
    }
}
