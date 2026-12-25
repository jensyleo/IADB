import Foundation
import Testing
@testable import IADBCore

struct DiceTests {
    private func close(_ a: Double, _ b: Double) -> Bool { abs(a - b) < 1e-9 }

    @Test func everyDieHasSixFaces() {
        #expect(Die.allCases.allSatisfy { $0.faces.count == 6 })
        #expect(close(Die.roll([.red, .blue, .white]).values.reduce(0, +), 1))
    }

    @Test func heroTokensStayWithinTheBox() {
        var player = Player(name: "Drokkatta")
        player.hero = "Drokkatta"
        player.special = 30
        #expect(player.heroToken == .rubble && player.special == 22)
        player.hero = "Diala Passil"
        #expect(player.heroToken == nil)
    }

    @Test func cardDiceAreReadFromTheLibraryFile() throws {
        let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        let card = UUID()
        try Data(#"{"\#(card.uuidString)": {"attack": ["red", "yellow"], "defense": ["black"], "melee": true}}"#.utf8).write(to: url)
        #expect(CardDice.read(url) == [card: CardDice(attack: [.red, .yellow], defense: [.black], melee: true)])
        #expect(CardDice.read(url.appendingPathExtension("missing")).isEmpty)
    }

    @Test func attributeWeaponsRollTheHerosDice() {
        var hero = HeroDice()
        hero.insight = [.blue, .yellow]
        let saber = CardDice(melee: true, trial: .insight)
        #expect(saber.attack(by: hero) == [.blue, .yellow])
        #expect(saber.attack(by: nil).isEmpty)
        #expect(CardDice(attack: [.red]).attack(by: hero) == [.red])
    }

    @Test func oneRollIsResolved() {
        let roll = DiceFace(damage: 3, surge: 2, accuracy: 4)
        let hit = AttackOutcome(attack: roll, defense: DiceFace(block: 2, evade: 1), distance: 4, surgeDamage: 2)
        #expect(hit.hits && hit.damage == 3 && hit.surge == 0)
        #expect(!AttackOutcome(attack: roll, defense: DiceFace(), distance: 5).hits)
        #expect(!AttackOutcome(attack: roll, defense: DiceFace(dodge: true)).hits)
    }

    @Test func singleDieOdds() {
        let red = AttackOdds(attack: [.red], defense: [])
        #expect(close(red.averageDamage, 13.0 / 6))
        #expect(close(red.chance(ofDamage: 3), 2.0 / 6))
        #expect(close(AttackOdds(attack: [.yellow], defense: []).chance(ofSurges: 1), 4.0 / 6))
    }

    @Test func rangeDodgeEvadeAndPierce() {
        // Blue reaches 3 with four of its six faces.
        #expect(close(AttackOdds(attack: [.blue], defense: [], distance: 3).hit, 4.0 / 6))
        #expect(close(AttackOdds(attack: [.red], defense: [.white]).hit, 5.0 / 6))
        #expect(close(AttackOdds(attack: [.red], defense: [.black], pierce: 3).averageDamage, 13.0 / 6))
        // The only surge of the red die is lost to the black die's evade.
        #expect(close(AttackOdds(attack: [.red], defense: [.black]).chance(ofSurges: 1), 5.0 / 36))
    }
}

@Test func cardEffectsChangeTheOutcome() {
    let effects = [CardEffect(side: .defense, kind: .fixed, name: "Printed", block: 1),
                   CardEffect(side: .defense, kind: .fixed, name: "Cunning", perEvade: 1),
                   CardEffect(side: .defense, kind: .fixed, name: "Plating", block: 1, minDistance: 4),
                   CardEffect(side: .attack, kind: .fixed, name: "Sight", accuracy: 2)]
    let near = CombatModifiers(effects, distance: 3)
    #expect(near.block == 1 && near.blockPerEvade == 1 && near.accuracy == 2)
    #expect(CombatModifiers(effects, distance: 4).block == 2)
    // 4 damage against 1 rolled evade: 1 printed block plus 1 for the evade.
    let outcome = AttackOutcome(attack: DiceFace(damage: 4, surge: 2, accuracy: 1), defense: DiceFace(evade: 1),
                                distance: 3, modifiers: near)
    #expect(outcome.hits && outcome.damage == 2 && outcome.surge == 1)
}

@Test func cancellingADodgeAndRemovingADie() {
    let cancel = CombatModifiers([CardEffect(side: .attack, kind: .optional, name: "Bullseye", dodge: -1,
                                             removeDefense: 1)], distance: nil)
    #expect(AttackOutcome(attack: DiceFace(damage: 1), defense: DiceFace(dodge: true), modifiers: cancel).hits)
    #expect(cancel.defense([.white, .black]) == [.white])
    #expect(cancel.defense([]).isEmpty)
}

@Test func anEntryMayLeaveOutWhatItsCardLacks() throws {
    let entry = try JSONDecoder().decode(CardDice.self, from: Data(#"{"effects": []}"#.utf8))
    #expect(entry.attack.isEmpty && entry.defense.isEmpty && !entry.melee)
}

@Test func surgesGoWhereTheyDoMost() {
    let abilities = [SurgeAbility(damage: 1), SurgeAbility(accuracy: 2), SurgeAbility(pierce: 2),
                     SurgeAbility(en: "Stun", es: "Aturdir")]
    let roll = DiceFace(damage: 2, surge: 2, accuracy: 2)
    // Out of range: one surge buys the reach, the other goes through the block.
    let far = AttackOutcome(attack: roll, defense: DiceFace(block: 2), distance: 4, abilities: abilities)
    #expect(far.hits && far.damage == 2 && far.spent == [1, 2] && far.surge == 0)
    // With nothing to block, the spare surge brings the condition.
    let near = AttackOutcome(attack: roll, defense: DiceFace(), distance: 2, abilities: abilities)
    #expect(near.damage == 3 && near.spent == [0, 3])
    // A miss spends nothing, and an evade takes a surge away.
    let miss = AttackOutcome(attack: roll, defense: DiceFace(), distance: 9, abilities: abilities)
    #expect(!miss.hits && miss.spent.isEmpty)
    let dear = AttackOutcome(attack: roll, defense: DiceFace(evade: 1), abilities: [SurgeAbility(cost: 2, damage: 3)])
    #expect(dear.available == 1 && dear.spent.isEmpty && dear.damage == 2)
}

@Test func aSurgeCanTakeAwayADodge() {
    let attack = DiceFace(damage: 2, surge: 1), dodged = DiceFace(dodge: true)
    let outcome = AttackOutcome(attack: attack, defense: dodged, abilities: [SurgeAbility(dodge: -1)])
    #expect(outcome.hits && outcome.damage == 2 && outcome.spent == [0] && outcome.surge == 0)
    #expect(!AttackOutcome(attack: attack, defense: dodged, abilities: [SurgeAbility(damage: 1)]).hits)
}

@Test func rerollsHelpWhoeverHasThem() {
    let plain = AttackOdds(attack: [.blue, .green], defense: [.black])
    let none = AttackOdds(attack: [.blue, .green], defense: [.black], attackRerolls: 0, defenseRerolls: 0)
    let attacker = AttackOdds(attack: [.blue, .green], defense: [.black], attackRerolls: 1, defenseRerolls: 0)
    let defender = AttackOdds(attack: [.blue, .green], defense: [.black], attackRerolls: 0, defenseRerolls: 1)
    #expect(abs(none.averageDamage - plain.averageDamage) < 1e-9)
    #expect(attacker.averageDamage > plain.averageDamage && defender.averageDamage < plain.averageDamage)
    #expect(abs(attacker.damage.values.reduce(0, +) - 1) < 1e-9)
    #expect(abs(defender.damage.values.reduce(0, +) - 1) < 1e-9)
}

@Test func oneRerollOfOneDieIsExact() {
    // One red die against nothing: keep 3 or 2, reroll the 1.
    let odds = AttackOdds(attack: [.red], defense: [], attackRerolls: 1, defenseRerolls: 0)
    let faces = Die.red.faces.map { Double($0.damage) }
    let mean = faces.reduce(0, +) / 6
    let expected = faces.reduce(0) { $0 + max($1, mean) } / 6
    #expect(abs(odds.averageDamage - expected) < 1e-9)
}

@Test func theDefenderTurnsResultsOnlyToTheirAdvantage() {
    var agile = CombatModifiers()
    agile.blockToEvade = 1
    let abilities = [SurgeAbility(damage: 3)]
    // Turning the block into an evade takes the surge that would have bought three damage.
    let better = AttackOutcome(attack: DiceFace(damage: 2, surge: 1), defense: DiceFace(block: 1), modifiers: agile,
                               abilities: abilities)
    #expect(better.damage == 2)
    // With no surge to take away, the block stays a block.
    #expect(AttackOutcome(attack: DiceFace(damage: 2), defense: DiceFace(block: 1), modifiers: agile).damage == 1)
    var coat = CombatModifiers()
    coat.evadeToBlock = 9
    #expect(AttackOutcome(attack: DiceFace(damage: 3), defense: DiceFace(evade: 2), modifiers: coat).damage == 1)
}

@Test func cardsAddRerollsToTheirOwnSide() {
    let cards = [CardEffect(side: .attack, kind: .fixed, name: "a", reroll: 1),
                 CardEffect(side: .defense, kind: .fixed, name: "d", reroll: 1)]
    let modifiers = CombatModifiers(cards, distance: nil)
    #expect(modifiers.attackRerolls == 1 && modifiers.defenseRerolls == 1)
}

@Test func aRolledAttackLeavesItsMarkOnBothFigures() {
    let abilities = [SurgeAbility(en: "Stun"), SurgeAbility(en: "Recover 2 damage")]
    let outcome = AttackOutcome(attack: DiceFace(damage: 3, surge: 3), defense: DiceFace(block: 1), abilities: abilities)
    let aftermath = AttackAftermath(outcome, abilities: abilities, hero: true)
    #expect(aftermath.damage == 2 && aftermath.inflicted == [.stunned] && aftermath.healed == 2 && aftermath.rested == 1)

    var session = Session()
    var player = Player(name: "p", wounds: 3, strain: 2)
    player.attributes.health = 10
    player.attributes.endurance = 4
    let enemy = Enemy(name: "e", health: 5)
    session.players = [player]
    session.enemies = [enemy]
    session.apply(aftermath, attacker: player.id.uuidString, defender: enemy.id.uuidString + "card") { _ in 5 }
    #expect(session.enemies[0].health == 3 && session.enemies[0].conditions == [.stunned])
    #expect(session.players[0].wounds == 1 && session.players[0].strain == 1)
    session.apply(aftermath, attacker: enemy.id.uuidString, defender: player.id.uuidString) { _ in 5 }
    #expect(session.players[0].wounds == 3 && session.players[0].conditions == [.stunned] && session.enemies[0].health == 5)
}

@Test func noHarmfulConditionWithoutDamage() {
    let abilities = [SurgeAbility(en: "Bleed")]
    let outcome = AttackOutcome(attack: DiceFace(damage: 1, surge: 1), defense: DiceFace(block: 3), abilities: abilities)
    #expect(AttackAftermath(outcome, abilities: abilities, hero: false).inflicted.isEmpty)
}

@Test func armorThatIgnoresPierce() {
    var armor = CombatModifiers()
    armor.noPierce = true
    let abilities = [SurgeAbility(pierce: 3)]
    let outcome = AttackOutcome(attack: DiceFace(damage: 3, surge: 1), defense: DiceFace(block: 2), pierce: 1,
                                modifiers: armor, abilities: abilities)
    #expect(outcome.damage == 1)
}

@Test func someCardsAreOnlyForSomeFigures() {
    var card = CardEffect(side: .attack, kind: .optional, name: "c")
    #expect(card.allows(name: "Anyone", traits: []))
    card.only = ["Hunter", "Han Solo"]
    #expect(card.allows(name: "Boba Fett", traits: ["Hunter"]) && card.allows(name: "Han Solo", traits: []))
    #expect(!card.allows(name: "Stormtrooper", traits: ["Trooper"]))
}

@Test func bleedingWoundingAndExhausting() {
    let miss = AttackOutcome(attack: DiceFace(), defense: DiceFace(dodge: true))
    var player = Player(name: "p", wounds: 4, strain: 3)
    player.attributes.health = 5
    player.attributes.endurance = 4
    let card = TableCard(cardID: UUID())
    player.cards = [card]
    var session = Session()
    session.players = [player]

    let bleeding = AttackAftermath(miss, abilities: [], hero: true, bleeding: true)
    session.apply(bleeding, attacker: player.id.uuidString, defender: nil) { _ in 0 }
    #expect(session.players[0].strain == 4 && !session.players[0].isWounded)
    // With no room for more strain it is damage, and that damage wounds the hero.
    session.apply(bleeding, attacker: player.id.uuidString, defender: nil) { _ in 0 }
    #expect(session.players[0].isWounded && session.players[0].wounds == 0)

    session.exhaust([(card.id.uuidString + "#0", card.cardID), (card.id.uuidString + "#1", card.cardID)], by: [])
    #expect(session.players[0].cards[0].state == .exhausted && session.players[0].cards[0].history.count == 1)
}
