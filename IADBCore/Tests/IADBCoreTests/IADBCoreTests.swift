//
//  IADBCoreTests.swift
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

import AppKit
import Testing
@testable import IADBCore

struct IADBCoreTests {
    @Test func loadsPlayersSavedWithoutAttributes() throws {
        let json = #"{"id":"6F9619FF-8B86-D011-B42D-00C04FC964FF","name":"P","cards":[],"wounds":2,"strain":0,"experience":0,"credits":0}"#
        var player = try JSONDecoder().decode(Player.self, from: Data(json.utf8))
        #expect(player.wounds == 2)
        #expect(player.attributes == Attributes())
        player.toggle(.stunned)
        player.attributes.health = 12
        let again = try JSONDecoder().decode(Player.self, from: JSONEncoder().encode(player))
        #expect(again.conditions == [.stunned])
        #expect(again.attributes.health == 12)
        player.toggle(.stunned)
        #expect(player.conditions.isEmpty)
    }

    @Test func deletingACardRemovesEveryReference() {
        let front = Card(name: "A", category: .item)
        var other = Card(name: "B", category: .item)
        other.backID = front.id
        var db = Database(cards: [front, other])
        db.session.players = [Player(name: "P", cards: [TableCard(cardID: front.id)])]
        db.removeCard(front.id)
        #expect(db.cards.map(\.name) == ["B"])
        #expect(db.cards[0].backID == nil)
        #expect(db.session.players[0].cards.isEmpty)
    }

    @Test func searchIgnoresCaseAndAccents() {
        var card = Card(name: "Botiquín", category: .equipment)
        card.text = "Recupera heridas"
        #expect(card.matches("botiquin"))
        #expect(card.matches("HERIDAS"))
        #expect(!card.matches("arma"))
    }

