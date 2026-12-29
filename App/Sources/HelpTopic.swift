//
//  HelpTopic.swift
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

/// One page of the Help window.
struct HelpTopic: Identifiable, Hashable {
    let id: String
    let title: String
    let symbol: String
    let paragraphs: [String]

    func matches(_ query: String) -> Bool {
        let needle = query.trimmingCharacters(in: .whitespaces)
        return needle.isEmpty || ([title] + paragraphs).contains { $0.localizedStandardContains(needle) }
    }
}

enum HelpLibrary {
    static let topics: [HelpTopic] = [
        HelpTopic(id: "start", title: String(localized: "Getting Started"), symbol: "sparkles", paragraphs: [
            String(localized: "IADB replaces the physical cards of a board game with a digital table. It ships with no game content: you bring your own documents."),
            String(localized: "Import a PDF, cut out its cards, then add players on the Game Table and give each one their cards.")]),
        HelpTopic(id: "cards", title: String(localized: "Importing and Cutting Cards"), symbol: "crop", paragraphs: [
            String(localized: "Open All Documents, press Import PDF and select one or more files. Password-protected files cannot be imported."),
            String(localized: "Pick a page, drag over a card, give it a name and category or press Choose from Catalog, then press Save Card. Its text is read on this Mac so you can search for it.")]),
        HelpTopic(id: "table", title: String(localized: "Game Table"), symbol: "rectangle.3.group", paragraphs: [
            String(localized: "Press New Game and choose up to five heroes. The team view shows them with up to three allies; with fewer in play, the tiles grow. Press a name for the detail. Add Card only offers what that hero may use."),
            String(localized: "Rest recovers strain, Wound turns the sheet over and End Round readies exhausted cards. Allies and enemies come with their deployment card."),
            String(localized: "Empire at the bottom opens the Imperial table: class deck, agenda cards, figures, experience, influence and threat."),
            String(localized: "A hero's permanent bonuses, such as +2 Health on an armor, are added when the card is given and removed with it; the hero's screen says where each point comes from. Conditional powers are not added: change those with the buttons. Strength, insight and tech dice come from the hero sheet: click a die to remove it, or press plus to add one.")]),
        HelpTopic(id: "abilities", title: String(localized: "Hero Abilities"), symbol: "bolt", paragraphs: [
            String(localized: "The abilities printed at the top right of a hero sheet are read on this Mac, without any outside service or network. They are read when the hero enters the game, and both sides of the sheet keep their own."),
            String(localized: "The hero's screen lists them in full, with their cost: action and strain. In the team view press a name to see one; on a crowded table the lightning button lists them all."),
            String(localized: "Press the name of an ability to mark it as used. The mark is cleared when the round ends."),
            String(localized: "Reading is not perfect: symbols printed inside the text may show as ◇ or as digits. Press Correct to compare with the printed box and fix names, text and cost, to add or delete abilities, or to read them again. What you write is kept with your data and exported with it."),
            String(localized: "Sheets are printed in one language. Write the Spanish name and wording under Correct to see them in Spanish; until then the text is marked as missing. Reading a sheet again keeps what you wrote. A custom sheet with another layout may not be read: write its abilities under Correct.")]),
        HelpTopic(id: "documents", title: String(localized: "Document Names"), symbol: "textformat", paragraphs: [
            String(localized: "Documents are named Box — Document — Detail (language), for example the Rules Reference of the Core Box. The file name stays under each entry. To change a name, correct the document's box, type or language in its properties."),
            String(localized: "Rulebooks and Manuals by Box can be narrowed by box or pack, by document, by game mode and by language and origin. One Version of Each leaves a single file of every document: the one in your language, then the official one. Clear Filters shows everything again.")]),
        HelpTopic(id: "collection", title: String(localized: "Your Collection"), symbol: "books.vertical", paragraphs: [
            String(localized: "Press Import Files, or drop files and folders on the window, to add card images, PDFs and catalog folders. Images are matched to the catalog by file name and anything already imported is skipped."),
            String(localized: "In Settings ▸ Data, Read Card Text reads what every card says, on this Mac. After that you can search by any word and filter by ability; dice and symbols are not read."),
            String(localized: "A catalog folder holds JSON files in the imperial-assault-data layout and an optional resources.json with your links."),
            String(localized: "Heroes, Figures, Tiles and Maps, and Tokens and Conditions are reference pages. Skirmish maps have their own page under Tiles and Maps. Components lists what every box and pack holds, one at a time or all yours together; click a piece to enlarge it. In My Collection, mark the boxes and packs you have to show only those. Resources keeps useful links at hand, and you can add your own.")]),
        HelpTopic(id: "dice", title: String(localized: "Dice"), symbol: "die.face.5", paragraphs: [
            String(localized: "Roller: throw the dice you chose instead of physical ones. Click a die to roll only that one again; the result already applies the defense."),
            String(localized: "Calculator: choose the attack and defense dice, the distance to the target and Pierce, and read the chance to hit and to do each amount of damage. Compare with another attack saves the current one and sets it side by side with the next one you prepare."),
            String(localized: "An attack misses when it does not have enough accuracy or the white die shows a dodge. Each evade cancels one surge and each block one damage."),
            String(localized: "Combinations compares every group of one, two or three attack dice against the defense dice you choose. Faces and Analysis shows the six faces of each die and what it is good for."),
            String(localized: "Attacker and Defender: choose who attacks, the weapon used and who defends. Their dice are placed for you and the fixed bonuses printed on the cards apply on their own. Tick the optional defenses you use, add conditions, one Power token a side (Settings has a house rule to lift the token limits), and abilities of other figures. The surge abilities of the chosen cards are listed: surges are spent on the best ones, and clicking one leaves it out. The calculator counts the rerolls of the chosen cards and lets you add more: each die once, the attacker first."),
            String(localized: "Add another attack bonus and Add another defense offer command cards and abilities of other figures, only to those who may use them. The card says when it applies: that you decide."),
            String(localized: "Resolve attack, in the Roller, applies a throw to the figures on the table: damage and harmful conditions to the defender; recovered damage and strain, conditions and tokens to the attacker. It also takes off what was spent, gives a bleeding attacker its strain, turns a hero at full damage to the Wounded side and exhausts the cards that ask for it. In the Calculator it only takes off what was spent and exhausts the cards. Blast, Cleave and other effects on further figures are yours to apply.")]),
        HelpTopic(id: "panels", title: String(localized: "Panels and Shortcuts"), symbol: "keyboard", paragraphs: [
            String(localized: "Drag the thin bar between two panels to resize them. The sizes are remembered; View ▸ Reset Panel Sizes brings back the original ones."),
            String(localized: "View ▸ Side Panel (⌥⌘S) and View ▸ Game Log (⌘L) show or hide those panels. The log writes down rounds, damage, conditions and who joins or leaves; you can copy or clear it."),
            String(localized: "⌘1 to ⌘9 and ⌘0 go to the sections of the sidebar, ⌘E ends the round, ⌘F finds any card and ⌘I imports files."),
            String(localized: "⌘, opens the settings and ⌘? this help. Done or Esc closes a window that sits on top; on the table, Esc goes back to the team."),
        ]),
        HelpTopic(id: "transfer", title: String(localized: "Export, Load and Erase Data"), symbol: "externaldrive", paragraphs: [
            String(localized: "IADB ships empty. Your cards, documents, pictures, fonts and game live only on this Mac, and a data folder moves them as one."),
            String(localized: "1. Open Settings (⌘,) and choose the Data tab. Note how many cards and documents you have."),
            String(localized: "2. Press Export Data, tick the parts to keep, choose a place outside the app, and wait for the confirmation."),
            String(localized: "3. To start over, press Erase All Data and confirm. The data goes to the Trash and the app is left empty."),
            String(localized: "4. Press Load Data Folder and choose the folder you exported. Check that the counts match the ones you noted."),
            String(localized: "Never publish or share a data folder: it holds your own copies of protected material.")]),
        HelpTopic(id: "sources", title: String(localized: "Sources"), symbol: "link", paragraphs: [
            String(localized: "The websites the content gathered for IADB comes from. The art and texts of the game belong to their owners.")]),
        HelpTopic(id: "data", title: String(localized: "Your Files and Privacy"), symbol: "lock.shield", paragraphs: [
            String(localized: "Your data stays in Application Support, or in the folder you choose in Settings, which can be on a NAS. IADB sends nothing over the network."),
            String(localized: "You are responsible for having the right to use the documents you import.")])
    ]
}
