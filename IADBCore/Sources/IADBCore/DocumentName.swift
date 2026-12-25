import Foundation

/// The naming standard for documents, built from their properties and never written over the file:
///
///     Box or pack — Document — Detail (ES|EN) · copy number
///
/// "Document" is one of the components the game prints: Learn to Play, Rules Reference, Campaign Guide,
/// Skirmish Guide, Rules, Rules Sheet, Campaign Log. It follows the language of the interface, while the
/// code at the end says the language the document is written in.
/// The documents the game prints, as the naming standard calls them.
public enum DocumentSheet: String, CaseIterable, Identifiable, Sendable {
    case learnToPlay, rulesReference, rules, campaignGuide, campaignMissions, campaignLog, skirmishGuide
    case tournament, squadSheet, scoreSheet, faq, officialChanges, rulesSheet, printAndPlay, reference

    public var id: String { rawValue }

    /// A box has one of these; of the others it can have several different ones.
    var isSingle: Bool { ![.campaignMissions, .rulesSheet, .printAndPlay, .reference].contains(self) }

    public var title: String {
        switch self {
        case .learnToPlay: String(localized: "Learn to Play")
        case .rulesReference: String(localized: "Rules Reference")
        case .rules: String(localized: "Rules")
        case .campaignGuide: String(localized: "Campaign Guide")
        case .campaignMissions: String(localized: "Campaign Missions")
        case .campaignLog: String(localized: "Campaign Log")
        case .skirmishGuide: String(localized: "Skirmish Guide")
        case .tournament: String(localized: "Tournament Rules")
        case .squadSheet: String(localized: "Squad Sheet")
        case .scoreSheet: String(localized: "Score Sheet")
        case .faq: String(localized: "FAQ")
        case .officialChanges: String(localized: "Official Changes")
        case .rulesSheet: String(localized: "Rules Sheet")
        case .printAndPlay: String(localized: "Print and Play")
        case .reference: String(localized: "Reference")
        }
    }
}

public enum DocumentName {
    public static func title(_ record: PDFRecord) -> String? { sheet(record)?.title }

    /// Which of the game's documents a file is; nil for what the standard does not cover.
    public static func sheet(_ record: PDFRecord) -> DocumentSheet? {
        let properties = record.properties
        let file = ImageMatcher.key((record.name as NSString).deletingPathExtension)
        func has(_ words: String...) -> Bool { words.contains { file.contains($0) } }

        switch properties.kind {
        case .scenery, .other: return nil
        case .printable, .mission, .log: if properties.product.isEmpty { return nil }
        case .rulebook, .reference, .campaign: break
        }
        if has("learntoplay", "aprendeajugar") { return .learnToPlay }
        if has("rulesreference", "guiadereferencia", "guiareferencia") { return .rulesReference }
        if has("faq", "preguntas") { return .faq }
        if has("officialchanges") { return .officialChanges }
        if has("torneo", "tournament") { return .tournament }
        if has("squadsheet") { return .squadSheet }
        if has("scoresheet") { return .scoreSheet }
        if properties.kind == .log || has("campaignlog", "hojadecampana") { return .campaignLog }
        if has("skirmish", "escaramuza") { return .skirmishGuide }
        switch properties.kind {
        case .campaign: return has("mision") && !has("guia", "guide") ? .campaignMissions : .campaignGuide
        case .mission: return .rulesSheet
        case .printable: return .printAndPlay
        case .reference: return .reference
        default: return .rules
        }
    }

