//
//  TableParts.swift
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

import IADBCore
import SwiftUI

/// The cards in front of one side, with what can be done to each.
struct TableCardGrid: View {
    @Binding var cards: [TableCard]
    /// Cards that already have their own place on screen.
    var hidden: Set<UUID> = []
    let add: () -> Void

    @Environment(Store.self) private var store
    @State private var zoomed: UUID?
    @State private var category: CardCategory?

    private struct Zoomed: Identifiable { let id: UUID }

    var body: some View {
        let shownCards = cards.compactMap { item in store.card(item.cardID).map { (item: item, card: $0) } }
            .filter { !hidden.contains($0.card.id) }
        let categories = CardCategory.allCases.filter(shownCards.map(\.card.category).contains)
        let shown = category.flatMap { categories.contains($0) ? $0 : nil }
        VStack(spacing: 0) {
            ScrollView(.horizontal) {
                HStack(spacing: 4) {
                    Button("All") { category = nil }.buttonStyle(NeonButtonStyle(selected: shown == nil))
                    ForEach(categories) { item in
                        Button(item.title) { category = item }.buttonStyle(NeonButtonStyle(selected: shown == item))
                    }
                }
                .padding([.horizontal, .top], 14)
            }
            .scrollIndicators(.never)
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 128), spacing: 12)], spacing: 12) {
                    ForEach(shownCards.filter { shown == nil || $0.card.category == shown }, id: \.item.id) { entry in
                        Button { zoomed = entry.item.id } label: {
                            CardThumbnail(card: entry.card, state: entry.item.state).frame(height: 230)
                        }
                        .buttonStyle(.plain)
                        // Dragged onto another card, it takes its place.
                        .draggable(entry.item.id.uuidString)
                        .dropDestination(for: String.self) { dropped, _ in
                            guard let from = cards.firstIndex(where: { $0.id.uuidString == dropped.first }),
                                  let to = cards.firstIndex(where: { $0.id == entry.item.id }), from != to else { return false }
                            cards.move(fromOffsets: [from], toOffset: to > from ? to + 1 : to)
                            return true
                        }
                        .contextMenu {
                            Button(entry.item.state == .exhausted ? "Ready" : "Exhaust") {
                                set(entry.item.state == .exhausted ? .ready : .exhausted, card: entry.item.id)
                            }
                            Button("Discard") { set(.discarded, card: entry.item.id) }
                            Button("Enlarge") { zoomed = entry.item.id }
                            Button("Remove from Player", role: .destructive) { cards.removeAll { $0.id == entry.item.id } }
                        }
                    }
                    Button(action: add) {
                        Label("Add Card", systemImage: "plus")
                            .frame(maxWidth: .infinity, minHeight: 230)
                            .overlay(RoundedRectangle(cornerRadius: 8).stroke(Theme.line, style: StrokeStyle(dash: [6])))
                            .contentShape(.rect)
                    }
                    .buttonStyle(.plain)
                }
                .padding(14)
            }
        }
        .sheet(item: Binding(get: { zoomed.map(Zoomed.init) }, set: { zoomed = $0?.id })) { item in
            ZoomView(cards: $cards, tableCardID: item.id)
        }
    }

    private func set(_ state: CardState, card: UUID) {
        guard let position = cards.firstIndex(where: { $0.id == card }) else { return }
        cards[position].state = state
        cards[position].history.append(HistoryEntry(round: store.db.session.round, state: state))
    }
}

/// A figure on the table with its deployment card and remaining health.
struct FigureRow: View {
    @Binding var figure: Enemy
    var cardWidth: CGFloat = 52
    var color = Theme.danger
    let look: (Card) -> Void
    let remove: () -> Void

    @Environment(Store.self) private var store

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top) {
                if let id = figure.cardID, let card = store.card(id), let image = store.image(for: id) {
                    Button { look(card) } label: {
                        Image(nsImage: image).resizable().scaledToFit().frame(width: cardWidth)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(shownName(card.name)))
                }
                VStack(alignment: .leading, spacing: 6) {
                    Text(shownName(figure.name)).bold()
                    Button(figure.activated ? "Activated" : "Activate") { figure.activated.toggle() }
                        .buttonStyle(NeonButtonStyle(selected: figure.activated, plate: true))
                }
                Spacer()
                Button("Remove", systemImage: "xmark", action: remove).labelStyle(.iconOnly).buttonStyle(.borderless)
            }
            Counter(title: "Health", value: $figure.health, plate: true)
            // The tokens shrink with the panel; a row wider than it would be cut at both ends.
            ViewThatFits(in: .horizontal) {
                ForEach([36, 31, 27, 23] as [CGFloat], id: \.self) { size in
                    TokenBar(figure: $figure, size: size, look: look)
                }
            }
        }
        .environment(\.font, Theme.plateText(12.5))
        .padding(8)
        .background(color.opacity(figure.health == 0 ? 0.3 : 0.1))
        .overlay(alignment: .leading) { color.frame(width: 3) }
        .opacity(figure.activated ? 0.6 : 1)
    }
}

struct Counter: View {
    let title: LocalizedStringKey
    @Binding var value: Int
    var step = 1
    var minimum = 0
    /// Little room: the parts sit close and a long title shrinks.
    var tight = false
    /// On a figure card, lettered as the card is.
    var plate = false

    var body: some View {
        HStack(spacing: tight ? 3 : nil) {
            Text(title).lineLimit(1).minimumScaleFactor(tight ? 0.6 : 1)
                .fixedSize(horizontal: !tight, vertical: true)
            Spacer(minLength: tight ? 2 : 8)
            Button("Decrease", systemImage: "minus") { value = max(minimum, value - step) }
                .labelStyle(.iconOnly).buttonStyle(NeonButtonStyle(plate: plate)).accessibilityHint(Text(title))
                .disabled(value <= minimum)
            Text("\(value)").font(plate ? Theme.plateText(15, bold: true).monospacedDigit() : Theme.number.bold().monospacedDigit()).frame(minWidth: tight ? 24 : 36)
            Button("Increase", systemImage: "plus") { value += step }
                .labelStyle(.iconOnly).buttonStyle(NeonButtonStyle(plate: plate)).accessibilityHint(Text(title))
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

struct ZoomView: View {
    @Binding var cards: [TableCard]
    let tableCardID: UUID

    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var showBack = false

    var body: some View {
        if let index = cards.firstIndex(where: { $0.id == tableCardID }), let card = store.card(cards[index].cardID) {
            let item = cards[index]
            VStack(spacing: 12) {
                CardThumbnail(card: card, showBack: showBack, large: true).frame(width: 420, height: 580)
                HStack {
                    ForEach(CardState.allCases, id: \.self) { state in
                        Button(state.title) { set(state, at: index) }.disabled(item.state == state)
                    }
                    if card.backID != nil {
                        Button("Flip") { showBack.toggle() }
                    }
                }
                if let last = item.history.last {
                    Text("Round \(last.round): \(last.state.title)").font(Theme.caption).foregroundStyle(.secondary)
                }
                HStack {
                    Button("Remove from Player", role: .destructive) {
                        dismiss()
                        cards.removeAll { $0.id == tableCardID }
                    }
                    Spacer()
                    Button("Done") { dismiss() }.keyboardShortcut(.defaultAction)
                        .closesOnEscape { dismiss() }
                }
            }
            .padding()
            .frame(width: 460)
        }
    }

    private func set(_ state: CardState, at index: Int) {
        cards[index].state = state
        cards[index].history.append(HistoryEntry(round: store.db.session.round, state: state))
    }
}
