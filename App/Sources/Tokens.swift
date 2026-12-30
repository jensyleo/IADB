//
//  Tokens.swift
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

/// The eight-sided outline of a condition token.
private struct Octagon: InsettableShape {
    var inset: CGFloat = 0

    func path(in rect: CGRect) -> Path {
        let r = rect.insetBy(dx: inset, dy: inset)
        let (x, y) = (r.width * 0.29, r.height * 0.29)
        var path = Path()
        path.addLines([CGPoint(x: r.minX + x, y: r.minY), CGPoint(x: r.maxX - x, y: r.minY),
                       CGPoint(x: r.maxX, y: r.minY + y), CGPoint(x: r.maxX, y: r.maxY - y),
                       CGPoint(x: r.maxX - x, y: r.maxY), CGPoint(x: r.minX + x, y: r.maxY),
                       CGPoint(x: r.minX, y: r.maxY - y), CGPoint(x: r.minX, y: r.minY + y)])
        path.closeSubpath()
        return path
    }

    func inset(by amount: CGFloat) -> Octagon { Octagon(inset: inset + amount) }
}

/// A token drawn with the user's artwork, shaped like the cardboard one, or with a system symbol when there is none.
struct TokenImage: View {
    let name: String
    let symbol: String
    var color = Theme.accent
    var size: CGFloat = 24
    /// Plain black glyphs are painted white on a disc; full artwork is shown as it is.
    var glyph = false

    @Environment(Store.self) private var store

    var body: some View {
        Group {
            if let image = store.token(name), name.hasPrefix("power-") {
                power(image)
            } else if let image = store.token(name), PlayerCondition(rawValue: name) != nil {
                condition(image)
            } else if let image = store.token(name), !glyph {
                Image(nsImage: image).resizable().scaledToFit()
            } else {
                ZStack {
                    Circle().fill(color.opacity(0.85))
                    if let image = store.token(name) {
                        Image(nsImage: image).renderingMode(.template).resizable().scaledToFit().padding(size * 0.14)
                    } else {
                        Image(systemName: symbol).resizable().scaledToFit().padding(size * 0.24)
                    }
                }
                .foregroundStyle(.white)
            }
        }
        .frame(width: size, height: size)
    }

    /// Cut to eight sides, with a bevelled edge.
    private func condition(_ image: NSImage) -> some View {
        Image(nsImage: image).resizable().interpolation(.high).scaledToFill()
            .scaleEffect(1.07)
            .frame(width: size, height: size)
            .clipShape(Octagon())
            .overlay(Octagon().strokeBorder(
                LinearGradient(colors: [.white, Color(white: 0.55), Color(white: 0.3)], startPoint: .topLeading, endPoint: .bottomTrailing),
                lineWidth: max(1, size * 0.035)))
            .shadow(color: .black.opacity(0.7), radius: size * 0.04, x: size * 0.02, y: size * 0.035)
    }

    /// The silver token with a white symbol: the glyph's cut-outs let the white underneath show.
    private func power(_ image: NSImage) -> some View {
        ZStack {
            Circle().fill(.white).padding(size * 0.17)
            Image(nsImage: image).renderingMode(.template).resizable().interpolation(.high).scaledToFit()
                .foregroundStyle(LinearGradient(colors: [Color(white: 0.8), Color(white: 0.48)], startPoint: .topLeading, endPoint: .bottomTrailing))
                .scaleEffect(1.5)
        }
        .frame(width: size, height: size)
        .shadow(color: .black.opacity(0.7), radius: size * 0.04, x: size * 0.02, y: size * 0.035)
    }
}

extension HeroToken {
    var title: LocalizedStringKey { self == .rubble ? "Rubble" : "Energy Shield" }
}

/// The hero's own tokens on the board: the picture adds one, the minus takes one back.
struct HeroTokenCounter: View {
    @Binding var player: Player
    let token: HeroToken
    var size: CGFloat = 32

    @Environment(Store.self) private var store

    var body: some View {
        HStack(spacing: 4) {
            Button { player.special += 1 } label: {
                if let image = store.component(token.rawValue) {
                    Image(nsImage: image).resizable().scaledToFit().frame(width: size, height: size).clipShape(.rect(cornerRadius: size * 0.12))
                } else {
                    Image(systemName: "square.stack.3d.up.fill").frame(width: size, height: size)
                }
            }
            .buttonStyle(.plain)
            .hoverTip(Text(token.title))
            .accessibilityLabel(Text("Add one"))
            Text("\(player.special)").font(Theme.number.bold().monospacedDigit()).accessibilityLabel(Text(token.title))
            Button("Remove one", systemImage: "minus") { player.special -= 1 }
                .labelStyle(.iconOnly).buttonStyle(NeonButtonStyle()).disabled(player.special == 0)
        }
        .fixedSize()
    }
}

extension PlayerCondition {
    var symbol: String {
        switch self {
        case .focused: "scope"
        case .stunned: "bolt.slash"
        case .bleeding: "drop"
        case .hidden: "eye.slash"
        case .weakened: "arrow.down"
        }
    }

    var color: Color { self == .focused || self == .hidden ? .green : .purple }
}

extension PowerToken {
    var symbol: String {
        switch self {
        case .damage: "burst"
        case .surge: "bolt"
        case .block: "shield"
        case .evade: "arrow.uturn.left"
        }
    }
}

