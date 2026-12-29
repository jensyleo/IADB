//
//  ComponentsView.swift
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

/// The physical contents of every box and figure pack, as listed in its rulebook or rules sheet. The quantities are written here;
/// the pictures come from "components/<box code>" in the library, and "es" inside it holds the
/// Spanish ones. Without pictures the page lists the pieces in words.
struct ComponentsView: View {
    @Environment(Store.self) private var store
    @AppStorage("componentsBox") private var chosen = "SWI01"
    @State private var group: Group_?
    @State private var enlarged: Piece?
    @State private var reading: PDFRecord?

    private enum Group_: String, CaseIterable {
        case map, markers, cards, books

        var title: String {
            switch self {
            case .map: String(localized: "On the Map")
            case .markers: String(localized: "Figure Markers")
            case .cards: String(localized: "Cards and Sheets")
            case .books: String(localized: "Guides")
            }
        }
    }

    private struct Kind {
        let group: Group_
        let name: String.LocalizationValue
        let use: String.LocalizationValue?
    }

    private struct Box {
        let code: String
        let product: String
        let rulebook: String
        let spanishRulebook: String?
        /// The command cards of a figure pack, by name.
        var cards: String? = nil
        let items: [(id: String, count: Int?, note: String.LocalizationValue?)]
    }

    private struct Piece: Identifiable {
        var id: String { key }
        let item: String
        let kind: Kind
        var count: Int?
        var note: String.LocalizationValue?
        /// The box whose picture stands for the piece.
        let box: String
        var names: String?
        /// The document a guide opens: its Spanish and its English file, when the library has them.
        var guide: (es: String?, en: String?)?
        var key: String { "\(box)/\(item)" }
    }

    private static let kinds: [String: Kind] = [
        "figures": Kind(group: .map, name: "Figures", use: nil),
        "tiles": Kind(group: .map, name: "Map Tiles", use: nil),
        "mapsheet": Kind(group: .map, name: "Skirmish Map Sheet", use: nil),
        "doors": Kind(group: .map, name: "Doors", use: "A closed door blocks movement and line of sight. The mission says who may open it; an open door is removed."),
        "terminals": Kind(group: .map, name: "Terminals", use: "What they do is told by the mission or the skirmish map, usually when a figure interacts with them or controls them."),
        "crates": Kind(group: .map, name: "Crates", use: "In a campaign, a hero who interacts with a crate draws a Supply card and the crate is removed."),
        "entrance": Kind(group: .map, name: "Entrance", use: "Marks where the heroes start a mission."),
        "mission": Kind(group: .map, name: "Mission Tokens", use: "Rebel, Imperial and neutral markers whose meaning each mission gives."),
        "rubble": Kind(group: .map, name: "Rubble Tokens", use: nil),
        "shield": Kind(group: .map, name: "Energy Shield Tokens", use: nil),
        "dice": Kind(group: .map, name: "Dice", use: "Attack: 2 blue, 2 green, 2 yellow and 2 red. Defense: 2 black and 1 white."),
        "dial": Kind(group: .map, name: "Threat and Round Dial", use: "Keeps the round and the threat of the Imperial player."),
        "atst": Kind(group: .map, name: "AT-ST Assembly", use: nil),
        "damage": Kind(group: .markers, name: "Damage Tokens", use: nil),
        "strain": Kind(group: .markers, name: "Strain Tokens", use: "Strain suffered by heroes."),
        "conditions": Kind(group: .markers, name: "Condition Tokens", use: nil),
        "power": Kind(group: .markers, name: "Power Tokens", use: nil),
        "activation": Kind(group: .markers, name: "Activation Tokens", use: "A hero turns one over when activated."),
        "initiative": Kind(group: .markers, name: "Initiative Token", use: "In a skirmish, tells who activates first."),
        "ids": Kind(group: .markers, name: "ID Tokens", use: "With their stickers, tell apart groups of the same figure."),
        "allies": Kind(group: .markers, name: "Ally and Villain Tokens", use: "Stand in for a figure that is not owned."),
        "companion": Kind(group: .markers, name: "Companion Tokens", use: nil),
        "device": Kind(group: .markers, name: "Device Tokens", use: nil),
        "recon": Kind(group: .markers, name: "Recon Tokens", use: nil),
        "bounty": Kind(group: .markers, name: "Bounty Tokens", use: nil),
        "style": Kind(group: .markers, name: "Style Tokens", use: nil),
        "heroes": Kind(group: .cards, name: "Hero Sheets", use: nil),
        "deployment": Kind(group: .cards, name: "Deployment Cards", use: nil),
        "story": Kind(group: .cards, name: "Story Mission Cards", use: nil),
        "side": Kind(group: .cards, name: "Side Mission Cards", use: nil),
        "threat": Kind(group: .cards, name: "Threat Mission Cards", use: nil),
        "skirmish": Kind(group: .cards, name: "Skirmish Mission Cards", use: nil),
        "agenda": Kind(group: .cards, name: "Agenda Cards", use: nil),
        "heroclass": Kind(group: .cards, name: "Hero Class Cards", use: nil),
        "impclass": Kind(group: .cards, name: "Imperial Class Cards", use: nil),
        "item": Kind(group: .cards, name: "Item Cards", use: nil),
        "supply": Kind(group: .cards, name: "Supply Cards", use: nil),
        "reward": Kind(group: .cards, name: "Reward Cards", use: nil),
        "command": Kind(group: .cards, name: "Command Cards", use: nil),
        "condcards": Kind(group: .cards, name: "Condition Cards", use: nil),
        "companioncards": Kind(group: .cards, name: "Companion Cards", use: nil),
        "formcards": Kind(group: .cards, name: "Form Cards", use: nil),
        "epilogue": Kind(group: .cards, name: "Epilogue Cards", use: nil),
        "reference": Kind(group: .cards, name: "Reference Cards", use: nil),
        "learn": Kind(group: .books, name: "Learn to Play", use: nil),
        "rulebook": Kind(group: .books, name: "Rulebook", use: nil),
        "rulesheet": Kind(group: .books, name: "Rules Sheet", use: nil),
        "rules": Kind(group: .books, name: "Rules Reference Guide", use: nil),
        "campaign": Kind(group: .books, name: "Campaign Guide", use: nil),
        "skirmishguide": Kind(group: .books, name: "Skirmish Guide", use: nil),
    ]

