//
//  TableView.swift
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

struct TableView: View {
    static let heroLimit = 5
    static let allyLimit = 3

    @Environment(Store.self) private var store
    /// The hero shown in detail; nil shows the whole team.
    @State private var playerID: UUID?
    @State private var imperialSide = false
    @State private var addingCard = false
    @State private var addingHero = false
    @State private var addingAlly = false
    @State private var addingEnemy = false
    @State private var settingUp = false
    @State private var looking: Card?
    @State private var guiding = false
    @State private var finishing = false
    @State private var newObjective = ""
    @State private var index = CardIndex(cards: [], catalog: [])
    @State private var roster: [HeroKit] = []
    @AppStorage("showPlayerMat") private var showMat = true
    @AppStorage("showHeroPanel") private var showPanel = true
    @AppStorage(PanelKey.showSide) private var showSide = true
    @AppStorage(PanelKey.showLog) private var showLog = false
    @AppStorage(PanelKey.side) private var sideWidth = 220.0
    @AppStorage(PanelKey.log) private var logHeight = 130.0

    private var playerIndex: Int? {
        store.db.session.players.firstIndex { $0.id == playerID }
    }

    private var heroCards: [String] {
        store.db.session.players.flatMap { player in
            player.cards.map { "\(player.id) \($0.cardID) \($0.state == .discarded) \(store.card($0.cardID)?.textRead == true)" }
        }
    }

    var body: some View {
        @Bindable var store = store
        VStack(spacing: 8) {
            if let campaign = store.db.campaigns.first(where: { $0.id == store.db.session.campaign }) {
                HStack(spacing: 8) {
                    Label("Campaign: \(campaign.name)", systemImage: "flag").font(Theme.row)
                    Spacer()
                    Button("Finish Mission…") { finishing = true }.buttonStyle(NeonButtonStyle())
                }
                .padding(.horizontal, 18).padding(.vertical, 6)
                .neonPanel()
            }
            // Aurebesh letters are wide: the gaps close up so the buttons keep their whole names.
            HStack(spacing: Theme.aurebesh ? 8 : 14) {
                Text("Mission").font(Theme.row).foregroundStyle(.secondary).fixedSize()
                TextField("Mission name", text: $store.db.session.mission)
                    .textFieldStyle(.plain).starTitle(26)
                    // Framed, so an empty or very short name still reads as a place to write.
                    .padding(.horizontal, 8).padding(.vertical, 3)
                    .frame(minWidth: 120, maxWidth: 420)
                    .background(.white.opacity(0.06))
                    .overlay(Rectangle().strokeBorder(Theme.line.opacity(0.4), lineWidth: 1))
                if let card = store.db.session.missionCard.flatMap(store.card) {
                    Button("Mission Card", systemImage: "doc.text.image") { looking = card }
                        .labelStyle(.iconOnly).buttonStyle(NeonButtonStyle()).help("Mission Card")
                }
                if !store.db.session.mission.isEmpty {
                    Button("Mission Guide", systemImage: "book") { guiding = true }
                        .labelStyle(.iconOnly).buttonStyle(NeonButtonStyle()).help("Mission Guide")
                }
                Spacer(minLength: 0)
                if !store.db.session.players.isEmpty {
                    let acted = store.db.session.players.filter(\.activated).count + store.db.session.allies.filter(\.activated).count
                    Text("Activated \(acted) of \(store.db.session.players.count + store.db.session.allies.count)")
                        .font(Theme.callout.monospacedDigit()).foregroundStyle(.secondary)
                        .lineLimit(1).minimumScaleFactor(0.5)
                }
                Counter(title: "Round", value: $store.db.session.round, minimum: 1).fixedSize()
                Button("End Round") { store.db.session.endRound() }.buttonStyle(NeonButtonStyle(primary: true)).fixedSize()
                Counter(title: "Threat", value: $store.db.session.threat).fixedSize()
                Button("Find Card", systemImage: "magnifyingglass") {
                    NotificationCenter.default.post(name: .findCard, object: nil)
                }
                .labelStyle(.iconOnly).buttonStyle(NeonButtonStyle()).help("Find Card")
                Button("New Game…") { settingUp = true }.buttonStyle(NeonButtonStyle()).fixedSize()
                HStack(spacing: 4) {
                    LayoutMenu()
                    Toggle("Side Panel", systemImage: "sidebar.right", isOn: $showSide).hoverTip(Text("Side Panel"))
                    Toggle("Game Log", systemImage: "list.bullet.rectangle", isOn: $showLog).hoverTip(Text("Game Log"))
                }
                .toggleStyle(.button).labelStyle(.iconOnly).fixedSize()
            }
            .padding(.horizontal, 18).padding(.vertical, 12)
            .neonPanel()
            if imperialSide {
                EmpireView(index: index, look: { looking = $0 }, addEnemy: { addingEnemy = true })
            } else {
                rebels
            }
            if showLog {
                VStack(spacing: 0) {
                    ResizeHandle(length: $logHeight, range: 80...360, columns: false, trailing: true)
                    GameLogPanel().frame(height: logHeight).neonPanel()
                }
            }
            bottomBar.padding(10).neonPanel()
        }
        // Whenever a hero's cards change, read the new ones and add what they give.
        .task(id: heroCards) { await store.syncHeroCards() }
        .padding(8)
        .background {
            // Esc goes back to the team.
            if playerID != nil || imperialSide {
                Color.clear.closesOnEscape {
                    playerID = nil
                    imperialSide = false
                }
            }
        }
        // The Empire's side of the table is lit red.
        .background {
            if imperialSide {
                LinearGradient(colors: [Theme.danger.opacity(0.28), .clear], startPoint: .bottom, endPoint: .top)
                    .ignoresSafeArea()
            }
        }
        .onChange(of: store.db.cards, initial: true) { rebuild() }
        .onChange(of: store.catalog) { rebuild() }
        .task {
            // AppKit picks a first responder after the view appears.
            try? await Task.sleep(for: .milliseconds(200))
            NSApp.keyWindow?.makeFirstResponder(nil)
        }
        .sheet(isPresented: $addingCard) {
            if let playerIndex {
                let player = store.db.session.players[playerIndex]
                let entries = store.entries
                // The sheets are already on the table.
                let sheets = [kit(of: player)?.sheet.id, kit(of: player)?.woundedSheet?.id]
                CardPickerSheet { card, index in
                    if sheets.contains(card.id) { return false }
                    return player.hero.isEmpty || index.isUsable(card, byHero: player.hero, entry: card.catalogID.flatMap { entries[$0] })
                } onPick: { card in
                    store.db.session.players[playerIndex].cards.append(TableCard(cardID: card.id))
                }
            }
        }
        .sheet(isPresented: $addingHero) {
            HeroPicker(roster: roster, limit: Self.heroLimit) { add($0) }
        }
        .sheet(isPresented: $addingAlly) { FigurePicker(index: index, allies: true) }
        .sheet(isPresented: $addingEnemy) { FigurePicker(index: index, allies: false) }
        .sheet(isPresented: $settingUp) {
            NewGameSheet(roster: roster, limit: Self.heroLimit, index: index) {
                playerID = nil
                imperialSide = false
            }
        }
        .sheet(item: $looking) { LookView(card: $0) }
        .sheet(isPresented: $finishing) {
            if let campaign = store.db.session.campaign { FinishMissionSheet(campaign: campaign) }
        }
        .sheet(isPresented: $guiding) { MissionGuideSheet(mission: store.db.session.mission) }
    }