    @Test func readsSpanishTextFromAnImage() async throws {
        let context = try #require(CGContext(data: nil, width: 1200, height: 300, bitsPerComponent: 8, bytesPerRow: 0,
                                             space: CGColorSpaceCreateDeviceRGB(),
                                             bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setFillColor(.white)
        context.fill(CGRect(x: 0, y: 0, width: 1200, height: 300))
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
        NSAttributedString(string: "Acción rápida: el pequeño explorador recibe daño",
                           attributes: [.font: NSFont.systemFont(ofSize: 40), .foregroundColor: NSColor.black])
            .draw(at: CGPoint(x: 30, y: 130))
        NSGraphicsContext.restoreGraphicsState()
        let text = await PDFCropper.recognizeText(in: try #require(context.makeImage()))
        for word in ["Acción", "rápida", "pequeño", "daño"] { #expect(text.contains(word), "\(text)") }
    }
}

@Test func importsCatalogFolder() throws {
    let folder = FileManager.default.temporaryDirectory.appending(path: "iadb-catalog-\(UUID())")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: folder) }
    func write(_ name: String, _ json: String) throws {
        try Data(json.utf8).write(to: folder.appending(path: "\(name).json"))
    }
    try write("heroes", #"[{"id":"h1","name":"Hero One"}]"#)
    try write("hero-class-cards", #"[{"id":"c1","name":"Staff","hero_id":"h1","xp":null,"traits":null}]"#)
    try write("resources", #"[{"title":"Ok","url":"https://example.com"},{"title":"Bad","url":"file:///etc/passwd"}]"#)

    let catalog = try CatalogImporter.load(folder: folder)
    #expect(catalog.entries.count == 2)
    #expect(catalog.entries.last?.group == "Hero One")
    #expect(catalog.resources.map(\.title) == ["Ok"])

    try write("heroes", #"{"not":"a list"}"#)
    #expect(throws: CatalogImporter.InvalidFile.self) { try CatalogImporter.load(folder: folder) }
}

@Test func fillsCardFromCatalogEntry() throws {
    var entry = CatalogEntry(id: "d1", category: .deployment, name: "Trooper")
    entry.group = "Imperial"
    entry.traits = ["Soldier"]
    var card = Card(name: "", category: .custom)
    card.apply(entry)
    #expect(card.name == "Trooper")
    #expect(card.category == .deployment)
    #expect(card.tags == "Imperial, Soldier")
    #expect(card.catalogID == "d1")

    // Libraries saved before the field existed must still load.
    let old = #"{"id":"6A4B6C6E-0000-0000-0000-000000000000","name":"A","category":"hero","expansion":"","tags":"","notes":"","text":"","sourceName":"","sourcePage":0}"#
    #expect(try JSONDecoder().decode(Card.self, from: Data(old.utf8)).catalogID == nil)
}

@Test func matchesImagesByName() {
    var elite = CatalogEntry(id: "e", category: .deployment, name: "Stormtrooper")
    elite.elite = true
    let matcher = ImageMatcher([CatalogEntry(id: "s", category: .deployment, name: "Stormtrooper"), elite])
    #expect(matcher.card(path: "cards/stormtrooper.png").catalogID == "s")
    #expect(matcher.card(path: "cards/Stormtrooper_Elite.jpg").catalogID == "e")
    let mini = matcher.card(path: "set/Miniatures/Stormtrooper.png")
    #expect(mini.category == .miniature)
    #expect(mini.catalogID == nil)
    #expect(matcher.card(path: "x/unknown.png").category == .reference)
}

@Test func matchesGalleryFolderLayout() {
    var elite = CatalogEntry(id: "e", category: .deployment, name: "Rebel Saboteur")
    elite.elite = true
    let matcher = ImageMatcher([CatalogEntry(id: "h", category: .hero, name: "Diala Passil"), elite])
    let cards = matcher.cards(paths: [
        "x/Core-Box/Rebel Heroes/Diala Passil/Diala Hero Healthy.jpg",
        "x/Core-Box/Rebel Heroes/Diala Passil/Diala Hero Wounded.jpg",
        "x/Ally-and-Villain-Packs/Wave-1/Rebel Saboteurs/Deployment Cards/Elite-Rebel-Saboteur_errata.png",
        "x/Ally-and-Villain-Packs/Wave-1/Rebel Saboteurs/Deployment Cards/Back.jpg",
        "x/Skirmish-Maps/Anchorhead Bar.jpg",
    ])
    #expect(cards[0].catalogID == "h")
    #expect(cards[0].backID == cards[1].id)
    #expect(cards[2].catalogID == "e")
    #expect(cards[2].backID == cards[3].id)
    #expect(cards[4].category == .mission)
}

@Test func filtersCardsByTheirFolder() {
    var figure = CatalogEntry(id: "d", category: .deployment, name: "Han Solo")
    figure.group = "Rebel"
    figure.unique = true
    var deployment = Card(name: "Han Solo", category: .deployment, sourceName: "x/Ally-and-Villain-Packs/Wave-1/Han Solo/Deployment Cards/Han Solo.jpg")
    deployment.catalogID = "d"
    let command = Card(name: "Disable", category: .command, sourceName: "x/Ally-and-Villain-Packs/Wave-1/Han Solo/Command Cards/Disable.jpg")
    let hero = Card(name: "Plasteel Staff", category: .heroClass, sourceName: "x/Core-Box/Rebel Heroes/Diala Passil/Plasteel Staff.jpg")
    let back = Card(name: "Back", category: .reference, sourceName: "x/Core-Box/Command Cards/back.jpg")
    let cards = [deployment, command, hero, back]
    let index = CardIndex(cards: cards, catalog: [figure])

    #expect(index.facets[command.id]?.names(.faction) == index.facets[deployment.id]?.names(.faction))
    #expect(index.facets[hero.id]?.names(.hero) == ["Diala Passil"])
    #expect(index.facets[hero.id]?.names(.box) == ["Core Box"])
    #expect(cards.filter { index.includes($0, selection: [:], extras: false) }.count == 3)
    #expect(cards.filter { index.includes($0, selection: [.box: "Core Box"], extras: true) }.count == 2)
    #expect(index.options(.box, cards: cards, selection: [:], extras: false).map(\.count) == [1, 2])
    #expect(cards.sorted(by: index.collectionOrder).first?.id == hero.id || cards.sorted(by: index.collectionOrder).first?.id == back.id)
}

@Test func sameGalleryPictureHasOneIdentity() {
    #expect(ImageMatcher.identity(path: "cards-boardwars/Core-Box/a.jpg") == ImageMatcher.identity(path: "Fuentes/Cartas/Core-Box/a.jpg"))
    #expect(ImageMatcher.identity(path: "x/a.jpg") == "x/a.jpg")
}

@Test func communityFoldersStayOutOfTheOfficialView() {
    func card(_ source: String) -> Card {
        var card = Card(name: source, category: .hero)
        card.sourceName = source
        return card
    }
    let official = card("x/Core-Box/Rebel Heroes/Diala Passil/hero.jpg"), fan = card("x/In The Dark/Cards/a.png")
    let both = CardIndex(cards: [official, fan], catalog: [])
    #expect(both.includes(official, selection: [:], extras: false))
    #expect(!both.includes(fan, selection: [:], extras: false))
    #expect(both.includes(fan, selection: [:], extras: false, community: true))
    #expect(CardIndex(cards: [fan], catalog: []).includes(fan, selection: [:], extras: false))
}

@Test func heroKitBringsSheetWeaponAndAttributes() {
    func card(_ name: String, _ catalogID: String? = nil) -> Card {
        var card = Card(name: name, category: .heroClass)
        card.sourceName = "x/Core-Box/Rebel Heroes/Drokkatta/\(name).jpg"
        card.catalogID = catalogID
        return card
    }
    var sheet = CatalogEntry(id: "h", category: .hero, name: "Drokkatta")
    sheet.health = 13
    sheet.endurance = 4
    sheet.speed = 4
    let weapon = CatalogEntry(id: "w", category: .heroClass, name: "Boomer")
    var upgrade = CatalogEntry(id: "u", category: .heroClass, name: "Upgrade")
    upgrade.experience = 2
    let cards = [card("Drokkatta healthy"), card("Drokkatta wounded"), card("Boomer", "w"), card("Upgrade", "u")]
    let catalog = [sheet, weapon, upgrade]
    let roster = HeroKit.roster(cards: cards, catalog: catalog, index: CardIndex(cards: cards, catalog: catalog))
    var player = roster[0].player()
    #expect(player.cards.count == 2)
    #expect(player.attributes.health == 13)

    player.wounds = 9
    player.strain = 1
    player.rest()
    #expect(player.strain == 0 && player.wounds == 6)
    player.setWounded(true)
    #expect(player.wounds == 0 && player.attributes.endurance == 3 && player.attributes.speed == 3)
    player.setWounded(false)
    #expect(player.attributes.endurance == 4)

    var session = Session(players: [player])
    session.players[0].cards[1].state = .exhausted
    session.endRound()
    #expect(session.round == 2 && session.players[0].cards[1].state == .ready)
}

@Test func eachSideOnlyTakesItsOwnCards() {
    func card(_ path: String) -> Card {
        var card = Card(name: path, category: .heroClass)
        card.sourceName = "x/Core-Box/" + path
        return card
    }
    let mine = card("Rebel Heroes/Gaarkhan/Rampage.jpg"), other = card("Rebel Heroes/Diala Passil/Force Throw.jpg")
    let item = card("Rebel Upgrades/Tier 1/Vibroknife.jpg"), supply = card("Supply Deck/Medpac.jpg")
    let empire = card("Imperial Class Decks/Military Might/Armored.jpg"), agenda = card("Agenda Deck/Plot.jpg")
    let index = CardIndex(cards: [mine, other, item, supply, empire, agenda], catalog: [])
    func hero(_ card: Card) -> Bool { index.isUsable(card, byHero: "Gaarkhan", entry: nil) }
    #expect(hero(mine) && hero(item) && hero(supply))
    #expect(!hero(other) && !hero(empire) && !hero(agenda))
    #expect(index.isUsableByImperial(empire, deck: "Military Might", entry: nil))
    #expect(!index.isUsableByImperial(empire, deck: "Nemeses", entry: nil))
    #expect(index.isUsableByImperial(agenda, deck: "", entry: nil))
    #expect(!index.isUsableByImperial(item, deck: "", entry: nil))
    #expect(index.imperialDecks() == ["Military Might"])
}

@Test func relinksMisspelledGalleryCards() {
    var warrior = CatalogEntry(id: "w", category: .deployment, name: "Wookiee Warrior")
    warrior.health = 11
    let power = CatalogEntry(id: "a", category: .agenda, name: "Dark Obsession")
    let command = CatalogEntry(id: "c", category: .command, name: "Dark Obsession")
    let catalog = [warrior, power, command]
    var cards = [
        Card(name: "Wookie Warrior", category: .deployment, sourceName: "x/Ally-and-Villain-Packs/W/Deployment Cards/Wookie Warrior.jpg"),
        Card(name: "Dark Obsession", category: .command, sourceName: "x/Core-Box/Agenda Decks/Lord Vaders Command/Dark Obsession.jpg"),
        Card(name: "My name", category: .deployment, sourceName: "x/Core-Box/Deployment Cards/Wookie Warrior.jpg"),
    ]
    cards[1].catalogID = "c"
    let matcher = ImageMatcher(catalog)
    #expect(matcher.relink(&cards, catalog: catalog) == 2)
    #expect(cards[0].catalogID == "w" && cards[1].catalogID == "a" && cards[2].name == "My name")
    #expect(matcher.relink(&cards, catalog: catalog) == 0)
}

@Test func figuresHoldAtMostTwoPowerTokens() throws {
    var player = Player(name: "A")
    player.cycle(.damage)
    player.cycle(.damage)
    #expect(player.tokens == [.damage, .damage])
    player.cycle(.block)
    #expect(player.tokens.count == 2)
    player.cycle(.damage)
    #expect(player.tokens.isEmpty)
    var ally = Enemy(name: "B", health: 5)
    ally.toggle(.stunned)
    ally.cycle(.evade)
    var free = ally
    for _ in 0..<3 { free.cycle(.surge, unlimited: true) }
    #expect(free.tokens.filter { $0 == .surge }.count == 3)
    free.remove(.surge)
    #expect(free.tokens.filter { $0 == .surge }.count == 2)
    let again = try JSONDecoder().decode(Enemy.self, from: JSONEncoder().encode(ally))
    #expect(again.conditions == [.stunned] && again.tokens == [.evade])
}

@Test func changedLimitsKeepDamageAndStrainInside() {
    var card = Attributes()
    card.speed = 4
    card.endurance = 5
    card.health = 12
    var player = Player(name: "A", wounds: 10, strain: 5)
    var custom = card
    custom.health = 8
    custom.endurance = 3
    player.setLimits(custom)
    #expect(player.wounds == 8 && player.strain == 3)
    #expect(card.whenWounded.speed == 3 && card.whenWounded.endurance == 4 && card.whenWounded.health == 12)
}

@Test func documentsAreClassifiedFromNameAndFolder() {
    let hoth = DocumentProperties.guess(name: "Reglamento Regreso a Hoth completo.pdf", folder: "Telegram/Spanish/03 Return to Hoth")
    #expect(hoth.product == "Return to Hoth" && hoth.language == .spanish && hoth.kind == .rulebook)
    let sheet = DocumentProperties.guess(name: "han-solo-rules-sheet.pdf", folder: "Hojas de misión EN")
    #expect(sheet.product == "Han Solo" && sheet.language == .english && sheet.kind == .mission && sheet.origin == .official)
    let wall = DocumentProperties.guess(name: "doors.pdf", folder: "IADB-Fuentes/Escenografia/Generic Sci-Fi/Doors")
    #expect(wall.kind == .scenery && wall.origin == .fan && wall.product.isEmpty)
    let core = DocumentProperties.guess(name: "SWI01ES_Campaign-Guide_ES_RED.pdf", folder: "IADB-Fuentes/Reglamentos FFG")
    #expect(core.product == "Core Box" && core.language == .spanish && core.kind == .campaign)
}



@Test func aDocumentInOneLanguageIsMarkedUntilTheOtherArrives() {
    let spanish = PDFRecord(name: "swi24_reglas_bespin.pdf", pageCount: 1, byteSize: 1)
    var english = PDFRecord(name: "swi24_rulebook.pdf", pageCount: 1, byteSize: 2)
    var properties = spanish.properties
    #expect(LanguageGaps([spanish]).missing(for: properties) == .english)
    properties.language = .english
    english.properties = properties
    #expect(LanguageGaps([spanish, english]).missing(for: spanish.properties) == nil)
}

@Test func foldersFillByHandOrByRuleAndForgetWhatIsDeleted() throws {
    let spanish = PDFRecord(name: "reglas.pdf", pageCount: 1, byteSize: 1)
    var rule = DocumentRule()
    rule.language = .english
    #expect(!Shelf(name: "A", rule: rule).holds(spanish))
    var database = Database(documents: [spanish])
    var shelf = Shelf(name: "B")
    shelf.documents = [spanish.id]
    database.shelves = [shelf]
    database.favorites.documents = [spanish.id]
    let again = try JSONDecoder().decode(Database.self, from: JSONEncoder().encode(database))
    #expect(again.shelves.first?.holds(spanish) == true)
    database.removeDocument(spanish.id)
    #expect(database.shelves.first?.documents.isEmpty == true && database.favorites.documents.isEmpty)
    // A library saved before folders existed still loads.
    let old = try JSONDecoder().decode(Database.self, from: JSONEncoder().encode(Database()))
    #expect(old.shelves.isEmpty)
}

@Test func onlyWhatIsOwnedPassesTheCollectionFilter() {
    var pack = CatalogProduct(id: "1", name: "Ahsoka Tano")
    pack.type = "Ally Pack"
    pack.wave = 10
    var core = CatalogProduct(id: "2", name: "Imperial Assault Core Set")
    core.type = "Core Game"
    let mine = Ownership(owned: [core.name, pack.name], products: [core, pack])
    #expect(mine.covers(product: "Core Box") && mine.covers(product: "Wave 10") && mine.covers(product: "Ahsoka"))
    #expect(mine.covers(product: ""))
    #expect(!mine.covers(product: "Twin Shadows") && !mine.covers(product: "Wave 2") && !mine.covers(product: "Maul"))
}

@Test func seatsShareTheTableEvenly() {
    let one = SeatGrid(count: 1, width: 1000, height: 700)
    #expect(one.columns == 1 && one.tileWidth == 984 && one.tileHeight == 684)
    #expect(SeatGrid(count: 2, width: 1000, height: 700).columns == 2)
    #expect(SeatGrid(count: 3, width: 1000, height: 700).columns == 3)
    #expect(SeatGrid(count: 4, width: 1000, height: 700).columns == 4)
    // A full table turns compact so that nobody is left below the fold.
    let full = SeatGrid(count: 8, width: 1000, height: 700)
    #expect(full.compact && full.columns == 4 && full.tileHeight == 338)
    #expect(!one.compact)
    // Too small even for that: the compact tiles keep their least height and the table scrolls.
    let tiny = SeatGrid(count: 8, width: 600, height: 420)
    #expect(tiny.compact && tiny.tileHeight == 300)
}

@Test func heroTilesKeepRealProportions() {
    // A lone hero is the model: a large sheet with the counters beside it.
    let alone = HeroLayout(width: 984, height: 684)
    #expect(alone.beside && alone.sheetWidth > 480 && alone.cardWidth > 150 && alone.tokenSize == 60)
    // A crowded tile keeps a readable sheet rather than shrinking to fit.
    let crowded = HeroLayout(width: 240, height: 340)
    #expect(!crowded.beside && crowded.unit == 1.6 && crowded.sheetWidth == 203 && crowded.tokenSize == 42)
}

@Test func theLogKeepsOneLinePerCounterAndNotesANewGame() {
    var session = Session(players: [Player(name: "Hero")])
    let start = session
    session.players[0].wounds = 1
    session.record(since: start, at: Date(timeIntervalSince1970: 0))
    let hit = session
    session.players[0].wounds = 2
    session.record(since: hit, at: Date(timeIntervalSince1970: 2))
    #expect(session.log.count == 1)

    var cleared = session
    cleared.log = []
    cleared.record(since: session)
    #expect(cleared.log.isEmpty)

    var other = Session()
    other.record(since: session)
    #expect(other.log.map(\.key) == ["new"])
}

@Test func uniqueCharactersAreNotMarkedElite() {
    var entry = CatalogEntry(id: "c", category: .deployment, name: "Chewbacca")
    entry.elite = true
    entry.unique = true
    #expect(entry.displayName == "Chewbacca")

    var database = Database()
    database.session.allies = [Enemy(name: "Chewbacca (Elite)", health: 15), Enemy(name: "Chewbacca (Élite) 2", health: 15)]
    database.session.enemies = [Enemy(name: "Stormtrooper (Elite)", health: 3)]
    let changed = database.unmarkUniques([entry])
    #expect(changed)
    #expect(database.session.allies.map(\.name) == ["Chewbacca", "Chewbacca 2"])
    #expect(database.session.enemies.map(\.name) == ["Stormtrooper (Elite)"])
    let again = database.unmarkUniques([entry])
    #expect(!again)
}

@Test func quickSearchNeedsEveryWordAndPutsNamesFirst() {
    var blaster = Card(name: "Repeating Blaster", category: .item)
    blaster.tags = "Heavy, Blaster"
    var coat = Card(name: "Combat Coat", category: .item)
    coat.notes = "goes with the blaster"
    let search = CardSearch(cards: [coat, blaster], index: CardIndex(cards: [coat, blaster], catalog: []),
                            translated: { $0 == "Heavy" ? "Pesado" : $0 })
    #expect(search.find("blaster") == [blaster.id, coat.id])
    #expect(search.find("BLASTER pesado") == [blaster.id])
    #expect(search.find("blaster wookiee").isEmpty)
    #expect(search.find("  ").isEmpty)
}

@Test func rulesWordsAreFoundInBothLanguages() {
    #expect(CardKeyword.found(in: "~: Pierce 1, Bleed\n+2 Accuracy") == [.accuracy, .pierce, .bleed])
    #expect(CardKeyword.found(in: "Puedes volver a\ntirar 1 dado. Re-\ncupera 2.") == [.reroll, .recover])
    #expect(CardKeyword.found(in: "Precisión +2, Perforante 1, gran alcance") == [.accuracy, .pierce, .reach])
    #expect(CardKeyword.found(in: "Explosive. Breach the door.").isEmpty)
}

@Test func cardsAreFilteredByWhatTheirTextSays() {
    var blaster = Card(name: "Blaster", category: .item)
    blaster.text = "~: Pierce 1"
    let coat = Card(name: "Coat", category: .item)
    let index = CardIndex(cards: [blaster, coat], catalog: [])
    let pierce = [CardFacet.ability: CardKeyword.pierce.title]
    #expect(index.includes(blaster, selection: pierce, extras: false, community: true))
    #expect(!index.includes(coat, selection: pierce, extras: false, community: true))
}

@Test func findsTheCoverOfAProduct() {
    func card(_ source: String) -> Card { Card(name: "x", category: .reference, sourceName: source) }
    let pack = card("cards-boardwars/Ally-and-Villain-Packs/Wave-3/Wookie Warriors/Wookie Warriors Pack.png")
    let box = card("cards-boardwars/Expansion-Boxes/Return-to-Hoth/Return to Hoth.png")
    let deckCard = card("cards-boardwars/Ally-and-Villain-Packs/Wave-3/Wookie Warriors/Command Cards/Roar.jpg")
    let covers = ProductArt.covers(in: [pack, box, deckCard])
    #expect(covers[ProductArt.key("Wookiee Warriors")] == pack.id)
    #expect(covers[ProductArt.key("Return to Hoth")] == box.id)
    #expect(covers.count == 2)
}

@Test func countsCopiesOfAProduct() throws {
    var db = Database()
    db.setCopies(2, of: "Core")
    #expect(db.copies(of: "Core") == 2 && db.owned == ["Core"])
    let saved = try JSONDecoder().decode(Database.self, from: JSONEncoder().encode(db))
    #expect(saved.copies(of: "Core") == 2)
    db.owned.remove("Core")
    db.owned.insert("Core")
    #expect(db.copies(of: "Core") == 1)
    db.setCopies(0, of: "Core")
    #expect(db.owned.isEmpty)
}

@Test func aBoxBringsItsPacks() {
    var db = Database()
    db.setCopies(1, of: "Core", including: ["Luke", "Vader"])
    #expect(db.owned == ["Core", "Luke", "Vader"])
    db.setCopies(2, of: "Luke")
    db.setCopies(2, of: "Core", including: ["Luke", "Vader"])
    #expect(db.copies(of: "Luke") == 3 && db.copies(of: "Vader") == 2)
    db.setCopies(0, of: "Core", including: ["Luke", "Vader"])
    #expect(db.copies(of: "Luke") == 1 && db.copies(of: "Vader") == 0)
}