    /// Kinds in the order they are shown, inside their groups.
    private static let order = ["figures", "tiles", "mapsheet", "doors", "terminals", "crates", "entrance", "mission", "rubble", "shield", "dice", "dial", "atst", "damage", "strain", "conditions", "power", "activation", "initiative", "ids", "allies", "companion", "device", "recon", "bounty", "style", "heroes", "deployment", "story", "side", "threat", "skirmish", "agenda", "heroclass", "impclass", "item", "supply", "reward", "command", "condcards", "companioncards", "formcards", "epilogue", "reference", "rules", "campaign", "skirmishguide"]

    private static let boxes: [Box] = [
        Box(code: "SWI01", product: "Imperial Assault Core Set", rulebook: "swi01_learn_to_play_v17.pdf", spanishRulebook: "swi01_aprende_a_jugar_es_print.pdf", items: [
            ("figures", 34, nil), ("tiles", 59, nil), ("doors", 4, nil), ("terminals", 8, nil),
            ("crates", 8, nil), ("entrance", 1, nil), ("mission", 20, nil), ("dice", 11, nil),
            ("dial", 1, nil), ("atst", nil, nil), ("damage", 45, "35 of value 1 and 10 of value 5."), ("strain", 35, nil),
            ("conditions", 15, "Five of each of three conditions."), ("activation", 4, nil), ("initiative", 1, nil), ("ids", 20, nil),
            ("allies", 12, nil), ("heroes", 6, nil), ("deployment", 39, nil), ("story", 10, nil),
            ("side", 14, nil), ("skirmish", 2, nil), ("agenda", 18, nil), ("heroclass", 54, nil),
            ("impclass", 27, nil), ("item", 36, nil), ("supply", 12, nil), ("reward", 18, nil),
            ("command", 42, nil), ("condcards", 12, nil), ("reference", 5, nil),
        ]),
        Box(code: "SWI10", product: "Twin Shadows", rulebook: "imperial_assault_twin_shadows_rulebook.pdf", spanishRulebook: "ffswi10d01_sombrasgemelas_reglas.pdf", items: [
            ("figures", 10, nil), ("tiles", 12, nil), ("mapsheet", 1, nil), ("device", 8, nil),
            ("damage", 10, nil), ("strain", 6, nil), ("conditions", 5, nil), ("ids", 8, nil),
            ("allies", 4, nil), ("heroes", 2, nil), ("deployment", 11, nil), ("side", 4, nil),
            ("skirmish", 2, nil), ("agenda", 6, nil), ("heroclass", 18, nil), ("impclass", 9, nil),
            ("item", 6, nil), ("supply", 2, nil), ("reward", 5, nil), ("command", 3, nil),
            ("condcards", 4, nil),
        ]),
        Box(code: "SWI19", product: "Return to Hoth", rulebook: "return_to_hoth_rules.pdf", spanishRulebook: "ffswi19d01_regresohoth_reglas.pdf", items: [
            ("figures", 16, nil), ("tiles", 37, nil), ("mapsheet", 1, nil), ("damage", 14, nil),
            ("strain", 13, nil), ("conditions", 5, nil), ("recon", 2, nil), ("ids", 8, nil),
            ("allies", 5, nil), ("heroes", 3, nil), ("deployment", 17, nil), ("story", 8, nil),
            ("side", 3, nil), ("threat", 4, nil), ("skirmish", 4, nil), ("agenda", 6, nil),
            ("heroclass", 28, nil), ("impclass", 18, nil), ("item", 9, nil), ("supply", 4, nil),
            ("reward", 11, nil), ("command", 9, nil), ("condcards", 4, nil),
        ]),
        Box(code: "SWI24", product: "The Bespin Gambit", rulebook: "swi24_rulebook.pdf", spanishRulebook: "ffswi24d01_gambitobespin_reglas.pdf", items: [
            ("figures", 11, nil), ("tiles", 12, nil), ("mapsheet", 1, nil), ("damage", 3, nil), ("strain", 9, nil),
            ("conditions", 10, nil), ("companion", 3, nil), ("ids", 8, nil), ("allies", 3, nil),
            ("heroes", 2, nil), ("deployment", 14, nil), ("side", 6, nil), ("skirmish", 2, nil),
            ("agenda", 6, nil), ("heroclass", 18, nil), ("impclass", 9, nil), ("item", 6, nil),
            ("supply", 2, nil), ("reward", 5, nil), ("command", 4, nil), ("condcards", 4, nil),
            ("companioncards", 3, nil),
        ]),
        Box(code: "SWI32", product: "Jabba's Realm", rulebook: "jabbas_realm_rulebook.pdf", spanishRulebook: "ffswi32d01_reinojabba_reglas.pdf", items: [
            ("figures", 16, nil), ("tiles", 18, nil), ("mapsheet", 1, nil), ("conditions", 10, nil),
            ("companion", 2, nil), ("bounty", 4, nil), ("ids", 8, nil), ("allies", 6, nil),
            ("heroes", 3, nil), ("deployment", 20, nil), ("story", 11, nil), ("side", 4, nil),
            ("skirmish", 4, nil), ("agenda", 6, nil), ("heroclass", 27, nil), ("impclass", 19, nil),
            ("item", 9, nil), ("supply", 3, nil), ("reward", 4, nil), ("command", 10, nil),
            ("condcards", 8, nil), ("companioncards", 2, nil),
        ]),
        Box(code: "SWI46", product: "Heart of the Empire", rulebook: "swi46_rulebook_nomissions.pdf", spanishRulebook: "ffswi46d01_corazonimperio_reglas.pdf", items: [
            ("figures", 16, nil), ("tiles", 43, nil), ("mapsheet", 1, nil), ("rubble", 22, nil),
            ("shield", 12, nil), ("power", 28, nil), ("conditions", 5, nil), ("companion", 2, nil),
            ("ids", 8, nil), ("allies", 3, nil), ("heroes", 3, nil), ("deployment", 22, nil),
            ("story", 11, nil), ("side", 4, nil), ("skirmish", 4, nil), ("agenda", 6, nil),
            ("heroclass", 27, nil), ("impclass", 18, nil), ("item", 9, nil), ("supply", 3, nil),
            ("reward", 14, nil), ("command", 10, nil), ("condcards", 4, nil), ("companioncards", 2, nil),
            ("formcards", 3, nil),
        ]),
        Box(code: "SWI54", product: "Tyrants of Lothal", rulebook: "swi54_rulebook_webcompressed.pdf", spanishRulebook: "swi54_tiranos_de_lothal_reglamento.pdf", items: [
            ("figures", 10, nil), ("tiles", 14, nil), ("mapsheet", 1, nil), ("power", 24, nil),
            ("conditions", 5, nil), ("style", 2, nil), ("ids", 8, nil), ("allies", 6, nil),
            ("heroes", 2, nil), ("deployment", 24, nil), ("side", 6, nil), ("skirmish", 2, nil),
            ("agenda", 6, nil), ("heroclass", 18, nil), ("impclass", 9, nil), ("item", 6, nil),
            ("supply", 2, nil), ("reward", 6, nil), ("command", 5, nil), ("condcards", 4, nil),
        ]),
        // The dice pack has no rules sheet.
        Box(code: "SWI02", product: "Imperial Assault Dice Pack", rulebook: "", spanishRulebook: nil, items: [
            ("dice", 11, nil),
        ]),
    ]