    private func rebuild() {
        index = store.cardIndex
        roster = HeroKit.roster(cards: store.db.cards, catalog: store.catalog.entries, index: index)
    }

    private func kit(of player: Player) -> HeroKit? { roster.first { $0.name == player.hero } }

    // MARK: Rebels

    private var rebels: some View {
        @Bindable var store = store
        return HStack(spacing: 8) {
            if let playerIndex {
                // The mat can take the whole table; the panel stays for the card view.
                if showPanel || !showMat {
                    playerPanel.frame(width: 420).frame(maxHeight: .infinity).neonPanel()
                }
                let player = store.db.session.players[playerIndex]
                let mats = Backdrop.images(in: store.root.appending(path: "mats"))
                    .map { store.root.appending(path: "mats/\($0)") }
                VStack(spacing: 0) {
                    if !mats.isEmpty {
                        Segments(title: "View", selection: $showMat, options: [(true, "Mat"), (false, "Cards")])
                            .padding(.top, 8)
                    }
                    if showMat, !mats.isEmpty {
                        PlayerMatView(player: $store.db.session.players[playerIndex], sheet: sheetCard(of: player), mats: mats,
                                      look: { looking = $0 }, add: { addingCard = true })
                    } else {
                        TableCardGrid(cards: $store.db.session.players[playerIndex].cards,
                                      hidden: Set([kit(of: player)?.sheet.id, kit(of: player)?.woundedSheet?.id].compactMap { $0 }),
                                      add: { addingCard = true })
                    }
                }
                .id(player.id)
                .frame(maxWidth: .infinity, maxHeight: .infinity).neonPanel()
            } else {
                team.frame(maxWidth: .infinity, maxHeight: .infinity).neonPanel()
            }
            if showSide {
                HStack(spacing: 0) {
                    ResizeHandle(length: $sideWidth, range: 180...420, trailing: true)
                    sidePanel.frame(width: sideWidth).frame(maxHeight: .infinity).neonPanel()
                }
            }
        }
    }

