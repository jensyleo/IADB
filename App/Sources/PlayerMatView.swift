//
//  PlayerMatView.swift
//  IADB
//
//  Copyright (C) 2026 jensyleo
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

/// A hero's cards laid out on one of the user's player mats (the "mats" folder of the library).
struct PlayerMatView: View {
    @Binding var player: Player
    let sheet: Card?
    let mats: [URL]
    let look: (Card) -> Void
    let add: () -> Void

    @Environment(Store.self) private var store
    @AppStorage("playerMat") private var chosen = 0
    @AppStorage("showHeroPanel") private var showPanel = true
    @State private var image: NSImage?
    @State private var zoomed: UUID?

    private struct Zoomed: Identifiable { let id: UUID }

    /// Measured on the mat, in points of an image 1800 wide.
    private static let size = CGSize(width: 1800, height: 1138)
    private static let sheetPlace = CGRect(x: 28, y: 28, width: 584, height: 467)
    private static let conditionPlace = CGRect(x: 1586, y: 843, width: 182, height: 277)
    private static let healthPlace = CGRect(x: 1020, y: 24, width: 450, height: 90)
    private static let strainPlace = CGRect(x: 1020, y: 134, width: 270, height: 94)
    private static let cratesPlace = CGRect(x: 1536, y: 128, width: 238, height: 66)

    private static func places(_ slot: MatSlot) -> [CGRect] {
        func card(_ x: Double, _ y: Double) -> CGRect { CGRect(x: x, y: y, width: 183, height: 277) }
        return switch slot {
        case .heroClass: [card(32, 538), card(232, 538), card(434, 538), card(32, 840), card(232, 840), card(434, 840)]
        case .weapon: [card(655, 250), card(871, 250)]
        case .modification: [CGRect(x: 655, y: 547, width: 183, height: 575), CGRect(x: 871, y: 547, width: 183, height: 575)]
        case .equipment: [card(1104, 250), card(1104, 547), card(1345, 547)]
        case .armor: [card(1345, 250)]
        case .supply: [card(1586, 550)]
        case .reward: [card(1106, 845), card(1346, 845)]
        }
    }

    var body: some View {
        VStack(spacing: 6) {
            HStack {
                if mats.count > 1 {
                    Button("Change Mat", systemImage: "photo") { chosen = (chosen + 1) % mats.count }.buttonStyle(NeonButtonStyle())
                }
                Button("Add Card", systemImage: "plus", action: add).buttonStyle(NeonButtonStyle())
                Spacer()
                Button(showPanel ? "Enlarge Mat" : "Show Hero Panel",
                       systemImage: showPanel ? "arrow.up.left.and.arrow.down.right" : "sidebar.left") { showPanel.toggle() }
                    .buttonStyle(NeonButtonStyle())
            }
            GeometryReader { space in
                let scale = min(space.size.width / Self.size.width, space.size.height / Self.size.height)
                ZStack(alignment: .topLeading) {
                    if let image {
                        Image(nsImage: image).resizable().interpolation(.high)
                            .frame(width: Self.size.width * scale, height: Self.size.height * scale)
                            .accessibilityHidden(true)
                    }
                    contents(scale)
                }
                .frame(width: Self.size.width * scale, height: Self.size.height * scale, alignment: .topLeading)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .padding(10)
        .onChange(of: chosen, initial: true) {
            image = mats.isEmpty ? nil : NSImage(contentsOf: mats[chosen % mats.count])
        }
        .sheet(item: Binding(get: { zoomed.map(Zoomed.init) }, set: { zoomed = $0?.id })) { item in
            ZoomView(cards: $player.cards, tableCardID: item.id)
        }
    }

    @ViewBuilder private func contents(_ scale: Double) -> some View {
        let entries = store.entries
        let dice = store.cardDice
        let placed = player.cards.compactMap { item -> (item: TableCard, card: Card, slot: MatSlot)? in
            guard let card = store.card(item.cardID),
                  let slot = MatSlot.of(card.category, traits: card.catalogID.flatMap { entries[$0]?.traits } ?? [],
                                        attacks: dice[card.id]?.attack.isEmpty == false)
            else { return nil }
            return (item, card, slot)
        }
        if let sheet, let picture = store.image(for: sheet.id) {
            Button { look(sheet) } label: { Image(nsImage: picture).resizable().scaledToFit() }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(shownName(sheet.name)))
                .placed(Self.sheetPlace, scale)
        }
        ForEach(MatSlot.allCases, id: \.self) { slot in
            let here = placed.filter { $0.slot == slot }
            let places = Self.places(slot)
            ForEach(Array(here.enumerated()), id: \.element.item.id) { index, entry in
                // More cards than places stack on the last ones, a step lower.
                let step = Double(index / places.count) * 34
                table(entry.item, entry.card).placed(places[index % places.count].offsetBy(dx: 0, dy: step), scale)
            }
        }
        let conditions = store.db.cards.filter { $0.category == .condition }
        ForEach(Array(PlayerCondition.allCases.filter(player.conditions.contains).enumerated()), id: \.element) { index, condition in
            if let card = conditions.first(where: { $0.name.lowercased().hasPrefix(condition.rawValue) }),
               let picture = store.image(for: card.id) {
                Button { look(card) } label: { Image(nsImage: picture).resizable().scaledToFit() }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(condition.title))
                    .placed(Self.conditionPlace.offsetBy(dx: 0, dy: Double(index) * -34), scale)
            }
        }
        meter(player.wounds, of: player.limits.health, scale: scale, place: Self.healthPlace) { player.wounds = $0 }
        meter(player.strain, of: player.limits.endurance, scale: scale, place: Self.strainPlace) { player.strain = $0 }
        Text("\(player.credits) credits").font(Theme.display(max(9, 34 * scale))).placed(Self.cratesPlace, scale)
    }