    /// Ally and villain packs, after the big boxes.
    private static let packs: [Box] = [
        Box(code: "agent-blaise", product: "Agent Blaise", rulebook: "agent-blaise-rules-sheet.pdf", spanishRulebook: nil, cards: "Collect Intel ×2, Espionage Mastery, Intelligence Leak", items: [
            ("figures", 1, nil), ("deployment", 3, nil), ("agenda", 3, nil), ("skirmish", 2, nil), ("command", 4, nil), ("condcards", 1, nil),
        ]),
        Box(code: "ahsoka-tano", product: "Ahsoka Tano", rulebook: "ahsoka-tano-rules-sheet.pdf", spanishRulebook: nil, cards: "Right Back At Ya!, Force Push, Force Jump, Balancing Force, Fool Me Once", items: [
            ("figures", 1, nil), ("deployment", 1, nil), ("command", 5, nil), ("power", 4, nil), ("side", 1, nil), ("skirmish", 2, nil),
        ]),
        Box(code: "alliance-rangers", product: "Alliance Rangers", rulebook: "alliance-rangers-rules-sheet.pdf", spanishRulebook: nil, cards: "Heightened Reflexes, Call the Vanguard, Mitigate", items: [
            ("figures", 3, nil), ("deployment", 3, nil), ("side", 1, nil), ("command", 3, nil), ("skirmish", 2, nil), ("condcards", 1, nil), ("ids", 4, nil),
        ]),
        Box(code: "alliance-smuggler", product: "Alliance Smuggler", rulebook: "alliance-smuggler-rules-sheet.pdf", spanishRulebook: nil, cards: "Smuggled Supplies, Heart of Freedom, Self-Defense, Smuggler's Tricks", items: [
            ("figures", 1, nil), ("deployment", 3, nil), ("command", 4, nil), ("side", 1, nil), ("skirmish", 2, nil),
        ]),
        Box(code: "bantha-rider", product: "Bantha Rider", rulebook: "bantha-rider-rules-sheet.pdf", spanishRulebook: nil, cards: "Crush, Opportunistic, Jundland Terror ×2, Parting Blow ×2", items: [
            ("figures", 1, nil), ("deployment", 2, nil), ("command", 6, nil), ("agenda", 3, nil), ("skirmish", 2, nil), ("reward", 1, nil),
        ]),
        Box(code: "boba-fett", product: "Boba Fett", rulebook: "boba-fett-rules-sheet.pdf", spanishRulebook: nil, cards: "Capture the Weary, Jump Jets, Mandalorian Tactics", items: [
            ("figures", 1, nil), ("deployment", 2, nil), ("command", 3, nil), ("agenda", 3, nil), ("skirmish", 2, nil), ("condcards", 1, nil),
        ]),
        Box(code: "bossk", product: "Bossk", rulebook: "bossk-rules-sheet.pdf", spanishRulebook: nil, cards: "Disorient, Grisly Contest, Trandoshan Terror, Wild Attack", items: [
            ("figures", 1, nil), ("deployment", 2, nil), ("command", 4, nil), ("agenda", 3, nil), ("skirmish", 2, nil),
        ]),
        Box(code: "bt-1-and-0-0-0", product: "BT-1 and 0-0-0", rulebook: "bt-1-and-0-0-0-rules-sheet.pdf", spanishRulebook: nil, cards: "Eerie Visage, Ballistics Matrix, Terminal Protocol, Shared Experience, Brace for Impact", items: [
            ("figures", 2, nil), ("deployment", 3, nil), ("agenda", 3, nil), ("condcards", 1, nil), ("command", 5, nil), ("skirmish", 2, nil),
        ]),
        Box(code: "captain-terro", product: "Captain Terro", rulebook: "captain-terro-rules-sheet.pdf", spanishRulebook: nil, cards: "Cavalry Charge, Feral Swipes, Battlefield Awareness", items: [
            ("figures", 1, nil), ("deployment", 3, nil), ("agenda", 3, nil), ("condcards", 1, nil), ("command", 3, nil), ("skirmish", 2, nil),
        ]),
        Box(code: "chewbacca", product: "Chewbacca", rulebook: "chewbacca-rules-sheet.pdf", spanishRulebook: nil, cards: "Wookiee Rage ×2, Roar, Hold Ground, Adrenaline, Debts Repaid", items: [
            ("figures", 1, nil), ("deployment", 1, nil), ("command", 6, nil), ("side", 1, nil), ("skirmish", 2, nil), ("reward", 1, nil),
        ]),
        Box(code: "darth-vader", product: "Darth Vader", rulebook: "darth-vader-rules-sheet.pdf", spanishRulebook: nil, cards: "Regroup ×2, Close the Gap, Force Lightning, Lure of the Dark Side, Lord of the Sith", items: [
            ("figures", 1, nil), ("command", 6, nil), ("agenda", 3, nil), ("skirmish", 2, nil),
        ]),
        Box(code: "dengar", product: "Dengar", rulebook: "dengar-rules-sheet.pdf", spanishRulebook: nil, cards: "Ultimate Vengeance, Brace Yourself, Dangerous Bargains", items: [
            ("figures", 1, nil), ("deployment", 2, nil), ("command", 3, nil), ("agenda", 3, nil), ("skirmish", 2, nil),
        ]),
        Box(code: "echo-base-troopers", product: "Echo Base Troopers", rulebook: "echo-base-troopers-rules-sheet.pdf", spanishRulebook: nil, cards: "Against the Odds, Efficient Travel, Hit and Run", items: [
            ("figures", 2, nil), ("deployment", 3, nil), ("command", 3, nil), ("side", 1, nil), ("skirmish", 2, nil), ("ids", 4, nil),
        ]),
        Box(code: "emperor-palpatine", product: "Emperor Palpatine", rulebook: "emperor-palpatine-rules-sheet.pdf", spanishRulebook: nil, cards: "Unlimited Power, Officer's Training, Prepared for Battle, Corrupting Force, Dark Energy", items: [
            ("figures", 1, nil), ("deployment", 1, nil), ("agenda", 3, nil), ("condcards", 1, nil), ("command", 5, nil), ("power", 4, nil), ("skirmish", 2, nil),
        ]),
        Box(code: "ezra-bridger-and-kanan-jarrus", product: "Ezra Bridger and Kanan Jarrus", rulebook: "ezra-bridger-and-kanan-jarrus-rules-sheet.pdf", spanishRulebook: nil, cards: "Dying Lunge, Hour of Need, Second Chance, Protect the Old Ways, Learn by Example", items: [
            ("figures", 2, nil), ("deployment", 5, nil), ("command", 5, nil), ("side", 1, nil), ("skirmish", 2, nil), ("epilogue", 2, nil),
        ]),
        Box(code: "general-sorin", product: "General Sorin", rulebook: "general-sorin-rules-sheet.pdf", spanishRulebook: nil, cards: "Optimal Bombardment, Fuel Upgrade, Field Tactician", items: [
            ("figures", 1, nil), ("deployment", 2, nil), ("command", 3, nil), ("agenda", 3, nil), ("skirmish", 2, nil),
        ]),
        Box(code: "general-weiss", product: "General Weiss", rulebook: "general-weiss-rules-sheet.pdf", spanishRulebook: nil, cards: "Explosive Weaponry ×2, Overrun, Heavy Armor, New Orders, Endless Reserves", items: [
            ("figures", 1, nil), ("deployment", 2, nil), ("command", 6, nil), ("agenda", 3, nil), ("skirmish", 2, nil),
        ]),
        Box(code: "greedo", product: "Greedo", rulebook: "greedo-rules-sheet.pdf", spanishRulebook: nil, cards: "Stroke of Brilliance, In the Shadows, Primary Target", items: [
            ("figures", 1, nil), ("deployment", 2, nil), ("command", 3, nil), ("agenda", 3, nil), ("item", 1, nil), ("skirmish", 2, nil),
        ]),
        Box(code: "han-solo", product: "Han Solo", rulebook: "han-solo-rules-sheet.pdf", spanishRulebook: nil, cards: "Slippery Target ×2, Reposition, Inspiring Speech, Disable, I Make My Own Luck", items: [
            ("figures", 1, nil), ("deployment", 1, nil), ("command", 6, nil), ("side", 1, nil), ("skirmish", 2, nil), ("reward", 1, nil),
        ]),
        Box(code: "hera-syndulla-and-c1-10p", product: "Hera Syndulla and C1-10P", rulebook: "hera-syndulla-and-c1-10p-rules-sheet.pdf", spanishRulebook: nil, cards: "Evacuate, On a Mission, Take Position, Targeting Network, Advance Warning", items: [
            ("figures", 2, nil), ("deployment", 3, nil), ("command", 5, nil), ("side", 1, nil), ("skirmish", 2, nil),
        ]),
        Box(code: "hired-guns", product: "Hired Guns", rulebook: "hired-guns-rules-sheet.pdf", spanishRulebook: nil, cards: "Slippery Target ×2, Smuggled Supplies, Of No Importance", items: [
            ("figures", 2, nil), ("deployment", 3, nil), ("command", 4, nil), ("agenda", 3, nil), ("skirmish", 2, nil), ("reward", 1, nil), ("ids", 4, nil),
        ]),
        Box(code: "hondo-ohnaka", product: "Hondo Ohnaka", rulebook: "hondo-ohnaka-rules-sheet.pdf", spanishRulebook: nil, cards: "Worth Every Credit, Hostile Negotiation, Out of Time, Let's Make a Deal", items: [
            ("figures", 1, nil), ("deployment", 3, nil), ("command", 4, nil), ("agenda", 3, nil), ("skirmish", 2, nil), ("epilogue", 2, nil),
        ]),
        Box(code: "ig-88", product: "IG-88", rulebook: "ig-88-rules-sheet.pdf", spanishRulebook: nil, cards: "Repair ×2, Merciless ×2, Dirty Trick, Overdrive, Blaze of Glory", items: [
            ("figures", 1, nil), ("deployment", 1, nil), ("command", 7, nil), ("agenda", 3, nil), ("skirmish", 2, nil),
        ]),
        Box(code: "isb-infiltrators", product: "ISB Infiltrators", rulebook: "isb-infiltrators-rules-sheet.pdf", spanishRulebook: nil, cards: "Comm Disruption, Cut Lines, Data Theft, Strategic Shift", items: [
            ("figures", 2, nil), ("deployment", 3, nil), ("agenda", 3, nil), ("condcards", 1, nil), ("side", 1, nil), ("skirmish", 2, nil), ("command", 4, nil), ("reward", 2, nil), ("ids", 4, nil),
        ]),
        Box(code: "jabba-the-hutt", product: "Jabba the Hutt", rulebook: "jabba-the-hutt-rules-sheet.pdf", spanishRulebook: nil, cards: "Blood Feud, Shoot the Messenger, Assassinate", items: [
            ("figures", 1, nil), ("deployment", 3, nil), ("command", 3, nil), ("agenda", 3, nil), ("skirmish", 2, nil),
        ]),
        Box(code: "jawa-scavenger", product: "Jawa Scavenger", rulebook: "jawa-scavenger-rules-sheet.pdf", spanishRulebook: nil, cards: "Triangulate, Navigation Upgrade, Utinni!", items: [
            ("figures", 1, nil), ("deployment", 4, nil), ("agenda", 3, nil), ("reward", 1, nil), ("command", 3, nil), ("skirmish", 2, nil),
        ]),
        Box(code: "kayn-somos", product: "Kayn Somos", rulebook: "kayn-somos-rules-sheet.pdf", spanishRulebook: nil, cards: "Rank and File, Squad Swarm, Rally the Troops", items: [
            ("figures", 1, nil), ("deployment", 2, nil), ("command", 3, nil), ("agenda", 3, nil), ("skirmish", 2, nil),
        ]),
        Box(code: "lando-calrissian", product: "Lando Calrissian", rulebook: "lando-calrissian-rules-sheet.pdf", spanishRulebook: nil, cards: "Black Market Prices, Cheat to Win, Stall for Time, Tough Luck", items: [
            ("figures", 1, nil), ("deployment", 2, nil), ("side", 1, nil), ("skirmish", 2, nil), ("reward", 1, nil), ("condcards", 1, nil), ("command", 4, nil),
        ]),
        Box(code: "leia-organa", product: "Leia Organa", rulebook: "leia-organa-rules-sheet.pdf", spanishRulebook: nil, cards: "There Is Another, I Can Feel It, Behind Enemy Lines", items: [
            ("figures", 1, nil), ("deployment", 3, nil), ("command", 3, nil), ("side", 1, nil), ("skirmish", 2, nil),
        ]),
        Box(code: "luke-skywalker-jedi-knight", product: "Luke Skywalker, Jedi Knight", rulebook: "luke-skywalker-jedi-knight-rules-sheet.pdf", spanishRulebook: nil, cards: "Parry, Positioning Advantage, Blitz", items: [
            ("figures", 1, nil), ("deployment", 2, nil), ("command", 3, nil), ("side", 1, nil), ("skirmish", 2, nil),
        ]),
        Box(code: "luke-skywalker", product: "Luke Skywalker", rulebook: "luke-skywalker-rules-sheet.pdf", spanishRulebook: nil, cards: "Deflection ×2, Telekinetic Throw, Meditation, Knowledge and Defense, Son of Skywalker", items: [
            ("figures", 1, nil), ("reward", 1, nil), ("command", 6, nil), ("side", 1, nil), ("skirmish", 2, nil),
        ]),
        Box(code: "maul", product: "Maul", rulebook: "maul-rules-sheet.pdf", spanishRulebook: nil, cards: "Wreak Vengeance, Looking for a Fight, Face to Face, Deathblow, Chaotic Force", items: [
            ("figures", 1, nil), ("deployment", 1, nil), ("agenda", 3, nil), ("power", 4, nil), ("command", 5, nil), ("skirmish", 2, nil),
        ]),
        Box(code: "obi-wan-kenobi", product: "Obi-Wan Kenobi", rulebook: "obi-wan-kenobi-rules-sheet.pdf", spanishRulebook: nil, cards: "I Must Go Alone, A Powerful Influence, Force Surge", items: [
            ("figures", 1, nil), ("deployment", 3, nil), ("command", 3, nil), ("side", 1, nil), ("item", 1, nil), ("skirmish", 2, nil),
        ]),
        Box(code: "r2-d2-and-c-3po", product: "R2-D2 and C-3PO", rulebook: "r2-d2-and-c-3po-rules-sheet.pdf", spanishRulebook: nil, cards: "Hard to Hit, Single Purpose, Devotion, Terminal Network, Etiquette and Protocol", items: [
            ("figures", 2, nil), ("deployment", 3, nil), ("command", 5, nil), ("side", 1, nil), ("skirmish", 2, nil), ("condcards", 1, nil),
        ]),
        Box(code: "rebel-saboteurs", product: "Rebel Saboteurs", rulebook: "rebel-saboteurs-rules-sheet.pdf", spanishRulebook: nil, cards: "Collect Intel ×2, Hide in Plain Sight, Lock On, Change of Plans, Emergency Aid", items: [
            ("figures", 2, nil), ("deployment", 2, nil), ("command", 6, nil), ("side", 1, nil), ("skirmish", 2, nil), ("ids", 4, nil),
        ]),
        Box(code: "rebel-troopers", product: "Rebel Troopers", rulebook: "rebel-troopers-rules-sheet.pdf", spanishRulebook: nil, cards: "Reinforcements ×2, Grenadier, Provoke, Strength in Numbers, Focus", items: [
            ("figures", 3, nil), ("deployment", 2, nil), ("command", 6, nil), ("side", 1, nil), ("skirmish", 2, nil), ("ids", 4, nil),
        ]),
        Box(code: "royal-guard-champion", product: "Royal Guard Champion", rulebook: "royal-guard-champion-rules-sheet.pdf", spanishRulebook: nil, cards: "Parting Blow ×2, Counter Attack, Cripple, Bodyguard ×2, Flurry of Blades", items: [
            ("figures", 1, nil), ("deployment", 1, nil), ("command", 7, nil), ("agenda", 3, nil), ("skirmish", 2, nil),
        ]),
        Box(code: "sabine-wren-and-zeb-orrelios", product: "Sabine Wren and Zeb Orrelios", rulebook: "sabine-wren-and-zeb-orrelios-rules-sheet.pdf", spanishRulebook: nil, cards: "Escalating Hostility ×3, Veteran Instincts, Karabast!, Rebel Graffiti", items: [
            ("figures", 2, nil), ("deployment", 4, nil), ("command", 6, nil), ("side", 1, nil), ("skirmish", 2, nil), ("epilogue", 2, nil), ("power", 8, nil),
        ]),
        Box(code: "stormtroopers", product: "Stormtroopers", rulebook: "stormtroopers-rules-sheet.pdf", spanishRulebook: nil, cards: "Reinforcements ×2, Set For Stun, Stealth Tactics", items: [
            ("figures", 3, nil), ("deployment", 3, nil), ("command", 4, nil), ("agenda", 3, nil), ("skirmish", 2, nil), ("reward", 1, nil), ("ids", 4, nil),
        ]),
        Box(code: "the-grand-inquisitor", product: "The Grand Inquisitor", rulebook: "the-grand-inquisitor-rules-sheet.pdf", spanishRulebook: nil, cards: "Hunt Them Down, Deadly Precision, Force Rush", items: [
            ("figures", 1, nil), ("deployment", 2, nil), ("command", 3, nil), ("agenda", 3, nil), ("item", 1, nil), ("skirmish", 2, nil),
        ]),
        Box(code: "thrawn", product: "Thrawn", rulebook: "thrawn-rules-sheet.pdf", spanishRulebook: nil, cards: "Price of Glory, Induce Rage, Combat Resupply, Foresee", items: [
            ("figures", 1, nil), ("deployment", 3, nil), ("command", 4, nil), ("agenda", 3, nil), ("skirmish", 2, nil), ("epilogue", 2, nil), ("power", 8, nil),
        ]),
        Box(code: "wookiee-warriors", product: "Wookiee Warriors", rulebook: "wookiee-warriors-rules-sheet.pdf", spanishRulebook: nil, cards: "Parting Blow ×2, Wild Fury, Improvised Weapons", items: [
            ("figures", 2, nil), ("deployment", 3, nil), ("command", 4, nil), ("side", 1, nil), ("skirmish", 2, nil), ("ids", 4, nil),
        ]),
    ]

