//
//  Compare.swift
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

import IADBCore
import SwiftUI

/// One attack and its odds, as it stood: what it takes to set it against another.
struct ComparedAttack {
    /// Attacker, weapon and defender, whichever were chosen.
    var cards: [UUID]
    var attack: [Die]
    var defense: [Die]
    /// Nil for a melee attack.
    var distance: Int?
    var odds: AttackOdds
}

/// Two attacks side by side. The better figure of the two stands out.
struct ComparisonView: View {
    let first: ComparedAttack
    /// The attack being set up now; nil while it has no dice.
    let second: ComparedAttack?

    @Environment(Store.self) private var store

    /// The colours that tell the two apart in the bars.
    private let colors: [Color] = [Color(red: 0.36, green: 0.66, blue: 0.95), Theme.accent]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 14) {
                column("Saved attack", first, against: second, color: colors[0])
                if let second {
                    column("Current attack", second, against: first, color: colors[1])
                } else {
                    Text("Add at least one attack die.").font(Theme.body).foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                }
            }
            if let second {
                Text("Chance of doing at least this damage").font(Theme.body)
                let highest = max(1, first.odds.damage.keys.max() ?? 1, second.odds.damage.keys.max() ?? 1)
                ForEach(1...highest, id: \.self) { amount in
                    HStack(spacing: 8) {
                        Text("\(amount) or more").font(Theme.body).frame(width: 70, alignment: .trailing)
                        VStack(spacing: 3) {
                            bar(first.odds.chance(ofDamage: amount), colors[0])
                            bar(second.odds.chance(ofDamage: amount), colors[1])
                        }
                    }
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    private func column(_ title: LocalizedStringKey, _ one: ComparedAttack, against other: ComparedAttack?,
                        color: Color) -> some View {
        VStack(spacing: 8) {
            HStack(spacing: 6) {
                Circle().fill(color).frame(width: 10, height: 10)
                Text(title).sectionTitle()
            }
            HStack(spacing: 6) {
                ForEach(Array(one.cards.enumerated()), id: \.offset) { entry in
                    if let image = store.image(for: entry.element) {
                        Image(nsImage: image).resizable().scaledToFit()
                            .clipShape(.rect(cornerRadius: 6))
                            .accessibilityLabel(Text(verbatim: shownName(store.card(entry.element)?.name ?? "")))
                    }
                }
            }
            .frame(height: 140)
            HStack(spacing: 4) {
                ForEach(Array(one.attack.enumerated()), id: \.offset) { CubeView(die: $0.element, size: 20) }
                Text(verbatim: "→").font(Theme.display(16))
                ForEach(Array(one.defense.enumerated()), id: \.offset) { CubeView(die: $0.element, size: 20) }
            }
            if let distance = one.distance {
                Text("Ranged, \(distance) spaces").font(Theme.caption)
            } else {
                Text("Melee").font(Theme.caption)
            }
            figure("Chance to hit", one.odds.hit, other?.odds.hit, percent)
            figure("Damage per attack, on average", one.odds.averageDamage, other?.odds.averageDamage, average)
            figure("Chance of keeping 1 surge", one.odds.chance(ofSurges: 1), other?.odds.chance(ofSurges: 1), percent)
        }
        .padding(10)
        .frame(maxWidth: .infinity)
        .background(.black.opacity(0.35), in: .rect(cornerRadius: 10))
    }

    private func figure(_ title: LocalizedStringKey, _ value: Double, _ other: Double?,
                        _ words: (Double) -> String) -> some View {
        // Figures that print the same are a tie.
        let better = other.map { value > $0 && words(value) != words($0) } ?? false
        return HStack {
            Text(title).font(Theme.caption)
            Spacer(minLength: 8)
            if better { Image(systemName: "arrowtriangle.up.fill").foregroundStyle(.green).accessibilityLabel("Better") }
            Text(verbatim: words(value)).font(Theme.display(22)).monospacedDigit()
                .foregroundStyle(better ? Theme.accent : .primary)
        }
    }

    private func bar(_ chance: Double, _ color: Color) -> some View {
        HStack(spacing: 8) {
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.08))
                    Capsule().fill(color).frame(width: max(8, proxy.size.width * chance)).opacity(chance > 0 ? 1 : 0)
                }
            }
            .frame(height: 9)
            Text(verbatim: percent(chance)).font(Theme.display(12)).frame(width: 44, alignment: .trailing)
        }
    }
}
