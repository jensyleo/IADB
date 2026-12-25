//
//  SessionLog.swift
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

/// One thing that happened at the table.
public struct LogLine: Codable, Hashable, Identifiable {
    public var id = UUID()
    public var date = Date()
    public var round: Int
    /// What it is about, so that repeated clicks on one counter stay one line.
    public var key: String
    public var text: String
}

extension Session {
    static let logLimit = 300

    /// Writes down what changed since `previous`.
    public mutating func record(since previous: Session, at date: Date = Date()) {
        // An empty log where there was one means a new game, unless it was only cleared.
        if log.isEmpty && !previous.log.isEmpty {
            var cleared = previous
            cleared.log = []
            if cleared != self { write("new", String(localized: "New game"), at: date) }
            return
        }
        if round != previous.round { write("round", String(localized: "Round \(round)"), at: date) }
        if threat != previous.threat { write("threat", String(localized: "Threat: \(threat)"), at: date) }
        compare(previous.players, players, at: date) { old, new in
            var lines: [(String, String)] = []
            if new.wounds != old.wounds {
                lines.append(("damage", String(localized: "\(new.name): damage \(new.wounds) of \(new.limits.health)")))
            }
            if new.strain != old.strain {
                lines.append(("strain", String(localized: "\(new.name): strain \(new.strain) of \(new.limits.endurance)")))
            }
            if new.isWounded != old.isWounded {
                lines.append(("wounded", new.isWounded ? String(localized: "\(new.name) is wounded")
                                                       : String(localized: "\(new.name) is no longer wounded")))
            }
            return lines + Self.shared(old, new, name: new.name, acted: new.activated && !old.activated)
        }
        for (kind, old, new) in [("ally", previous.allies, allies), ("enemy", previous.enemies, enemies)] {
            compare(old, new, at: date) { old, new in
                var lines: [(String, String)] = []
                if new.health != old.health {
                    lines.append((kind + "health", String(localized: "\(new.name): health \(new.health)")))
                }
                return lines + Self.shared(old, new, name: new.name, acted: new.activated && !old.activated)
            }
        }
        for objective in objectives where objective.done && previous.objectives.contains(where: { $0.id == objective.id && !$0.done }) {
            write("objective-\(objective.id)", String(localized: "Objective done: \(objective.text)"), at: date)
        }
    }

    private static func shared<Figure: TokenHolder>(_ old: Figure, _ new: Figure, name: String, acted: Bool) -> [(String, String)] {
        var lines: [(String, String)] = []
        for condition in new.conditions where !old.conditions.contains(condition) {
            lines.append(("+\(condition.rawValue)", String(localized: "\(name) gains \(condition.title)")))
        }
        for condition in old.conditions where !new.conditions.contains(condition) {
            lines.append(("-\(condition.rawValue)", String(localized: "\(name) loses \(condition.title)")))
        }
        if acted { lines.append(("acted", String(localized: "\(name) has activated"))) }
        return lines
    }

    private mutating func compare<Figure: Identifiable & Named>(_ old: [Figure], _ new: [Figure], at date: Date,
                                                                changes: (Figure, Figure) -> [(String, String)])
        where Figure.ID == UUID {
        for figure in new {
            guard let before = old.first(where: { $0.id == figure.id }) else {
                write("join-\(figure.id)", String(localized: "\(figure.name) joins the table"), at: date)
                continue
            }
            for (kind, text) in changes(before, figure) { write("\(kind)-\(figure.id)", text, at: date) }
        }
        for figure in old where !new.contains(where: { $0.id == figure.id }) {
            write("leave-\(figure.id)", String(localized: "\(figure.name) leaves the table"), at: date)
        }
    }

    private mutating func write(_ key: String, _ text: String, at date: Date) {
        if let last = log.last, last.key == key, last.round == round, date.timeIntervalSince(last.date) < 10 {
            log[log.count - 1].text = text
        } else {
            log.append(LogLine(date: date, round: round, key: key, text: text))
            if log.count > Self.logLimit { log.removeFirst(log.count - Self.logLimit) }
        }
    }
}

protocol Named { var name: String { get } }
extension Player: Named {}
extension Enemy: Named {}
