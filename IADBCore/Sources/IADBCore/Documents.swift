//
//  Documents.swift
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
import Foundation

public enum DocumentKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case rulebook, reference, campaign, mission, printable, log, scenery, other

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .rulebook: String(localized: "Rulebook")
        case .reference: String(localized: "Reference and FAQ")
        case .campaign: String(localized: "Campaign guide")
        case .mission: String(localized: "Mission sheet")
        case .printable: String(localized: "Print and play")
        case .log: String(localized: "Campaign log")
        case .scenery: String(localized: "Scenery")
        case .other: String(localized: "Other")
        }
    }
}

public enum DocumentLanguage: String, Codable, CaseIterable, Identifiable, Sendable {
    case spanish, english

    public var id: String { rawValue }
    public var other: DocumentLanguage { self == .spanish ? .english : .spanish }

    public var title: String {
        self == .spanish ? String(localized: "Spanish") : String(localized: "English")
    }
}

public enum DocumentOrigin: String, Codable, CaseIterable, Identifiable, Sendable {
    case official, translation, fan

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .official: String(localized: "Official")
        case .translation: String(localized: "Translation")
        case .fan: String(localized: "Fan made")
        }
    }
}

public enum GameMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case campaign, skirmish, both

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .campaign: String(localized: "Campaign")
        case .skirmish: String(localized: "Skirmish")
        case .both: String(localized: "Campaign and skirmish")
        }
    }
}

public enum DocumentContent: String, Codable, CaseIterable, Identifiable, Sendable {
    case missions, cards, maps

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .missions: String(localized: "Missions")
        case .cards: String(localized: "Cards")
        case .maps: String(localized: "Maps")
        }
    }
}

/// What a document is, so it can be found and filtered.
public struct DocumentProperties: Codable, Hashable, Sendable {
    public var kind = DocumentKind.other
    /// Box or pack it belongs to; empty when it belongs to none.
    public var product = ""
    public var language = DocumentLanguage.english
    public var origin = DocumentOrigin.official
    public var mode = GameMode.both
    public var contents: Set<DocumentContent> = []
    public var tags: [String] = []
    public var notes = ""

    public init() {}

    /// Pack names a file name cannot spell.
    private static let packNames = [
        "Bt 1 and 0 0 0": "BT-1 and 0-0-0", "Hera Syndulla and C1 10p": "Hera Syndulla and C1-10P",
        "Ig 88": "IG-88", "Isb Infiltrators": "ISB Infiltrators", "R2 D2 and C 3po": "R2-D2 and C-3PO",
    ]

    /// Boxes in the order they are listed.
    public static let boxes = [
        "Core Box", "Twin Shadows", "Return to Hoth", "The Bespin Gambit",
        "Jabba's Realm", "Heart of the Empire", "Tyrants of Lothal",
    ]

    /// Boxes first, then waves, then packs by name, and documents of no product last.
    public static func order(of product: String) -> (Int, String) {
        if let box = boxes.firstIndex(of: product) { return (box, "") }
        if product.hasPrefix("Wave "), let wave = Int(product.dropFirst(5)) { return (100 + wave, "") }
        return (product.isEmpty ? 1000 : 500, product)
    }