    /// Up to five heroes and three allies, all on screen at once.
    @ViewBuilder private var team: some View {
        @Bindable var store = store
        if store.db.session.players.isEmpty && store.db.session.allies.isEmpty {
            ContentUnavailableView {
                Label("Empty Table", systemImage: "person.badge.plus").lettered()
            } description: {
                Text("Add the first player to begin.").lettered()
            } actions: {
                Button("New Game…") { settingUp = true }.buttonStyle(NeonButtonStyle())
            }
        } else {
            let entries = store.entries
            // Only the figures in play take room: they share the panel evenly.
            let count = store.db.session.players.count + store.db.session.allies.count
            GeometryReader { space in
                let seats = SeatGrid(count: count, width: space.size.width, height: space.size.height)
                let layout = seats.compact ? HeroLayout(compactWidth: seats.tileWidth)
                    : HeroLayout(width: seats.tileWidth, height: seats.tileHeight)
                ScrollView {
                    SeatLayout(columns: seats.columns, spacing: SeatGrid.spacing) {
                        ForEach($store.db.session.players) { $player in
                            HeroTile(player: $player, kit: kit(of: player), layout: layout, compact: seats.compact,
                                     look: { looking = $0 }) {
                                store.db.session.players.removeAll { $0.id == player.id }
                            }
                                .frame(width: seats.tileWidth, height: seats.tileHeight)
                        }
                        ForEach($store.db.session.allies) { $ally in
                            AllyTile(figure: $ally,
                                     health: ally.cardID.flatMap(store.card)?.catalogID.flatMap { entries[$0]?.health } ?? 0,
                                     layout: layout, compact: seats.compact, look: { looking = $0 }) {
                                store.db.session.allies.removeAll { $0.id == ally.id }
                            }
                            .frame(width: seats.tileWidth, height: seats.tileHeight)
                        }
                    }
                    .padding(SeatGrid.spacing)
                }
            }
        }
    }