/// Every condition and power token of a figure; lit ones are on it. A click gives or takes.
struct TokenBar<Figure: TokenHolder>: View {
    @Binding var figure: Figure
    var size: CGFloat = 24
    /// On the table, the activation token sits with the rest.
    var activated: Binding<Bool>? = nil
    let look: (Card) -> Void

    @Environment(Store.self) private var store
    @AppStorage(PowerToken.houseRulesKey) private var houseRules = false

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            conditions
            HStack(spacing: 3) {
                powers
                // Last in the second row, under the fifth condition.
                if let activated { ActivationButton(activated: activated, size: size) }
            }
        }
    }

    private var conditions: some View {
        HStack(spacing: 3) {
            ForEach(PlayerCondition.allCases) { condition in
                let on = figure.conditions.contains(condition)
                Button { figure.toggle(condition) } label: {
                    TokenImage(name: condition.rawValue, symbol: condition.symbol, color: condition.color, size: size)
                        .saturation(on ? 1 : 0).opacity(on ? 1 : 0.35)
                }
                .buttonStyle(.plain)
                .hoverTip(Text(condition.title))
                .accessibilityLabel(Text(condition.title))
                .accessibilityAddTraits(on ? .isSelected : [])
                .contextMenu {
                    if let card = card(of: condition) { Button("Enlarge") { look(card) } }
                }
            }
        }
    }

    private var powers: some View {
        HStack(spacing: 3) {
            ForEach(PowerToken.allCases) { token in
                let count = figure.tokens.filter { $0 == token }.count
                // With no room left, a kind the figure does not hold cannot be given.
                let full = !houseRules && count == 0 && figure.tokens.count >= PowerToken.limit
                Button { figure.cycle(token, unlimited: houseRules) } label: {
                    TokenImage(name: "power-" + token.rawValue, symbol: token.symbol,
                               color: count > 0 ? Theme.line : .gray, size: size, glyph: true)
                        .opacity(count > 0 ? 1 : full ? 0.12 : 0.35)
                        .overlay(alignment: .bottomTrailing) {
                            if count > 1 {
                                Text("\(count)").font(Theme.text(size * 0.45, bold: true)).padding(2)
                                    .background(Theme.danger, in: Circle())
                            }
                        }
                }
                .buttonStyle(.plain)
                .disabled(full)
                .hoverTip(Text(token.title))
                .accessibilityLabel(Text(token.title))
                .accessibilityValue(Text("\(count)"))
                // With no limit a click always adds, so taking one back needs its own button.
                .overlay(alignment: .topTrailing) {
                    if houseRules && count > 0 {
                        Button { figure.remove(token) } label: {
                            Image(systemName: "minus.circle.fill").font(.system(size: max(12, size * 0.34)))
                                .foregroundStyle(.white, Theme.danger)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Remove")
                    }
                }
            }
        }
    }

    private func card(of condition: PlayerCondition) -> Card? {
        store.db.cards.first { $0.category == .condition && $0.name.lowercased().hasPrefix(condition.rawValue) }
    }
}

/// Damage or strain in one line, named by its token.
struct TokenMeter: View {
    let name: String
    let title: LocalizedStringKey
    let symbol: String
    let color: Color
    @Binding var value: Int
    let limit: Int
    var size: CGFloat = 44

    var body: some View {
        HStack(spacing: 4) {
            TokenImage(name: name, symbol: symbol, color: color, size: size, glyph: true)
                // Beside the icon: above the first counter there is no room.
                .hoverTip(Text(title), beside: true)
            Button("Decrease", systemImage: "minus") { value = max(0, value - 1) }
                .labelStyle(.iconOnly).buttonStyle(NeonButtonStyle(plate: true)).accessibilityHint(Text(title))
                .disabled(value <= 0)
            Text(limit > 0 ? "\(value) / \(limit)" : "\(value)").font(Theme.plateText(15, bold: true).monospacedDigit())
                .lineLimit(1).minimumScaleFactor(0.7).frame(width: 62)
                .foregroundStyle(limit > 0 && value >= limit ? Theme.danger : .primary)
                .accessibilityLabel(Text(title))
                .accessibilityValue(Text("\(value)"))
            Button("Increase", systemImage: "plus") { value = limit > 0 ? min(limit, value + 1) : value + 1 }
                .labelStyle(.iconOnly).buttonStyle(NeonButtonStyle(plate: true)).accessibilityHint(Text(title))
                .disabled(limit > 0 && value >= limit)
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// A name that shows as soon as the pointer is over a token, without the wait of the system tooltip.
private struct HoverTip: ViewModifier {
    let text: Text
    let beside: Bool
    @State private var hovering = false

    func body(content: Content) -> some View {
        content
            .onHover { hovering = $0 }
            // Above the token by default, where it is drawn over what came before it.
            .overlay(alignment: beside ? .leading : .top) {
                if hovering {
                    text.font(Theme.callout.bold()).foregroundStyle(.white).fixedSize()
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(.black.opacity(0.9), in: .rect(cornerRadius: 5))
                        .overlay(RoundedRectangle(cornerRadius: 5).strokeBorder(Theme.line))
                        .offset(x: beside ? 48 : 0, y: beside ? 0 : -28)
                        .allowsHitTesting(false)
                }
            }
            .zIndex(hovering ? 1 : 0)
    }
}

extension View {
    func hoverTip(_ text: Text, beside: Bool = false) -> some View { modifier(HoverTip(text: text, beside: beside)) }
}
