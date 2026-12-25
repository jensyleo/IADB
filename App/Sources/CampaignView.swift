//  SPDX-License-Identifier: GPL-3.0-or-later
//  Copyright (C) 2026 Jensy Leonardo Martínez Cruz

import IADBCore
import SwiftUI

/// The campaign log: what heroes and Empire keep from one mission to the next.
struct CampaignView: View {
    @Environment(Store.self) private var store
    @AppStorage("campaign") private var chosen = ""
    @State private var naming = false
    @State private var name = ""
    @State private var doomed = false
    @State private var playing = false
    @State private var recording = false
    @State private var guide: Campaign.Mission?
    /// The hero a card is being added to; `imperialCard` for the Empire's.
    @State private var cardFor: UUID?
    @State private var imperialCard = false
    @State private var roster: [HeroKit] = []

    private var position: Int? {
        store.db.campaigns.firstIndex { $0.id.uuidString == chosen } ?? (store.db.campaigns.isEmpty ? nil : 0)
    }

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 10) {
                if let position {
                    let shown = store.db.campaigns[position].id.uuidString
                    Picker("Campaign", selection: Binding(get: { shown }, set: { chosen = $0 })) {
                        ForEach(store.db.campaigns) { Text($0.name).tag($0.id.uuidString) }
                    }
                    .fixedSize()
                }
                Button("New Campaign…") {
                    name = ""
                    naming = true
                }
                Spacer()
                if let position {
                    if store.db.session.campaign == store.db.campaigns[position].id {
                        Button("Finish Mission…") { recording = true }
                    }
                    Button("Play Mission…") { playing = true }.disabled(store.db.campaigns[position].players.isEmpty)
                    Button("Delete Campaign", systemImage: "trash", role: .destructive) { doomed = true }.labelStyle(.iconOnly)
                }
            }
            .buttonStyle(NeonButtonStyle())
            .padding(12).neonPanel()

            if let position {
                detail(binding(store.db.campaigns[position]))
            } else {
                EmptyNotice(title: "No Campaigns Yet", symbol: "flag", detail: "Create one to keep heroes, rewards and results between missions.")
                    .frame(maxHeight: .infinity)
            }
        }
        .padding(8)
        .onAppear { roster = HeroKit.roster(cards: store.db.cards, catalog: store.catalog.entries, index: store.cardIndex) }
        .alert("New Campaign…", isPresented: $naming) {
            TextField("Name", text: $name)
            Button("Create", action: create)
            Button("Cancel", role: .cancel) {}
        }
        .confirmationDialog("Delete Campaign", isPresented: $doomed) {
            Button("Delete", role: .destructive) {
                if let position { store.db.campaigns.remove(at: position) }
            }
        } message: {
            Text("Its heroes, rewards and results are removed. Your library is kept.")
        }
        .sheet(isPresented: $playing) {
            if let position { PlayMissionSheet(campaign: store.db.campaigns[position]) }
        }
        .sheet(item: $guide) { MissionGuideSheet(mission: $0.name) }
        .sheet(isPresented: $recording) {
            if let position { FinishMissionSheet(campaign: store.db.campaigns[position].id) }
        }
        .sheet(isPresented: Binding(get: { cardFor != nil }, set: { if !$0 { cardFor = nil } })) {
            if let position, let id = cardFor, let player = store.db.campaigns[position].players.first(where: { $0.id == id }) {
                let entries = store.entries
                CardPickerSheet { card, index in
                    player.hero.isEmpty || index.isUsable(card, byHero: player.hero, entry: card.catalogID.flatMap { entries[$0] })
                } onPick: { card in
                    if let row = store.db.campaigns[position].players.firstIndex(where: { $0.id == id }) {
                        store.db.campaigns[position].players[row].cards.append(TableCard(cardID: card.id))
                    }
                }
            }
        }
        .sheet(isPresented: $imperialCard) {
            CardPickerSheet { card, _ in card.category == .agenda } onPick: { card in
                if let position { store.db.campaigns[position].imperial.cards.append(TableCard(cardID: card.id)) }
            }
        }
    }

    /// Heroes already at the table carry over, so a game in progress can become a campaign.
    private func create() {
        let title = name.trimmingCharacters(in: .whitespaces)
        guard !title.isEmpty else { return }
        let campaign = Campaign(name: title, players: store.db.session.players, imperial: store.db.session.imperial)
        store.db.campaigns.append(campaign)
        chosen = campaign.id.uuidString
    }

    /// Reaches the campaign by identity, never by place in the list: views of a campaign
    /// being deleted are still read once, when its place may no longer exist.
    private func binding(_ campaign: Campaign) -> Binding<Campaign> {
        Binding {
            store.db.campaigns.first { $0.id == campaign.id } ?? campaign
        } set: { changed in
            if let index = store.db.campaigns.firstIndex(where: { $0.id == changed.id }) { store.db.campaigns[index] = changed }
        }
    }

    private func detail(_ current: Binding<Campaign>) -> some View {
        let campaign = current.wrappedValue
        let free = roster.filter { kit in !campaign.players.contains { $0.hero == kit.name } }
        return ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("Heroes").sectionTitle()
                ForEach(current.players) { $player in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 14) {
                            Text(player.name).font(Theme.display(17))
                            Counter(title: "Experience", value: $player.experience).fixedSize()
                            Counter(title: "Credits", value: $player.credits, step: 50).fixedSize()
                            Spacer()
                            Button("Add Card") { cardFor = player.id }
                            Button("Remove", systemImage: "xmark") {
                                current.wrappedValue.players.removeAll { $0.id == player.id }
                            }
                            .labelStyle(.iconOnly)
                        }
                        chips(player.cards) { id in
                            player.cards.removeAll { $0.id == id }
                        }
                    }
                    .padding(10).neonPanel()
                }
                Menu("Add Hero") {
                    ForEach(free) { kit in
                        Button(kit.name) { current.wrappedValue.players.append(kit.player().rested()) }
                    }
                }
                .fixedSize()
                .disabled(free.isEmpty || campaign.players.count >= TableView.heroLimit)

                Text("Empire").sectionTitle()
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 14) {
                        Counter(title: "Experience", value: current.imperial.experience).fixedSize()
                        Counter(title: "Influence", value: current.imperial.influence).fixedSize()
                        Spacer()
                        Button("Add Agenda Card") { imperialCard = true }
                    }
                    chips(campaign.imperial.cards) { id in
                        current.wrappedValue.imperial.cards.removeAll { $0.id == id }
                    }
                }
                .padding(10).neonPanel()

                HStack(spacing: 10) {
                    Text("Missions").sectionTitle()
                    if !campaign.missions.isEmpty {
                        Text("Played: \(campaign.missions.count)").font(Theme.caption).foregroundStyle(.secondary)
                    }
                }
                if campaign.missions.isEmpty {
                    Text("Nothing played yet.").foregroundStyle(.secondary)
                }
                ForEach(campaign.missions.reversed()) { mission in
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        Text(mission.name.isEmpty ? String(localized: "Mission") : mission.name).bold()
                        Text(mission.side ? "Side mission" : "Story mission").foregroundStyle(.secondary)
                        Text(mission.winner == .rebels ? "Rebels won" : "Empire won")
                        Text(mission.notes).foregroundStyle(.secondary)
                        Spacer()
                        Text(mission.date, format: .dateTime.day().month().year()).foregroundStyle(.secondary)
                        Button("Mission Guide", systemImage: "book") { guide = mission }
                            .labelStyle(.iconOnly).help("Mission Guide").disabled(mission.name.isEmpty)
                        Button("Remove", systemImage: "xmark") {
                            current.wrappedValue.missions.removeAll { $0.id == mission.id }
                        }
                        .labelStyle(.iconOnly)
                    }
                    .padding(10).neonPanel()
                }
            }
            .buttonStyle(NeonButtonStyle())
            .padding(4)
        }
    }

    private func chips(_ cards: [TableCard], remove: @escaping (UUID) -> Void) -> some View {
        ScrollView(.horizontal) {
            HStack {
                ForEach(cards) { item in
                    if let card = store.card(item.cardID) {
                        Menu(shownName(card.name)) {
                            Button("Remove", role: .destructive) { remove(item.id) }
                        }
                        .fixedSize()
                    }
                }
            }
        }
    }
}