    /// One file of each document, among editions, translations and scans of the same one. The preferred
    /// language wins, then the official edition, a plain copy over a scan or summary, the newer version
    /// and the fuller file. Documents a box holds several different ones of are all kept.
    public static func oneEach(_ records: [PDFRecord], prefer language: DocumentLanguage) -> Set<UUID> {
        var best: [String: PDFRecord] = [:]
        var kept: Set<UUID> = []
        for record in records {
            guard let sheet = sheet(record), sheet.isSingle else {
                kept.insert(record.id)
                continue
            }
            let file = ImageMatcher.key(record.name)
            // Campaigns and projects with their own name are other documents, not other editions.
            let own = ["legendsofthealliance", "continuity", "raiv"].filter { file.contains($0) }
            // Loose rules of no box and no name have nothing to say they are the same book.
            if record.properties.product.isEmpty, own.isEmpty, sheet == .rules || sheet == .skirmishGuide {
                kept.insert(record.id)
                continue
            }
            let key = ([record.properties.product, sheet.rawValue] + own).joined(separator: "|")
            if let other = best[key], !better(record, than: other, language) { continue }
            best[key] = record
        }
        return kept.union(best.values.map(\.id))
    }

    private static func better(_ a: PDFRecord, than b: PDFRecord, _ language: DocumentLanguage) -> Bool {
        func score(_ record: PDFRecord) -> (Int, Int, Int, String, Int, String) {
            let file = ImageMatcher.key(record.name)
            let plain = !["escaneado", "camscanner", "resumen"].contains { file.contains($0) }
            let version = details(record).last { $0.hasPrefix("v") && $0.dropFirst().first?.isNumber == true } ?? ""
            return (record.properties.language == language ? 1 : 0, record.properties.origin == .official ? 1 : 0,
                    plain ? 1 : 0, version, record.byteSize, record.id.uuidString)
        }
        return score(a) > score(b)
    }

    /// What tells this file apart from others of the same box and document.
    public static func details(_ record: PDFRecord) -> [String] {
        let stem = (record.name as NSString).deletingPathExtension
        let file = ImageMatcher.key(stem)
        let folder = ImageMatcher.key(record.folder ?? "")
        var result: [String] = []
        // Sheets all called "Instructions" are told apart by the figure whose folder holds them.
        if file == "instrucciones", let figure = record.folder?.split(separator: "/").last { result.append(String(figure)) }
        if file.contains("legendsofthealliance") { result.append("Legends of the Alliance") }
        if file.contains("continuity") { result.append("IA Continuity Project") }
        if folder.contains("raiv") || file.contains("raiv") { result.append("RAIV") }
        if file.contains("miniusa") { result.append("Mini USA") }
        if file.contains("standardusa") { result.append("Standard USA") }
        if file.contains("sinmisiones") { result.append(String(localized: "without missions")) }
        if file.contains("conmisiones"), record.properties.kind != .campaign { result.append(String(localized: "with missions")) }
        if file.contains("corregido") { result.append(String(localized: "corrected")) }
        if file.contains("rellenable") { result.append(String(localized: "fillable")) }
        if file.contains("resumen") { result.append(String(localized: "summary")) }
        if file.contains("escaneado") || file.contains("camscanner") { result.append(String(localized: "scan")) }
        // A version number such as "4.0" or "v3.3".
        if let range = stem.range(of: #"(?<![\d.])\d\.\d{1,2}(\.\d)?(?![\d.])"#, options: .regularExpression) {
            result.append("v" + stem[range])
        }
        return result
    }

    /// The standard names of a whole library. Files the standard does not cover keep their own, and two
    /// that would end up alike are numbered in the order of their file names.
    public static func all(_ records: [PDFRecord], product: (String) -> String) -> [UUID: String] {
        var names: [UUID: String] = [:]
        for record in records {
            guard let document = title(record) else {
                names[record.id] = (record.name as NSString).deletingPathExtension
                continue
            }
            let parts = [product(record.properties.product), document] + details(record)
            let language = record.properties.language == .spanish ? "ES" : "EN"
            names[record.id] = parts.filter { !$0.isEmpty }.joined(separator: " — ") + " (\(language))"
        }
        let repeated = Dictionary(grouping: records) { names[$0.id] ?? "" }.values.filter { $0.count > 1 }
        for group in repeated {
            let ordered = group.filter { title($0) != nil }.sorted {
                ($0.name, $0.folder ?? "", $0.id.uuidString) < ($1.name, $1.folder ?? "", $1.id.uuidString)
            }
            for (number, record) in ordered.enumerated() { names[record.id, default: ""] += " · \(number + 1)" }
        }
        return names
    }
}
