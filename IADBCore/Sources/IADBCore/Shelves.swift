//
//  Shelves.swift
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

/// What a smart folder looks for. An empty condition matches everything.
public struct DocumentRule: Codable, Hashable, Sendable {
    public var language: DocumentLanguage?
    public var kind: DocumentKind?
    public var origin: DocumentOrigin?
    public var product: String?
    public var contains: DocumentContent?
    public var text = ""

    public init() {}

    public func matches(_ record: PDFRecord) -> Bool {
        let properties = record.properties
        return (language == nil || properties.language == language)
            && (kind == nil || properties.kind == kind)
            && (origin == nil || properties.origin == origin)
            && (product == nil || properties.product == product)
            && (contains.map(properties.contents.contains) ?? true)
            && (text.isEmpty || record.name.localizedStandardContains(text)
                || properties.notes.localizedStandardContains(text)
                || properties.tags.contains { $0.localizedStandardContains(text) })
    }
}

/// A folder of the user's own: filled by hand, or by a rule when it is a smart one.
public struct Shelf: Codable, Identifiable, Hashable, Sendable {
    public var id = UUID()
    public var name: String
    public var documents: Set<UUID> = []
    public var cards: Set<UUID> = []
    public var rule: DocumentRule?

    public init(name: String, rule: DocumentRule? = nil) {
        self.name = name
        self.rule = rule
    }

    public var isSmart: Bool { rule != nil }

    public func holds(_ record: PDFRecord) -> Bool {
        rule?.matches(record) ?? documents.contains(record.id)
    }
}
