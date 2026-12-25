import Foundation
import Testing
@testable import IADBCore

@Test func campaignKeepsProgressAndRestsHeroes() throws {
    let card = UUID()
    var hero = Player(name: "Ana")
    hero.cards = [TableCard(cardID: card, state: .exhausted)]
    hero.wounds = 4
    var campaign = Campaign(name: "Test", players: [hero])
    #expect(campaign.players[0].wounds == 0)

    var session = campaign.session(mission: "First")
    #expect(session.campaign == campaign.id)
    #expect(session.players[0].cards[0].state == .ready)
    session.players[0].experience = 2
    session.players[0].strain = 3
    session.players.append(Player(name: "Leo"))
    campaign.record(session, winner: .empire, side: true, notes: "n")
    #expect(campaign.players.map(\.name) == ["Ana", "Leo"])
    #expect(campaign.players[0].experience == 2)
    #expect(campaign.players[0].strain == 0)
    #expect(campaign.missions.first?.winner == .empire)

    var db = Database(cards: [Card(id: card, name: "c", category: .item)])
    db.campaigns = [campaign]
    let read = try JSONDecoder().decode(Database.self, from: JSONEncoder().encode(db))
    #expect(read.campaigns == db.campaigns)
    db.removeCard(card)
    #expect(db.campaigns[0].players[0].cards.isEmpty)
}

@Test func oldLibrariesHaveNoCampaigns() throws {
    let read = try JSONDecoder().decode(Database.self, from: JSONEncoder().encode(Database()))
    #expect(read.campaigns.isEmpty)
}

@Test func editsMadeInTheCampaignDuringAMissionAreKept() {
    var campaign = Campaign(name: "Test", players: [Player(name: "Ana"), Player(name: "Leo")])
    var session = campaign.session(mission: "First")
    campaign.players[0].experience = 3
    campaign.players[0].cards = [TableCard(cardID: UUID())]
    campaign.imperial.influence = 2
    campaign.players.remove(at: 1)
    session.players[0].experience += 1
    session.players[0].cards = [TableCard(cardID: UUID())]
    campaign.record(session, winner: .rebels, side: false, notes: "")
    #expect(campaign.players.map(\.name) == ["Ana"])
    #expect(campaign.players[0].experience == 4)
    #expect(campaign.players[0].cards.count == 2)
    #expect(campaign.imperial.influence == 2)
}
