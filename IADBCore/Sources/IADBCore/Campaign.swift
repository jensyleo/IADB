//  SPDX-License-Identifier: GPL-3.0-or-later
//  Copyright (C) 2026 Jensy Leonardo Martínez Cruz

import Foundation

/// What is kept between one mission and the next, like the paper campaign log.
public struct Campaign: Codable, Identifiable, Hashable {
    public enum Winner: String, Codable, CaseIterable, Sendable {
        case rebels, empire
    }

    public struct Mission: Codable, Identifiable, Hashable {
        public var id = UUID()
        public var name: String
        public var card: UUID?
        public var side = false
        public var winner = Winner.rebels
        public var notes = ""
        public var date = Date.now

        public init(name: String, card: UUID? = nil, side: Bool = false, winner: Winner = .rebels, notes: String = "", date: Date = .now) {
            self.name = name
            self.card = card
            self.side = side
            self.winner = winner
            self.notes = notes
            self.date = date
        }
    }

    public struct Start: Codable, Hashable {
        public var players: [Player]
        public var imperial: ImperialSide
    }

    public var id = UUID()
    public var name: String
    public var players: [Player] = []
    public var imperial = ImperialSide()
    public var missions: [Mission] = []

    public init(name: String, players: [Player] = [], imperial: ImperialSide = ImperialSide()) {
        self.name = name
        self.players = players.map { $0.rested() }
        self.imperial = imperial
    }

    /// The table set for a mission: everybody fresh, with what they have earned.
    public func session(mission: String, card: UUID? = nil) -> Session {
        var session = Session(mission: mission, players: players.map { $0.rested() })
        session.missionCard = card
        session.imperial = imperial.rested()
        session.campaign = id
        session.campaignStart = Start(players: session.players, imperial: session.imperial)
        return session
    }

    /// Writes down how a mission went and adds what changed at the table to the campaign,
    /// so that what was edited in the campaign meanwhile is kept.
    public mutating func record(_ session: Session, winner: Winner, side: Bool, notes: String, date: Date = .now) {
        let start = session.campaignStart
        for player in session.players {
            let before = start?.players.first { $0.id == player.id }
            if let index = players.firstIndex(where: { $0.id == player.id }) {
                var merged = player.rested()
                if let before {
                    let kept = players[index]
                    merged.experience = max(0, kept.experience + player.experience - before.experience)
                    merged.credits = max(0, kept.credits + player.credits - before.credits)
                    merged.cards = Self.merge(kept.cards, before: before.cards, after: merged.cards)
                }
                players[index] = merged
            } else if before == nil {
                // A hero that was there at the start and is gone was removed in the campaign.
                players.append(player.rested())
            }
        }
        var side_ = session.imperial.rested()
        if let before = start?.imperial {
            side_.experience = max(0, imperial.experience + side_.experience - before.experience)
            side_.influence = max(0, imperial.influence + side_.influence - before.influence)
            side_.cards = Self.merge(imperial.cards, before: before.cards, after: side_.cards)
        }
        imperial = side_
        missions.append(Mission(name: session.mission, card: session.missionCard, side: side, winner: winner, notes: notes, date: date))
    }

    private static func merge(_ kept: [TableCard], before: [TableCard], after: [TableCard]) -> [TableCard] {
        let dropped = Set(before.map(\.id)).subtracting(after.map(\.id))
        let added = after.filter { card in !before.contains { $0.id == card.id } && !kept.contains { $0.id == card.id } }
        return kept.filter { !dropped.contains($0.id) } + added
    }
}

extension ImperialSide {
    /// The same side with every card ready.
    public func rested() -> ImperialSide {
        var side = self
        side.cards = side.cards.map { TableCard(id: $0.id, cardID: $0.cardID) }
        return side
    }
}
