//
//  ProductArt.swift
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

/// Finds, among the user's own cards, the picture of the box or pack of a product.
public enum ProductArt {
    /// A picture lying directly in a box or pack folder of the card gallery is its cover.
    public static func covers(in cards: [Card]) -> [String: UUID] {
        var found: [String: UUID] = [:]
        for card in cards where card.sourcePage == 0 {
            let parts = card.sourceName.split(separator: "/").map(String.init)
            let folder: String
            if parts.count >= 4, parts[parts.count - 4] == "Ally-and-Villain-Packs" {
                folder = parts[parts.count - 2]
            } else if parts.count >= 3, parts[parts.count - 3] == "Expansion-Boxes" {
                folder = parts[parts.count - 2]
            } else {
                continue
            }
            found[key(folder)] = card.id
        }
        return found
    }

    /// Folder names differ slightly from product names: "IG88", "Wookie Warriors", "Stormtrooper".
    public static func key(_ name: String) -> String {
        var key = ImageMatcher.key(name.replacingOccurrences(of: "Wookie ", with: "Wookiee "))
        if key.hasSuffix("s") { key.removeLast() }
        return key
    }
}