    @ViewBuilder private var playerPanel: some View {
        @Bindable var store = store
        if let playerIndex {
            let player = $store.db.session.players[playerIndex]
            let value = player.wrappedValue
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    sheet(of: value)
                    Button(value.activated ? "Activated" : "Activate") { player.wrappedValue.activated.toggle() }
                        .buttonStyle(NeonButtonStyle(selected: value.activated, plate: true))
                    // The name and what changes every turn on the left; the values of the sheet beside them,
                    // their title on the line of the name.
                    HStack(alignment: .firstTextBaseline, spacing: 12) {
                        VStack(alignment: .leading, spacing: 8) {
                            TextField("Name", text: player.name).textFieldStyle(.plain).plateTitle(21)
                            TokenMeter(name: "damage", title: "Damage", symbol: "burst", color: Theme.danger,
                                       value: player.wounds, limit: value.limits.health, size: 34)
                            TokenMeter(name: "strain", title: "Strain", symbol: "waveform.path.ecg", color: Theme.strain,
                                       value: player.strain, limit: value.limits.endurance, size: 34)
                        }
                        .frame(width: 180)
                        LimitsEditor(player: player, card: kit(of: value)?.attributes)
                    }
                    AbilitiesSection(player: player, sheet: sheetCard(of: value))
                    TrialsEditor(player: player, printed: store.printedDice(of: value, sheet: sheetCard(of: value)))
                    HStack {
                        Button("Rest") { player.wrappedValue.rest() }.buttonStyle(NeonButtonStyle(plate: true))
                            .disabled(value.strain == 0 && value.wounds == 0)
                        Button(value.isWounded ? "Wounded" : "Wound") { player.wrappedValue.setWounded(!value.isWounded) }
                            .buttonStyle(NeonButtonStyle(selected: value.isWounded))
                    }
                    Text("Conditions").sectionTitle()
                    TokenBar(figure: player, size: 56) { looking = $0 }
                    Counter(title: "Experience", value: player.experience)
                    Counter(title: "Credits", value: player.credits, step: 50)
                    Button("Remove Player", role: .destructive) {
                        playerID = nil
                        store.db.session.players.removeAll { $0.id == value.id }
                    }
                    .buttonStyle(NeonButtonStyle())
                    .padding(.top)
                }
                .padding(12)
                // Room for the scroll bar, which would cover the plus buttons.
                .padding(.trailing, 6)
            }
        } else {
            Text("Add a player below.").foregroundStyle(.secondary)
        }
    }

    private func sheetCard(of player: Player) -> Card? {
        let kit = kit(of: player)
        return player.isWounded ? kit?.woundedSheet ?? kit?.sheet
            : kit?.sheet ?? player.cards.compactMap { store.card($0.cardID) }.first { $0.category == .hero || $0.category == .character }
    }

    /// The hero sheet as printed, showing the side that matches the player's state.
    @ViewBuilder private func sheet(of player: Player) -> some View {
        let card = sheetCard(of: player)
        if let card, let image = store.image(for: card.id) {
            Button { looking = card } label: {
                Image(nsImage: image).resizable().scaledToFit()
                    .overlay(Rectangle().strokeBorder(player.isWounded ? Theme.danger : Theme.line, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(shownName(card.name)))
        } else {
            Image(systemName: "person.fill").font(.system(size: 54)).foregroundStyle(Theme.accent.opacity(0.6))
                .frame(maxWidth: .infinity, minHeight: 120)
                .overlay(Rectangle().strokeBorder(Theme.line, lineWidth: 1))
        }
    }

    // MARK: Allies and enemies

    private var sidePanel: some View {
        @Bindable var store = store
        return ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                if playerIndex != nil {
                    Text("Allies").sectionTitle()
                    ForEach($store.db.session.allies) { $ally in
                        FigureRow(figure: $ally, color: .green, look: { looking = $0 }) {
                            store.db.session.allies.removeAll { $0.id == ally.id }
                        }
                    }
                    Button("Add Ally", systemImage: "plus") { addingAlly = true }.buttonStyle(NeonButtonStyle())
                        .disabled(store.db.session.allies.count >= Self.allyLimit)
                }
                Text("Enemies").sectionTitle()
                ForEach($store.db.session.enemies) { $enemy in
                    FigureRow(figure: $enemy, look: { looking = $0 }) {
                        store.db.session.enemies.removeAll { $0.id == enemy.id }
                    }
                }
                Button("Add Enemy", systemImage: "plus") { addingEnemy = true }.buttonStyle(NeonButtonStyle())
                Text("Objectives").sectionTitle().padding(.top)
                ForEach($store.db.session.objectives) { $objective in
                    HStack {
                        Toggle(objective.text, isOn: $objective.done)
                        Spacer()
                        Button("Remove", systemImage: "xmark") { store.db.session.objectives.removeAll { $0.id == objective.id } }
                            .labelStyle(.iconOnly).buttonStyle(.borderless)
                    }
                }
                TextField("New objective", text: $newObjective).onSubmit {
                    guard !newObjective.isEmpty else { return }
                    store.db.session.objectives.append(Objective(text: newObjective))
                    newObjective = ""
                }
            }
            .padding(12)
        }
    }

    private var bottomBar: some View {
        HStack {
            Segments(title: "Side", selection: $imperialSide, options: [(false, "Rebels"), (true, "Empire")])
            if !imperialSide {
                Divider().frame(height: 20)
                Button("Team") { playerID = nil }.buttonStyle(NeonButtonStyle(selected: playerIndex == nil))
                ScrollView(.horizontal) {
                    HStack {
                        ForEach(store.db.session.players) { player in
                            Button(player.name) { playerID = player.id }
                                .buttonStyle(NeonButtonStyle(selected: player.id == playerID))
                        }
                    }
                }
                .scrollIndicators(.never)
                Button("Add Hero", systemImage: "plus") { addingHero = true }.buttonStyle(NeonButtonStyle())
                    .fixedSize()
                .disabled(store.db.session.players.count >= Self.heroLimit)
                Button("Add Ally", systemImage: "plus") { addingAlly = true }.buttonStyle(NeonButtonStyle())
                    .fixedSize()
                    .disabled(store.db.session.allies.count >= Self.allyLimit)
            }
            Spacer(minLength: 0)
        }
    }

    private func add(_ player: Player) {
        store.db.session.players.append(player)
        // The team view stays; the detail moves to the newcomer.
        if playerID != nil { playerID = player.id }
    }
}