    private static let catalog = boxes + packs

    /// The guides of each big box. A figure pack only has its rules sheet.
    private static let guides: [String: [(item: String, es: String?, en: String?)]] = [
        "SWI01": [("learn", "swi01_aprende_a_jugar_es_print.pdf", "swi01_learn_to_play_v17.pdf"),
                  ("rules", "swi01_guia_referencia_es_print.pdf", "swi01_rules_reference.pdf"),
                  ("campaign", "SWI01ES_Campaign-Guide_ES_RED.pdf", "Imperial Assault- Guia de campaña    INGLES.pdf"),
                  ("skirmishguide", nil, "swi01_skirmish_guide_v6.pdf")],
        "SWI10": [("rulebook", "ffswi10d01_sombrasgemelas_reglas.pdf", "imperial_assault_twin_shadows_rulebook.pdf"),
                  ("campaign", "Sombras Gemelas escaneado con misiones.pdf", nil)],
        "SWI19": [("rulebook", "ffswi19d01_regresohoth_reglas.pdf", "return_to_hoth_rules.pdf"),
                  ("campaign", "Reglamento Regreso a Hoth completo.pdf", nil)],
        "SWI24": [("rulebook", "ffswi24d01_gambitobespin_reglas.pdf", "swi24_rulebook.pdf"),
                  ("campaign", "Reglamento gambito bespin completo.pdf", nil)],
        "SWI32": [("rulebook", "ffswi32d01_reinojabba_reglas.pdf", "jabbas_realm_rulebook.pdf"),
                  ("campaign", "Misiones Campaña - El Reino de Jabba.pdf", nil)],
        "SWI46": [("rulebook", "ffswi46d01_corazonimperio_reglas.pdf", "swi46_rulebook_nomissions.pdf"),
                  ("campaign", "Corazon del Imperio_reglamento.pdf", nil)],
        "SWI54": [("rulebook", "swi54_tiranos_de_lothal_reglamento.pdf", "swi54_rulebook_webcompressed.pdf"),
                  ("campaign", "reglamento tiranos de lothal.pdf", nil)],
    ]
    private static let everything = "all"
    /// Pieces with printed text, whose picture has a language.
    private static let lettered: Set<String> = Set(order.filter { kinds[$0]?.group == .cards || kinds[$0]?.group == .books } + ["mapsheet"])

