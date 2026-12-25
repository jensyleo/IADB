import CoreGraphics
import Foundation
import Testing
@testable import IADBCore

@Test func onlyPermanentBonusesCount() {
    let coat = CardBonus.found(in: "Combat Coat\n+2 Health\nWhile defending, you may convert 1 result.")
    #expect(coat.health == 2 && coat.speed == 0)
    let elite = CardBonus.found(in: "Rebel Elite\nApply +3 Health and\n+1 Endurance to your hero.\nWhen you use it, it applies Blast 2.")
    #expect(elite.health == 3 && elite.endurance == 1)
    #expect(CardBonus.found(in: "Apply +1 Speed to\nyour hero.\nYou ignore additional movement.").speed == 1)
    #expect(CardBonus.found(in: "Aplica +1 de Velocidad a tu héroe.").speed == 1)
    #expect(CardBonus.found(in: "While you are wounded, apply +1 Speed to your hero.") == Attributes())
    #expect(CardBonus.found(in: "Exhaust this card to gain +2 Health.") == Attributes())
}

@Test func bonusesRaiseTheLimitsAndLeaveWithTheCard() {
    var player = Player(name: "Biv")
    var sheet = Attributes()
    sheet.health = 13
    sheet.endurance = 4
    player.attributes = sheet
    var coat = Attributes()
    coat.health = 2
    player.setBonus(coat)
    player.wounds = 15
    #expect(player.limits.health == 15 && player.isDefeated)
    player.setBonus(Attributes())
    #expect(player.wounds == 13 && player.attributes.health == 13)
}

@Test func diceAreReadFromTheFootOfASheet() throws {
    let context = try #require(CGContext(data: nil, width: 1500, height: 1200, bitsPerComponent: 8, bytesPerRow: 0,
                                         space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
    context.setFillColor(CGColor(red: 0.6, green: 0.55, blue: 0.48, alpha: 1))
    context.fill(CGRect(x: 0, y: 0, width: 1500, height: 1200))
    // Origin is bottom left here: the squares sit about 6.5 % above the foot.
    func square(_ x: Double, _ color: CGColor) {
        context.setFillColor(color)
        context.fill(CGRect(x: x * 1500, y: 68, width: 24, height: 22))
    }
    let blue = CGColor(red: 0.2, green: 0.6, blue: 0.9, alpha: 1), green = CGColor(red: 0.45, green: 0.72, blue: 0.2, alpha: 1)
    let yellow = CGColor(red: 0.98, green: 0.88, blue: 0.15, alpha: 1)
    square(0.54, blue); square(0.563, green); square(0.586, yellow)
    square(0.72, blue)
    square(0.88, green); square(0.903, green)
    let image = try #require(context.makeImage())
    let dice = try #require(HeroDice.read(from: image))
    #expect(dice.strength == [.blue, .green, .yellow])
    #expect(dice.insight == [.blue])
    #expect(dice.tech == [.green, .green])
}

@Test func documentsAreNamedByBoxDocumentAndLanguage() {
    var one = PDFRecord(name: "swi01_guia_referencia_es_print.pdf", pageCount: 1, byteSize: 1)
    var two = PDFRecord(name: "Guia de referencia.pdf", pageCount: 1, byteSize: 1)
    var properties = DocumentProperties()
    properties.kind = .reference
    properties.product = "Core Box"
    properties.language = .spanish
    one.properties = properties
    two.properties = properties
    let names = DocumentName.all([one, two]) { $0 }
    #expect(names[two.id] == "Core Box — Rules Reference (ES) · 1")
    #expect(names[one.id] == "Core Box — Rules Reference (ES) · 2")
}

@Test func abilitiesAreSplitAndTheirCostRead() {
    let read = """
    Close and Personal
    4→24: Perform a o
    attack using 1 red and
    1 yellow die. Then,
    perform 1 additional
    attack.
    Deadly Precision
    14: Use while attacking to
    reroll 1 attack die.
    OLFL OFFG 20
    """
    let abilities = HeroAbility.parse(read)
    #expect(abilities.map(\.title) == ["Close and Personal", "Deadly Precision"])
    #expect(abilities[0].action && abilities[0].strain == 2)
    #expect(abilities[0].text.hasPrefix("Perform a ◇ attack"))
    #expect(!abilities[1].action && abilities[1].strain == 1)
    #expect(abilities[1].text == "Use while attacking to reroll 1 attack die.")
}

@Test func oneVersionKeepsTheOfficialCopyInTheChosenLanguage() {
    func record(_ name: String, _ language: DocumentLanguage, _ kind: DocumentKind, size: Int = 1) -> PDFRecord {
        var properties = DocumentProperties()
        properties.kind = kind
        properties.product = "Core Box"
        properties.language = language
        var record = PDFRecord(name: name, pageCount: 1, byteSize: size)
        record.properties = properties
        return record
    }
    let english = record("learn_to_play.pdf", .english, .rulebook, size: 9)
    let scan = record("Aprende a jugar escaneado.pdf", .spanish, .rulebook, size: 9)
    let spanish = record("Aprende a jugar.pdf", .spanish, .rulebook, size: 5)
    let guide = record("skirmish_guide.pdf", .english, .rulebook)
    let sheets = [record("Ficha A.pdf", .english, .reference), record("Ficha B.pdf", .english, .reference)]
    let kept = DocumentName.oneEach([english, scan, spanish, guide] + sheets, prefer: .spanish)
    #expect(kept == Set(([spanish, guide] + sheets).map(\.id)))
}

@Test func skirmishMapsAreToldFromMissionCards() {
    func card(_ path: String) -> Card { Card(name: "x", category: .mission, sourceName: path) }
    let fine = card("Drive/Mapas Escaramuza/Mapas Ingles 300ppp/Anchorhead Bar (Obi-Wan Kenobi) 5100x7200.jpg")
    let small = card("Drive/Mapas Escaramuza/Mapas Ingles 96PPP/Anchorhead Bar (Obi-Wan Kenobi) 2550x3600.jpg")
    let gallery = card("cards-boardwars/Skirmish-Maps/Anchorhead Bar.jpg")
    let mission = card("Cartas/Skirmish-Maps/Skirmish Mission Cards/Relics (A).png")
    #expect(!SkirmishMap.holds(mission))
    let maps = SkirmishMap.list([gallery, small, fine, mission])
    #expect(maps.map(\.id) == [fine.id])
    #expect(maps.first?.title == "Anchorhead Bar (Obi-Wan Kenobi)")
}
