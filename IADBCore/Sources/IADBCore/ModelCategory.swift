//  SPDX-License-Identifier: GPL-3.0-or-later
//  Copyright (C) 2026 Jensy Leonardo Martínez Cruz

import Foundation

/// The kinds of 3D files, each with its own folder inside "models".
public enum ModelCategory: String, CaseIterable, Sendable {
    case miniatures = "Miniatures", vehicles = "Vehicles", scenery = "Scenery"
    case parts = "Parts", bases = "Bases", other = "Other"

    /// The boxes and waves of the game, in order of release; a folder of that name says where a model is from.
    public static let boxes = ["Core Set", "Twin Shadows", "Wave 3", "Wave 4", "Return to Hoth", "The Bespin Gambit",
                               "Wave 7", "Jabba's Realm", "Wave 9", "Heart of the Empire", "Tyrants of Lothal"]

    /// The box in the path of a model, or nil when it comes from somewhere else.
    public static func box(path: String) -> String? {
        path.split(separator: "/").dropLast().map(String.init).first(where: boxes.contains)
    }

    /// The kind a file most likely is, from its path below "models" or below the folder it came from.
    /// A folder named after a kind settles it; otherwise the words of the path do.
    public static func of(path: String) -> ModelCategory {
        let parts = path.split(separator: "/").map(String.init)
        if let folder = parts.dropLast().first(where: { ModelCategory(rawValue: $0) != nil }) {
            return ModelCategory(rawValue: folder)!
        }
        let text = path.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
        let words = Set(text.split { !$0.isLetter && !$0.isNumber }.map(String.init))
        let joined = words.joined(separator: " ")
        func has(_ list: [String]) -> Bool { list.contains { words.contains($0) || ($0.count > 5 && joined.contains($0)) } }
        if has(["dashboard", "board", "tablero", "tray", "token", "tokens", "dice", "dado", "holder", "insert"]) { return .other }
        if has(["speeder", "walker", "atst", "atat", "lambda", "shuttle", "starship", "falcon", "tie", "xwing",
                "speederbike", "landspeeder", "vehicle", "vehiculo", "vehicles", "nave"]) { return .vehicles }
        if has(["door", "doors", "puerta", "terminal", "crate", "crates", "caja", "wall", "console", "terrain",
                "scenery", "escenografia", "escenario", "tile", "loseta", "rock", "tree", "barrel", "building",
                "column", "platform", "furniture"]) { return .scenery }
        return .miniatures
    }
}