    private var spanish: Bool { Bundle.main.preferredLocalizations.first?.hasPrefix("es") == true }

    /// The boxes marked in My Collection, or all of them when none is.
    private var mine: [Box] {
        let owned = Self.catalog.filter { store.db.owned.contains($0.product) }
        return owned.isEmpty ? Self.catalog : owned
    }

    private var pieces: [Piece] {
        let boxes = chosen == Self.everything ? mine : Self.catalog.filter { $0.code == chosen }
        var found: [String: Piece] = [:]
        for box in boxes {
            // A second copy of a box brings the same pieces again.
            let copies = max(store.db.copies(of: box.product), 1)
            for item in box.items {
                guard let kind = Self.kinds[item.id] else { continue }
                if var piece = found[item.id] {
                    piece.count = piece.count.map { $0 + (item.count ?? 0) * copies }
                    piece.note = nil
                    piece.names = nil
                    found[item.id] = piece
                } else {
                    found[item.id] = Piece(item: item.id, kind: kind, count: item.count.map { $0 * copies },
                                           note: copies > 1 ? nil : item.note, box: box.code,
                                           names: item.id == "command" ? box.cards : nil)
                }
            }
        }
        // Guides are different documents in every box, so they are never added up.
        let books = boxes.flatMap { box -> [Piece] in
            let list = Self.guides[box.code] ?? (box.rulebook.isEmpty ? [] : [("rulesheet", nil, box.rulebook)])
            return list.compactMap { guide in
                guard let kind = Self.kinds[guide.item] else { return nil }
                return Piece(item: guide.item, kind: kind, box: box.code, guide: (guide.es, guide.en))
            }
        }
        return Self.order.compactMap { found[$0] } + books
    }

