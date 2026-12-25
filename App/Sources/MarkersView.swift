//
//  MarkersView.swift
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

/// The condition and power tokens. The rules of each condition are read on its own card.
struct MarkersView: View {
    @Environment(Store.self) private var store
    @State private var looking: Card?

    var body: some View {
        let conditions = store.db.cards.filter { $0.category == .condition }
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Conditions").sectionTitle()
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 190), spacing: 14, alignment: .top)], spacing: 14) {
                    ForEach(PlayerCondition.allCases) { condition in
                        let card = conditions.first { $0.name.lowercased().hasPrefix(condition.rawValue) }
                        VStack(spacing: 10) {
                            TokenImage(name: condition.rawValue, symbol: condition.symbol, color: condition.color, size: 140)
                                .accessibilityHidden(true)
                            Text(condition.title).font(Theme.display(19))
                            if let card {
                                Button { looking = card } label: { CardThumbnail(card: card).frame(height: 250) }
                                    .buttonStyle(.plain)
                            }
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity)
                        .background(.black.opacity(0.35), in: .rect(cornerRadius: 10))
                    }
                }
                Text("Power tokens").sectionTitle()
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 190), spacing: 14, alignment: .top)], spacing: 14) {
                    ForEach(PowerToken.allCases) { token in
                        VStack(spacing: 10) {
                            TokenImage(name: "power-\(token.rawValue)", symbol: token.symbol, color: .gray, size: 140)
                                .accessibilityHidden(true)
                            Text(token.title).font(Theme.display(19))
                            Text(use(token)).font(Theme.body).foregroundStyle(.secondary)
                                .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity)
                        .background(.black.opacity(0.35), in: .rect(cornerRadius: 10))
                    }
                }
                Text("A figure can hold up to \(PowerToken.limit) power tokens and spend one in each attack. Settings has a house rule to lift the limit.").font(Theme.caption).foregroundStyle(.secondary)
                Text("Hero Tokens").sectionTitle()
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 190), spacing: 14, alignment: .top)], spacing: 14) {
                    ForEach(HeroToken.allCases, id: \.self) { token in
                        VStack(spacing: 10) {
                            if let image = store.component(token.rawValue) {
                                Image(nsImage: image).resizable().interpolation(.high).scaledToFit().frame(width: 130, height: 130)
                                    .clipShape(.rect(cornerRadius: 14))
                                    .shadow(color: .black.opacity(0.7), radius: 5, x: 3, y: 5)
                                    .accessibilityHidden(true)
                            }
                            Text(token.title).font(Theme.display(19))
                            Text(use(token)).font(Theme.body).foregroundStyle(.secondary)
                                .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity)
                        .background(.black.opacity(0.35), in: .rect(cornerRadius: 10))
                    }
                }
                Text("Terrain").sectionTitle()
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 250), spacing: 14, alignment: .top)], spacing: 14) {
                    ForEach(Terrain.allCases, id: \.self) { terrain in
                        VStack(spacing: 10) {
                            Line()
                                .stroke(terrain.color, style: StrokeStyle(lineWidth: 7, dash: terrain == .impassable ? [18, 10] : []))
                                .frame(height: 8)
                                .background { Color.white.opacity(terrain == .wall ? 0.6 : 0).frame(height: 14) }
                                .accessibilityHidden(true)
                            Text(terrain.title).font(Theme.display(19))
                            Text(terrain.rule).font(Theme.body).foregroundStyle(.secondary)
                                .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(12)
                        .frame(maxWidth: .infinity)
                        .background(.black.opacity(0.35), in: .rect(cornerRadius: 10))
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
        }
        .sheet(item: $looking) { LookView(card: $0) }
    }

    private func use(_ token: HeroToken) -> LocalizedStringKey {
        switch token {
        case .rubble: "Drokkatta's. The space counts as difficult terrain. 22 in the box."
        case .energyShield: "Saska Teft's. The space blocks line of sight, but not movement. 12 in the box."
        }
    }

    private func use(_ token: PowerToken) -> LocalizedStringKey {
        switch token {
        case .damage: "Spend it while attacking: +1 damage."
        case .surge: "Spend it while attacking: +1 surge."
        case .block: "Spend it while defending: +1 block."
        case .evade: "Spend it while defending: +1 evade."
        }
    }
}

/// The borders drawn on the map tiles and what each one stops.
private enum Terrain: CaseIterable {
    case blocking, difficult, impassable, wall

    var color: Color {
        switch self {
        case .blocking, .impassable: .red
        case .difficult: .blue
        case .wall: .black
        }
    }

    var title: LocalizedStringKey {
        switch self {
        case .blocking: "Blocking terrain"
        case .difficult: "Difficult terrain"
        case .impassable: "Impassable terrain"
        case .wall: "Wall"
        }
    }

    var rule: LocalizedStringKey {
        switch self {
        case .blocking: "Solid red line. Figures cannot enter these spaces and nobody sees through them."
        case .difficult: "Blue line. Entering one of these spaces costs 1 extra movement point."
        case .impassable: "Dashed red line. Figures cannot move across it, but can see and attack across it."
        case .wall: "Black line. It stops both movement and line of sight."
        }
    }
}

private struct Line: Shape {
    func path(in rect: CGRect) -> Path {
        Path { $0.move(to: CGPoint(x: rect.minX, y: rect.midY)); $0.addLine(to: CGPoint(x: rect.maxX, y: rect.midY)) }
    }
}