    /// First guess from where the file came from and what it is called. The user can correct it.
    public static func guess(name: String, folder: String) -> DocumentProperties {
        var result = DocumentProperties()
        let file = ImageMatcher.key((name as NSString).deletingPathExtension)
        let path = ImageMatcher.key(folder)
        let both = path + file
        func has(_ words: String..., in text: String? = nil) -> Bool {
            words.contains { (text ?? both).contains($0) }
        }

        // Product. The file name tells more than the folder.
        let boxWords: [(String, [String])] = [
            ("Twin Shadows", ["twinshadows", "sombrasgemelas", "swi10"]),
            ("Return to Hoth", ["returntohoth", "regresoahoth", "regresohoth", "swi19"]),
            ("The Bespin Gambit", ["bespin", "swi24"]),
            ("Jabba's Realm", ["jabbasrealm", "reinodejabba", "reinojabba", "swi32"]),
            ("Heart of the Empire", ["heartoftheempire", "corazondelimperio", "corazonimperio", "swi46"]),
            ("Tyrants of Lothal", ["tyrantsoflothal", "tiranos", "swi54"]),
            ("Core Box", ["01core", "cajabasica", "swi01", "aprendeajugar", "guiadecampana", "guiadereferencia", "campanacore", "campaigncore", "corecampaign"]),
        ]
        if !has("escenografia", in: path) {
            let wave = folder.range(of: "Wave [0-9]+", options: .regularExpression).map { String(folder[$0]) }
            if let wave {
                result.product = wave
            } else if let box = boxWords.first(where: { words in words.1.contains { file.contains($0) } })
                        ?? boxWords.first(where: { words in words.1.contains { path.contains($0) } }) {
                result.product = box.0
            } else if name.lowercased().hasSuffix("-rules-sheet.pdf") {
                result.product = name.dropLast("-rules-sheet.pdf".count).split(separator: "-")
                    .map { $0 == "and" ? "and" : $0.prefix(1).uppercased() + $0.dropFirst() }
                    .joined(separator: " ")
                result.product = packNames[result.product] ?? result.product
            }
        }

        // Origin.
        if has("escenografia", "raiv", "iacp", "fanmade", "inthedark", "scavengers", "continuity", "nooficial", "tabletopsim", "imprimiblest") {
            result.origin = .fan
        } else if has("traducciones", "pnp", "camscanner", "escaneado", "miniusa", "standardusa", "personajes", "cartaschimera") {
            result.origin = .translation
        }

        // Language.
        let english = has("oficialesen", "misionen", "ic2en", "escenografia", "inthedark", "scavengers", in: path)
        let spanish = has("spanish", "traducciones", "raiv", "telegram", "reglamentosoficiales", "iacp", in: path)
            || has("swi01es", "spanish", "aprende", "campana", "referencia", "reglas", "reglamento", "preguntas", in: file)
            || name.contains("_ES")
        result.language = spanish && !english ? .spanish : .english
        // A file that says it is in English is, whatever folder it sits in.
        if file.hasSuffix("ingles") {
            result.language = .english
            result.origin = .official
        }

        // Kind.
        if has("escenografia", in: path) {
            result.kind = .scenery
        } else if has("campaignlog", "hojadecampana", "registro", "squadsheet", in: file) {
            result.kind = .log
        } else if has("faq", "preguntas", "reference", "referencia", "torneo", "tournamentrules", "officialchanges", in: file) {
            result.kind = .reference
        } else if has("pnp", "cartas", "carta", "printandplay", "imprimib", "maqueta", "tablemat", "miniusa", "standardusa", "personajes", "plansecreto") {
            result.kind = .printable
        } else if has("campaignguide", "guiadecampana", "campana", in: file)
                    || (file.contains("misiones") && !file.contains("sinmisiones")) {
            result.kind = .campaign
        } else if has("rulessheet", "instrucciones", in: file) || has("hojasdemision", in: path) {
            result.kind = .mission
        } else if file.hasPrefix("camscanner") {
            result.kind = .rulebook
        } else if has("rulebook", "reglamento", "reglas", "rules", "learntoplay", "aprende", "skirmishguide", "escaramuza", "guia") {
            result.kind = .rulebook
        }

        // Blister pack translations carry only the name of the figure.
        if result.kind == .other && path.contains("blister") { result.kind = .printable }

        // Mode and contents.
        if has("skirmish", "escaramuza", "torneo", "tournament", in: file) {
            result.mode = .skirmish
        } else if result.kind == .campaign || result.kind == .log {
            result.mode = .campaign
        }
        if result.kind == .campaign || result.kind == .mission || has("mision", "mission", in: file) {
            result.contents.insert(.missions)
        }
        if result.kind == .printable { result.contents.insert(.cards) }
        if has("mapa", "tablemat", "raids", "loseta", in: file) { result.contents.insert(.maps) }
        return result
    }
}

extension PDFRecord {
    /// The user's correction, or the guess while there is none.
    public var properties: DocumentProperties {
        get { edited ?? DocumentProperties.guess(name: name, folder: folder ?? "") }
        set { edited = newValue }
    }
}

/// Which of the two languages a box or pack still lacks for a kind of document.
public struct LanguageGaps: Sendable {
    private let have: Set<String>

    public init(_ records: [PDFRecord]) {
        have = Set(records.map { Self.key($0.properties, $0.properties.language) })
    }

    private static func key(_ properties: DocumentProperties, _ language: DocumentLanguage) -> String {
        "\(properties.product)|\(properties.kind.rawValue)|\(language.rawValue)"
    }

    /// The language still missing for this document, if any. Fan material and loose files are not tracked.
    public func missing(for properties: DocumentProperties) -> DocumentLanguage? {
        let tracked: Set<DocumentKind> = [.rulebook, .reference, .campaign, .mission]
        guard tracked.contains(properties.kind), properties.origin != .fan, !properties.product.isEmpty else { return nil }
        let other = properties.language.other
        return have.contains(Self.key(properties, other)) ? nil : other
    }
}
