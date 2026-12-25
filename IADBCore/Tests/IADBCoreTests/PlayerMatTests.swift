import Foundation
import Testing
@testable import IADBCore

@Test func keepsTheMissionCardOfAGame() throws {
    var session = Session()
    session.missionCard = UUID()
    let read = try JSONDecoder().decode(Session.self, from: JSONEncoder().encode(session))
    #expect(read.missionCard == session.missionCard)
}

@Test func placesEachCardOnTheMat() {
    #expect(MatSlot.of(.item, traits: ["Blaster", "Rifle"], attacks: true) == .weapon)
    #expect(MatSlot.of(.item, traits: ["Modification", "Energy"], attacks: true) == .modification)
    #expect(MatSlot.of(.reward, traits: ["Armor"], attacks: false) == .reward)
    #expect(MatSlot.of(.item, traits: ["Armor", "Light"], attacks: false) == .armor)
    #expect(MatSlot.of(.equipment, traits: ["Consumable", "Medical"], attacks: false) == .supply)
    #expect(MatSlot.of(.item, traits: ["Accessory"], attacks: false) == .equipment)
    #expect(MatSlot.of(.item, traits: ["Blade", "Energy"], attacks: false) == .weapon)
    #expect(MatSlot.of(.heroClass, traits: ["Blaster", "Heavy"], attacks: true) == .weapon)
    #expect(MatSlot.of(.heroClass, traits: [], attacks: false) == .heroClass)
    #expect(MatSlot.of(.hero, traits: [], attacks: false) == nil)
}