    /// The document of a guide in the language of the interface, or in the other one if that is all there is.
    private func document(of piece: Piece) -> (record: PDFRecord, spanish: Bool)? {
        guard let guide = piece.guide else { return nil }
        let choices = [(guide.es, true), (guide.en, false)]
        for (name, isSpanish) in spanish ? choices : choices.reversed() {
            if let name, let record = store.db.documents.first(where: { $0.name == name }) { return (record, isSpanish) }
        }
        return nil
    }

    var body: some View {
        let pieces = pieces
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                header
                ForEach(Group_.allCases.filter { group == nil || group == $0 }, id: \.self) { section in
                    let items = pieces.filter { $0.kind.group == section }
                    if !items.isEmpty {
                        Text(section.title).sectionTitle()
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 210), spacing: 12, alignment: .top)], spacing: 12) {
                            ForEach(items) { cell($0) }
                        }
                    }
                }
            }
            .padding()
        }
        .sheet(item: $enlarged) { enlargement($0) }
        .sheet(item: $reading) { record in
            VStack(spacing: 8) {
                PDFReader(url: store.pdfURL(record))
                Button("Done") { reading = nil }.keyboardShortcut(.cancelAction)
            }
            .padding()
            .frame(width: 900, height: 700)
        }
    }

    @ViewBuilder private var header: some View {
        HStack(spacing: 12) {
            Picker("Box", selection: $chosen) {
                Text("All my boxes and packs").tag(Self.everything)
                SwiftUI.Section("Boxes") { choices(Self.boxes) }
                SwiftUI.Section("Ally packs") { choices(packs(ofType: "Ally Pack")) }
                SwiftUI.Section("Villain packs") { choices(packs(ofType: "Villain Pack")) }
            }
            .fixedSize()
            Spacer()
            if let record = rulebook {
                Button { reading = record } label: { Label("Open the Rulebook", systemImage: "book") }
            }
        }
        Segments(title: "Type", selection: $group, options: [(nil, "Everything")] + Group_.allCases.map { (Optional($0), LocalizedStringKey($0.title)) })
        if chosen == Self.everything {
            Text("Total of \(mine.count) boxes and packs. Those marked in My Collection count; with none marked, all of them.")
                .font(Theme.caption).foregroundStyle(.secondary)
        } else if let box = Self.catalog.first(where: { $0.code == chosen }), store.db.copies(of: box.product) > 1 {
            Text("Quantities for your \(store.db.copies(of: box.product)) copies.")
                .font(Theme.caption).foregroundStyle(.secondary)
        }
    }

    private func choices(_ boxes: [Box]) -> some View {
        ForEach(boxes, id: \.code) { Text(term($0.product)).tag($0.code) }
    }

    private func packs(ofType type: String) -> [Box] {
        let names = Set(store.catalog.products.filter { $0.type == type }.map(\.name))
        return Self.packs.filter { names.contains($0.product) }.sorted { term($0.product) < term($1.product) }
    }

    private var rulebook: PDFRecord? {
        guard let box = Self.catalog.first(where: { $0.code == chosen }) else { return nil }
        let name = (spanish ? box.spanishRulebook : nil) ?? box.rulebook
        return store.db.documents.first { $0.name == name }
    }

    /// The picture in the language of the interface, and whether it had to be the English one.
    private func picture(_ piece: Piece) -> (image: NSImage, english: Bool)? {
        if spanish, let image = store.component("\(piece.box)/es/\(piece.item)") { return (image, false) }
        guard let image = store.component("\(piece.box)/\(piece.item)") else { return nil }
        return (image, spanish && Self.lettered.contains(piece.item))
    }

    /// The pictures have no paper behind them, so they sit straight on the dark panel.
    private func artwork(_ image: NSImage) -> some View {
        Image(nsImage: image).resizable().interpolation(.high).scaledToFit().padding(6)
            .frame(maxWidth: .infinity)
    }

    private func cell(_ piece: Piece) -> some View {
        let document = document(of: piece)
        return Button { if let document { reading = document.record } else { enlarged = piece } } label: {
            VStack(alignment: .leading, spacing: 6) {
                if let picture = picture(piece) {
                    artwork(picture.image).frame(height: 150).accessibilityHidden(true)
                }
                HStack(alignment: .firstTextBaseline) {
                    Text(String(localized: piece.kind.name)).font(Theme.display(15))
                    Spacer(minLength: 4)
                    if let count = piece.count {
                        Text(verbatim: "× \(count)").font(Theme.display(17)).foregroundStyle(Theme.accent)
                    }
                }
                if piece.guide != nil, chosen == Self.everything, let box = Self.catalog.first(where: { $0.code == piece.box }) {
                    Text(term(box.product)).font(Theme.caption).foregroundStyle(.secondary)
                }
                if let document {
                    if document.spanish != spanish {
                        Text(document.spanish ? "In Spanish" : "In English").font(Theme.caption).foregroundStyle(.secondary)
                    }
                } else if picture(piece)?.english == true {
                    Text("Picture in English").font(Theme.caption).foregroundStyle(.secondary)
                }
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .background(.black.opacity(0.35), in: .rect(cornerRadius: 8))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .help(use(of: piece) ?? "")
    }

    private func use(of piece: Piece) -> String? {
        let lines = [piece.note, piece.kind.use].compactMap { $0 }.map { String(localized: $0) } + [piece.names].compactMap { $0 }
        // What one box holds says nothing about the total of several.
        let shown = chosen == Self.everything ? lines.filter { _ in piece.item != "dice" } : lines
        return shown.isEmpty ? nil : shown.joined(separator: " ")
    }

    private func enlargement(_ piece: Piece) -> some View {
        VStack(spacing: 12) {
            Text(String(localized: piece.kind.name)).starTitle(21)
            if let picture = picture(piece) {
                artwork(picture.image).frame(maxHeight: .infinity)
            }
            if let count = piece.count { Text(verbatim: "× \(count)").font(Theme.display(19)).foregroundStyle(Theme.accent) }
            if let use = use(of: piece) {
                Text(use).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            }
            Button("Done") { enlarged = nil }.keyboardShortcut(.cancelAction)
        }
        .padding()
        .frame(width: 640, height: 600)
    }
}
