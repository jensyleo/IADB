# Changelog

All notable changes to **IADB**. Format based on
[Keep a Changelog](https://keepachangelog.com/); this project follows
[Semantic Versioning](https://semver.org/).

## [Unreleased]

## [1.5.0] - 2026-12-30

### Added
- "Box of the Mission" ambience, now the default: the cover picture of the mission's box, from your data folder.
- A game logo placed at `branding/logo.png` in your data folder replaces the app name; data folders and backups carry it.

### Changed
- New lettering: DIN Alternate and Palatino. The figure cards on the table keep Libre Franklin and Star Jedi.
- Cut-corner buttons, steel plates for the hero values, and "End Round" in red.

## [1.4.1] - 2026-12-30

### Changed
- New app icon: a holographic game table with a miniature and dice.

## [1.4.0] - 2026-12-29

### Added
- Export Data lets you choose what goes into the backup, with the size of each part.

### Changed
- Loading a data folder only replaces what it holds.

## [1.3.0] - 2026-12-29

### Added
- Settings → Audio: looping music and sounds for dice, hero damage, a wounded hero and a new round, from your own files. Off by default.

## [1.2.0] - 2026-12-29

### Added
- Go menu: Campaign, 3D Library, Dice, Components and Resources.
- 3D Library: painted figures (OBJ models with their picture), marked in the list and filtered by finish.
- 3D Library: add your STL or OBJ files, sorted into miniatures, vehicles, scenery and others, and turn, zoom and move them on screen.
- 3D Library: filter by category (now with parts and bases) and by game box, with the pieces of each set grouped together.
- Settings → Data → Data Location: keep the data on another disk or a NAS, with the progress of the copy and a button to cancel it. If it cannot be reached, IADB says so and writes nothing.
- Components: pictures without a paper panel behind them, and the guides of every box and figure pack, which open from there.
- Background pictures use English file names ("Map - …", "Box - …", "Cover - …"), shown in the app's language.

### Fixed
- macOS Game Mode no longer turns on, with its notice, when IADB is in full screen.

## [1.1.0] - 2026-12-25

### Added
- Campaign screen: heroes with their cards, experience and credits, the Empire and the results of the missions, kept between games, with no limit of missions.
- Finish Mission from the table records the winner, notes and rewards; New Game warns about an unrecorded mission.
- Mission Guide: opens your campaign guide at the pages that name the mission.

### Changed
- Menus, alerts, lists and small print use the app's lettering instead of the system font.

### Fixed
- Aurebesh: the table's buttons are no longer cut short.

## [1.0.0] - 2026-12-25

### Changed
- My Collection is a display case: every box and pack with its picture, lit when you have it, with a count for each kind and a filter for what is missing.
- You can record several copies of the same box or pack, and Components counts the pieces of every copy.
- Components lists the dice pack.
- Tokens and Conditions explains the four kinds of terrain.
- Resources shows the links as cards by category, in the language of the app, and links can be added. The web sources are listed in the Help.
- Screens that sort the whole library no longer freeze for seconds.
- Rulebooks, Manuals by Box and the folders also show covers, and "One version of each" works on every one of them.
- The hero panel can be hidden to give the player mat the whole table.
- A new game can pick the mission card and the Imperial class; the table shows the mission card.
- A hero's cards can be reordered by dragging them.
- A document's file can be replaced.
- Spanish attribute and condition names follow the official rules (Fortaleza, Percepción, Hemorragia, incremento).
- A card's sheet shows its text, which can be corrected.
- Game table layouts: save the panels, their sizes and the player mat under a name.
- Tiles are shown at the size they are drawn, so large scans stay quick.
- Fixed: browsing the cards filled several gigabytes of memory and froze the app.
- A hero's cards can be laid out on a player mat, taken from the "mats" folder of the library.
- All Documents shows the covers, grouped by box; a document opens over the whole window.
- The collection shows how many units you have, and asks before emptying a group.
- Marking the core box also marks the Luke Skywalker and Darth Vader packs that come in it.

### Added
- The Resources page lists the websites the content comes from.
- Cards added by hand can lend surge abilities, make Pierce useless and be limited to certain figures or traits.
- "Resolve attack" takes the spent Power tokens, and the attacker's Focused and Hidden, off the figures on the table; in the roller it also applies the damage, conditions and recovery. Enemies on the table can be chosen as attacker or defender. Bleeding, becoming wounded and exhausting the cards used are applied too.
- Rerolls of the chosen cards count on their own, defenders turn blocks and evades when it helps, and Overload lets each surge ability be used twice.
- Rerolls in the calculator, on both sides, and the surge abilities printed on hero sheets and Imperial class cards.
- The calculator can save an attack and set it side by side against another: cards, dice, figures and the chance of each amount of damage.
- The surge abilities of the chosen cards: each roll spends the surges on their best use, the calculator shows how often each one is used, and any of them can be left out. They come from `surges` in `dice.json`.
- Choose the attacker, the weapon used and the defender in the dice roller and calculator: dice and the fixed bonuses printed on the cards apply on their own, optional defenses are ticked, and conditions, Power tokens and other figures' abilities can be added. The chosen cards are shown, and a click enlarges them. An optional house rule in Settings lifts the Power token limits. A `dice.json` entry may leave out what its card does not have. Conditions and Power tokens are picked by their tokens, every card in a list or a choice shows its picture, and only what could be in play for that figure is offered to add. It all comes from `dice.json` in your library. Weapons a hero takes at the table are listed first, including the ones that roll the hero's attribute dice.
- Rubble and energy shield tokens, with a counter on the sheet of the hero who uses them.
- Condition and power tokens are drawn like the cardboard ones, and larger on their page.
- Dice page: a roller that throws the chosen dice and applies the defense; attack odds calculator, comparison of every group of one to three attack dice, and the faces of the six dice with notes on each. Faces are shown as solid dice, with your own face pictures if the library has them.
- Components page: what the Core Box, the six big expansions and the 42 ally and villain packs hold, with quantities and use, one at a time or added up over your collection; pieces enlarge and the rulebook or rules sheet opens from the page.
- Each map tile shows its code: number and face, such as 05A.
- The Heroes page can be searched, filtered by box and sorted by name, box, health, endurance or speed.
- Skirmish maps have their own page under Tiles and Maps and no longer appear among the cards.
- Rulebooks and Manuals by Box can be filtered by box, document and game mode, and reduced to one version of each.
- Resting the pointer on an ability in the team view shows its name, cost and wording.
- Each hero ability can carry a Spanish name and wording, shown when the interface is in Spanish.
- Words the app or the catalog adds to card names (Wounded, Elite, Campaign, Skirmish, condition names) follow the language of the interface.
- Hero abilities read from the sheet on this Mac, correctable by hand, shown on the hero's screen and as buttons in the team view; each can be marked as used until the round ends.
- Permanent bonuses written on a hero's cards ("+2 Health", "Apply +1 Speed to your hero") raise speed, endurance and health on their own, showing where each point comes from. Conditional powers are left to the player.
- Strength, insight and tech dice, read from the hero sheet, changeable on the hero's screen and shown in the team view.
- One naming standard for documents: box, document, detail and language.
- A hero's screen shows damage and strain beside the editable speed, endurance and health; meters are more compact. The team view shows speed, endurance and health too.
- Searchable catalog of components, products and links, imported from your own JSON files.
- Read whole PDF documents inside the app.
- Game table: hero sheets that prepare themselves, wounded side, rest, end of round, enemies with their deployment card and a new game screen.
- Team view for up to five heroes and three allies that share the room according to how many are in play, hero sheets and cards in their printed proportions, an English or Spanish interface chosen in the app, with condition and power tokens, editable hero limits, grouped sidebar, document properties with automatic classification, favorites and own or smart folders, own collection with an "only mine" filter, hero, figure, tile and token pages, an Imperial table, and card choices limited to what each side may use.
- One import for files and folders (images, PDFs and catalog data), with drag and drop.
- Card gallery for the catalog.
- Card filters by box, pack, type, faction, hero, deck or tier, trait and rank, in collection order.
- Import a folder of your own images, matched to the catalog by file name.
- Fill in a card from the catalog while cutting it out or editing it.
- PDF import, card cropping and on-device text recognition.
- Card library with search, categories and back sides.
- Game table with players, card states, counters, enemies and objectives.
- Sci-fi visual style: grid backdrop, cut-corner panels, category colors, character portrait and category tabs.
- Character attributes (speed, endurance, health) and conditions.
- English and Spanish interface, Help window, About panel, uninstaller and app icon.
- Space-opera look: star-field backdrop, gold and hologram-blue palette, Libre Franklin lettering (SIL OFL), optional film-logo font from the library's `fonts` folder.
- Ambience setting: six animated scenes, a hyperspace jump between rounds, and your own pictures from the library's `backgrounds` folder.
- Space battle and game gallery scenes, adjustable panel opacity, and Aurebesh as a language when its font is installed.
- The game gallery has its own folder, included in exported data, and its contents and pace are configurable.
- Game log of the table, resizable and hideable panels, Go and Game menus with shortcuts, an About window and Show in Finder.
- Settings open over the main window with Done and Esc; every dialog closes with Esc; Delete removes a document after asking.
- Each language covers the whole interface: Aurebesh reaches buttons, pop-ups, lists and dialogs, and Spanish names boxes, packs and traits.
- Game table: the buttons read as actions (Activate, Wound) until pressed, the mission name has a label, the allies column no longer gets cut off and unique characters lose the "(Elite)" mark.
- Game table: with many figures the tiles turn compact, so five heroes and three allies are on screen without scrolling.
- Game table: Find Card (⌘F) searches the whole library by name, hero, box, type or tag, shows the card large and hands it to a hero who may use it.
- Card text can be read on this Mac (Settings ▸ Data), with progress and stop, and a new Ability filter finds rules words in English and Spanish.
- Data settings: export everything to a folder, erase it, and load it back.
- Ally cards are larger and sit above their counters, like a hero sheet.
- Controls that cannot act are greyed out; reading pages get a calmer backdrop; the Empire table says when it has no enemies.

### Fixed
- The folders in the sidebar no longer show through the language menu and the buttons below them.
