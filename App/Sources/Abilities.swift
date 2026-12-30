import IADBCore
import SwiftUI

/// The cost of an ability in words, where the sheet prints symbols.
private func cost(of ability: HeroAbility) -> String {
    var parts: [String] = []
    if ability.action { parts.append(String(localized: "Action")) }
    if ability.strain > 0 { parts.append(String(localized: "\(ability.strain) strain")) }
    return parts.joined(separator: " · ")
}

private var spanishInterface: Bool { Bundle.main.preferredLocalizations.first?.hasPrefix("es") == true }

/// The name in the language of the interface, when the player has it.
private func shownTitle(_ ability: HeroAbility) -> String {
    if spanishInterface, let spanish = ability.spanishTitle, !spanish.isEmpty { spanish } else { ability.title }
}

/// The wording in the language of the interface, or the printed one while there is no other.
private func shownText(_ ability: HeroAbility) -> String {
    spanishInterface && !ability.spanish.isEmpty ? ability.spanish : ability.text
}

/// What resting the pointer on an ability tells: its name, its cost and what it does.
private func tip(_ ability: HeroAbility) -> String {
    [shownTitle(ability), cost(of: ability), shownText(ability)].filter { !$0.isEmpty }.joined(separator: "\n")
}

/// One ability in full. Pressing its name marks it as used until the round ends.
struct AbilityView: View {
    let ability: HeroAbility
    @Binding var player: Player

    var body: some View {
        let used = player.usedAbilities.contains(ability.title)
        VStack(alignment: .leading, spacing: 3) {
            Button {
                if used { player.usedAbilities.removeAll { $0 == ability.title } } else { player.usedAbilities.append(ability.title) }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: used ? "checkmark.circle.fill" : "circle").foregroundStyle(used ? .gray : Theme.accent)
                    Text(shownTitle(ability)).font(Theme.plate(16)).strikethrough(used)
                }
            }
            .buttonStyle(.plain)
            .help(Text("Mark as used this round"))
            .accessibilityAddTraits(used ? .isSelected : [])
            let price = cost(of: ability)
            if !price.isEmpty { Text(price).font(Theme.plateText(11, bold: true)).foregroundStyle(Theme.line) }
            Text(shownText(ability))
                .font(Theme.plateText(12.5)).textSelection(.enabled).fixedSize(horizontal: false, vertical: true)
            if spanishInterface && ability.spanish.isEmpty {
                Text("Missing in Spanish").font(Theme.plateText(10, bold: true)).foregroundStyle(Theme.accent)
            }
        }
        .opacity(used ? 0.55 : 1)
    }
}

/// The abilities on the hero's own screen.
struct AbilitiesSection: View {
    @Binding var player: Player
    let sheet: Card?

    @Environment(Store.self) private var store
    @State private var editing = false

    var body: some View {
        if let sheet {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Abilities").sectionTitle()
                    Spacer()
                    Button("Correct…") { editing = true }.buttonStyle(NeonButtonStyle(plate: true))
                }
                let abilities = store.card(sheet.id)?.abilities
                ForEach(Array((abilities ?? []).enumerated()), id: \.offset) { _, ability in
                    AbilityView(ability: ability, player: $player)
                }
                if abilities?.isEmpty == true {
                    Text("None could be read from this sheet. Press Correct to write them.")
                        .font(Theme.plateText(11)).foregroundStyle(.secondary)
                }
            }
            .task(id: sheet.id) { await store.readAbilities(of: sheet.id) }
            .sheet(isPresented: $editing) { AbilityEditor(sheetID: sheet.id) }
        }
    }
}

/// The names of the abilities in the team view; pressing one shows what it does.
struct AbilityChips: View {
    @Binding var player: Player
    let sheet: Card
    var compact = false

    @Environment(Store.self) private var store
    @State private var shown: Int?

    var body: some View {
        let abilities = store.card(sheet.id)?.abilities ?? []
        Group {
            if abilities.isEmpty {
                // Something to hang the reading on.
                Color.clear.frame(height: 0)
            } else if compact {
                // A crowded table has room for one button.
                Button("Abilities", systemImage: "bolt.fill") { shown = 0 }
                    .labelStyle(.iconOnly).buttonStyle(NeonButtonStyle(plate: true)).help(abilities.map(tip).joined(separator: "\n\n"))
                    .popover(isPresented: Binding(get: { shown != nil }, set: { if !$0 { shown = nil } })) {
                        popover(abilities)
                    }
            } else {
                HStack(spacing: 5) {
                    ForEach(Array(abilities.enumerated()), id: \.offset) { index, ability in
                        Button(shownTitle(ability)) { shown = index }
                            .buttonStyle(NeonButtonStyle(plate: true))
                            .opacity(player.usedAbilities.contains(ability.title) ? 0.45 : 1)
                            .help(tip(ability))
                            .popover(isPresented: Binding(get: { shown == index }, set: { if !$0 { shown = nil } })) {
                                popover([ability])
                            }
                    }
                }
            }
        }
        .task(id: sheet.id) { await store.readAbilities(of: sheet.id) }
    }

    private func popover(_ abilities: [HeroAbility]) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(Array(abilities.enumerated()), id: \.offset) { _, ability in
                AbilityView(ability: ability, player: $player)
            }
        }
        .padding(14)
        .frame(width: 320, alignment: .leading)
    }
}

/// Corrects what was read, with the printed box beside it to compare.
struct AbilityEditor: View {
    let sheetID: UUID

    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var abilities: [HeroAbility] = []

    var body: some View {
        VStack(spacing: 10) {
            HStack(alignment: .top, spacing: 14) {
                if let image = store.image(for: sheetID)?.cgImage(forProposedRect: nil, context: nil, hints: nil),
                   let box = HeroAbility.box(of: image) {
                    Image(decorative: box, scale: 1).resizable().scaledToFit().frame(width: 260)
                }
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        ForEach(abilities.indices, id: \.self) { index in
                            VStack(alignment: .leading, spacing: 5) {
                                HStack {
                                    TextField("Name", text: $abilities[index].title)
                                    Button("Delete", systemImage: "trash") { abilities.remove(at: index) }.labelStyle(.iconOnly)
                                }
                                TextField("Spanish name", text: Binding(get: { abilities[index].spanishTitle ?? "" },
                                                                       set: { abilities[index].spanishTitle = $0 }))
                                HStack {
                                    Toggle("Action", isOn: $abilities[index].action)
                                    Stepper("\(abilities[index].strain) strain", value: $abilities[index].strain, in: 0...9)
                                }
                                TextField("Text", text: $abilities[index].text, axis: .vertical).lineLimit(3...8)
                                TextField("Spanish text", text: $abilities[index].spanish, axis: .vertical).lineLimit(2...8)
                            }
                            Divider()
                        }
                        Button("Add Ability", systemImage: "plus") { abilities.append(HeroAbility(title: "")) }
                    }
                    .padding(.trailing, 8)
                }
            }
            HStack {
                Button("Read Again") {
                    Task {
                        await store.readAbilities(of: sheetID, again: true)
                        abilities = store.card(sheetID)?.abilities ?? []
                    }
                }
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Save") {
                    if let index = store.db.cards.firstIndex(where: { $0.id == sheetID }) {
                        store.db.cards[index].abilities = abilities.filter { !$0.title.trimmingCharacters(in: .whitespaces).isEmpty }
                    }
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(16)
        .frame(width: 760, height: 520)
        .onAppear { abilities = store.card(sheetID)?.abilities ?? [] }
    }
}