private struct PlayMissionSheet: View {
    let campaign: Campaign

    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var mission = ""
    @State private var card: UUID?
    @State private var picking = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Play Mission").starTitle(22)
            TextField("Mission name", text: $mission)
            HStack {
                Button("Choose Mission Card") { picking = true }.buttonStyle(NeonButtonStyle())
                if let chosen = card.flatMap(store.card) { Text(shownName(chosen.name)) }
            }
            Text("The game on the table is replaced.").font(Theme.caption).foregroundStyle(.secondary)
            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Start Game") {
                    store.db.session = campaign.session(mission: mission, card: card)
                    dismiss()
                    // The table is the first section of the Go menu.
                    NotificationCenter.default.post(name: .goToSection, object: 0)
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding()
        .frame(width: 440)
        .sheet(isPresented: $picking) {
            CardPickerSheet { picked, _ in picked.category == .mission } onPick: { picked in
                card = picked.id
                if mission.isEmpty { mission = shownName(picked.name) }
            }
        }
    }
}

/// How the mission went and what it gave, from the table or from the campaign.
struct FinishMissionSheet: View {
    let campaign: UUID

    @Environment(Store.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var winner = Campaign.Winner.rebels
    @State private var side = false
    @State private var notes = ""
    @State private var experience: [UUID: Int] = [:]
    @State private var credits: [UUID: Int] = [:]
    @State private var imperialExperience = 0
    @State private var influence = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Finish Mission").starTitle(22)
            Picker("Winner", selection: $winner) {
                Text("Rebels won").tag(Campaign.Winner.rebels)
                Text("Empire won").tag(Campaign.Winner.empire)
            }
            .pickerStyle(.segmented)
            Toggle("Side mission", isOn: $side)
            TextField("Notes", text: $notes, axis: .vertical).lineLimit(2...6)
            Text("Rewards").sectionTitle()
            ForEach(store.db.session.players) { player in
                HStack(spacing: 14) {
                    Text(player.name).bold().frame(width: 140, alignment: .leading).lineLimit(1)
                    Counter(title: "Experience", value: amount($experience, player.id)).fixedSize()
                    Counter(title: "Credits", value: amount($credits, player.id), step: 50).fixedSize()
                }
            }
            HStack(spacing: 14) {
                Text("Empire").bold().frame(width: 140, alignment: .leading)
                Counter(title: "Experience", value: $imperialExperience).fixedSize()
                Counter(title: "Influence", value: $influence).fixedSize()
            }
            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { dismiss() }.keyboardShortcut(.cancelAction)
                Button("Save", action: save).keyboardShortcut(.defaultAction)
            }
        }
        .padding()
        .frame(width: 560)
    }

    private func amount(_ values: Binding<[UUID: Int]>, _ id: UUID) -> Binding<Int> {
        Binding(get: { values.wrappedValue[id] ?? 0 }, set: { values.wrappedValue[id] = $0 })
    }

    private func save() {
        defer { dismiss() }
        guard let position = store.db.campaigns.firstIndex(where: { $0.id == campaign }) else { return }
        var session = store.db.session
        for index in session.players.indices {
            let id = session.players[index].id
            session.players[index].experience += experience[id] ?? 0
            session.players[index].credits += credits[id] ?? 0
        }
        var imperial = session.imperial
        imperial.experience += imperialExperience
        imperial.influence += influence
        session.imperial = imperial
        store.db.campaigns[position].record(session, winner: winner, side: side, notes: notes)
        // A mission is written down once.
        session.campaign = nil
        session.campaignStart = nil
        store.db.session = session
    }
}
