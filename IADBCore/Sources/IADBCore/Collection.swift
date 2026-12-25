//
//  Collection.swift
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

/// What the user owns, to show only the cards and documents of those boxes and packs.
public struct Ownership: Sendable {
    private static let core = "Imperial Assault Core Set"
    private static let boxes = Set(DocumentProperties.boxes)
    private let names: [String]
    private let waves: Set<Int>

    public init(owned: Set<String>, products: [CatalogProduct]) {
        names = owned.map { Self.key($0 == Self.core ? "Core Box" : $0) }
        waves = Set(products.filter { owned.contains($0.name) && $0.type.hasSuffix("Pack") }.map(\.wave))
    }

    private static func key(_ name: String) -> String { ImageMatcher.key(name) }

    /// Folder and file names are shorter at times: "Ahsoka" for "Ahsoka Tano".
    private func ownsPack(_ name: String) -> Bool {
        let wanted = Self.key(name)
        return !wanted.isEmpty && names.contains { $0.hasPrefix(wanted) }
    }

    private func ownsBox(_ name: String) -> Bool { names.contains(Self.key(name)) }

    /// Cards tied to no box or pack (skirmish maps, community material) always pass.
    public func covers(_ facets: CardFacets?) -> Bool {
        guard let facets else { return true }
        if let pack = facets.names(.pack).first, !facets.isCommunity { return ownsPack(pack) }
        guard let box = facets.names(.box).first, Self.boxes.contains(box) else { return true }
        return ownsBox(box)
    }

    /// `product` as written in a document's properties: a box, "Wave 3", a pack, or nothing.
    public func covers(product: String) -> Bool {
        if product.isEmpty { return true }
        if Self.boxes.contains(product) { return ownsBox(product) }
        if product.hasPrefix("Wave "), let wave = Int(product.dropFirst(5)) { return waves.contains(wave) }
        return ownsPack(product)
    }
}