    private func meter(_ value: Int, of limit: Int, scale: Double, place: CGRect, set: @escaping (Int) -> Void) -> some View {
        HStack(spacing: 18 * scale) {
            Button("Less", systemImage: "minus.circle.fill") { set(max(0, value - 1)) }.disabled(value <= 0)
            Text(verbatim: "\(value) / \(limit)").font(Theme.display(max(10, 46 * scale))).monospacedDigit()
            Button("More", systemImage: "plus.circle.fill") { set(min(limit, value + 1)) }.disabled(value >= limit)
        }
        .labelStyle(.iconOnly).buttonStyle(.plain).font(.system(size: max(10, 48 * scale)))
        .placed(place, scale)
    }

    private func table(_ item: TableCard, _ card: Card) -> some View {
        Button { zoomed = item.id } label: {
            Group {
                if let picture = store.image(for: card.id) {
                    Image(nsImage: picture).resizable().scaledToFit()
                } else {
                    Text(shownName(card.name)).font(Theme.caption).multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity, maxHeight: .infinity).background(.black.opacity(0.8))
                }
            }
            .saturation(item.state == .ready ? 1 : 0.2)
            .opacity(item.state == .discarded ? 0.35 : 1)
            .rotationEffect(.degrees(item.state == .exhausted ? 7 : 0))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(shownName(card.name)))
        .contextMenu {
            Button(item.state == .exhausted ? "Ready" : "Exhaust") { turn(item.id, item.state == .exhausted ? .ready : .exhausted) }
            Button("Discard") { turn(item.id, .discarded) }
            Button("Enlarge") { zoomed = item.id }
            Button("Remove from Player", role: .destructive) { player.cards.removeAll { $0.id == item.id } }
        }
    }

    private func turn(_ id: UUID, _ state: CardState) {
        guard let position = player.cards.firstIndex(where: { $0.id == id }) else { return }
        player.cards[position].turn(state, round: store.db.session.round)
    }
}

private extension View {
    func placed(_ place: CGRect, _ scale: Double) -> some View {
        frame(width: place.width * scale, height: place.height * scale)
            .offset(x: place.minX * scale, y: place.minY * scale)
    }
}
