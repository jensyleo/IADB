# IADB

A native macOS app that turns the cards of a physical board game into a digital
game table. Import your own PDFs, cut out the cards, and run the session from
your Mac.

IADB ships with **no game content**. It is an unofficial fan project, not affiliated with or endorsed by Lucasfilm,
Disney, Asmodee or Fantasy Flight Games; their names and trademarks belong to them.
You are responsible for having the right to use the documents you import.

Requires macOS 15 or later. English and Spanish.

![Game table](docs/screenshots/game-table.png)

![Dice calculator](docs/screenshots/dice.png)

![Card browser](docs/screenshots/cards.png)

*Screenshots taken with a made-up demo library: no game material.*

## Install

Download the `.dmg` or `.zip` from [Releases](https://github.com/jensyleo/IADB/releases/latest) and drag IADB to
Applications. The app is ad-hoc signed and not notarized: the first time, allow it in
System Settings → Privacy & Security → Open Anyway.

## Features

- Import PDFs, browse page thumbnails and cut out individual cards.
- On-device text recognition (English and Spanish) and accent-insensitive search.
- Catalog of components, products and links, imported from your own JSON files (the app ships none).
- Game table with players, card states, counters, round, threat, enemies and objectives.
- Campaigns: heroes, rewards, Empire and mission results kept between games, and each mission looked up in your own campaign guide.
- 3D library for your own STL files: viewer, categories, filter by game box and the pieces of each set together.
- Looping music and sounds for dice, hero damage, a wounded hero and a new round, from your own files; off by default.
- Everything is stored locally; no network access.

## Your data

IADB is published **empty**: the repository and the releases hold the program only. Cards, rulebooks, PDFs, maps,
box art and fan fonts are never part of them. Everything you add stays in `~/Library/Application Support/IADB`, or in the folder or NAS you pick under Settings → Data,
and can be moved as one *data folder*.

**Change Location…** copies the data to the chosen disk or NAS, shows how far the copy is and can cancel it. A large library takes hours over Wi-Fi; keep IADB open until it ends. If the location cannot be reached, IADB says so and writes nothing.

### Export, erase and load, step by step

1. Open **Settings** (`⌘,`), choose the **Data** tab and note the number of cards and documents.
2. Press **Export Data…**, tick the parts to keep, press **Continue…** and pick a place outside the app and outside any Git repository. Wait for the confirmation.
3. Press **Erase All Data…** and confirm. The data moves to the Trash and the app is left empty.
4. Press **Load Data Folder…** and choose the folder from step 2.
5. Check that the counts match step 1, then open the Game Table: the game in progress is back.

Empty the Trash only after step 5. A data folder holds your own copies of protected material: do not share it.

A data folder contains `library.json`, `catalog.json`, `cards/`, `pdf/`, `tiles/`, `tokens/`, `fonts/`,
`backgrounds/`, `gallery/`, `components/`, `mats/`, `models/`, `audio/` and `dice.json`.

### Before publishing changes

`Scripts/check-publishable.sh` fails if Git would pick up any document, picture, font or archive other than the
app's own icon and bundled open font.

## Build

Requires Xcode and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```bash
xcodegen generate
xcodebuild -project IADB.xcodeproj -scheme IADB test
swift test --package-path IADBCore
Scripts/package-release.sh
```

## Layout

| Path | Contents |
|---|---|
| `App/` | SwiftUI app and resources |
| `IADBCore/` | Models and PDF cropping, with tests |
| `Tests/` | App storage tests |
| `Scripts/` | Icon generation and release packaging |

## Fonts

The lettering is DIN Alternate and Palatino, which come with macOS; the figure cards on the table use [Libre Franklin](https://fonts.google.com/specimen/Libre+Franklin), bundled under the SIL Open Font License 1.1, and their headings switch to Star Jedi when `Starjedi.ttf` is in your data folder's `fonts` (not distributed with IADB). The game logo appears instead of the app name only when you put it at `branding/logo.png` in your data folder; IADB does not include it.

## Ambience

The default, "Box of the Mission", shows the art of `backgrounds/Cover - <box>.jpg` for the mission being played (the Core Set cover otherwise), and the drawn starfield when there is no such picture.

Seven animated scenes drawn by the app (deep space, space battle, Hoth, Bespin, Tatooine, Coruscant, Lothal) can be
chosen in Settings, and a gallery shows the heroes and pictures of your own library.
The gallery has its own `gallery` folder, and you choose what else it shows and for how long.
Putting an Aurebesh font (`AurebeshAF-Canon.otf`, by AurekFonts, CC0) in the library's `fonts` folder adds Aurebesh
to the language picker; IADB does not include it.
Pictures placed in the library's `backgrounds` folder can be used instead; IADB ships none.

## Audio

Put music in `audio/music` and sounds in `audio/effects` inside the library (MP3, M4A, WAV, AAC or AIFF), then turn them on and pick each sound in Settings → Audio. IADB ships no audio.

## Dice

The Dice page rolls dice in place of the physical ones, works out the exact odds of an attack (dice, distance, Pierce and surge abilities), compares two attacks side by side and every group of one to three attack dice, and shows the six faces of each die drawn with the app's own symbols. To show pictures of the real dice instead, put one PNG per face in `components/dice` inside the library, named `red-1.png` to `red-6.png` and so on, in the order the page lists them. A document in your library whose name mentions dice can be opened from that page. You can also choose who attacks, the weapon used and who defends. Their dice are placed for you, the fixed bonuses printed on their cards apply on their own, and you tick the optional defenses you use, set conditions and one Power token a side (a house rule in Settings lifts the limit of two held and one spent), and add abilities of other figures. The surge abilities of the chosen cards are spent on their best use for each roll, and you can leave any of them out. The calculator counts the rerolls of the chosen cards, and you can add more; each side rerolls what suits it, the attacker first. A defender who may turn blocks and evades into each other does so when it helps. When a figure on the table attacks or defends, "Resolve attack" takes what the attack used off it; in the roller it also puts the damage and conditions on the defender, and gives the attacker what it recovers or gains. A bleeding attacker takes its strain, a hero at full damage turns wounded, and cards that have to be exhausted are exhausted. Blast, Cleave and other effects on further figures are applied by hand. All of this comes from `dice.json` in your library, keyed by card: `attack` and `defense` (die colours), `melee`, `trial` for weapons that roll a hero's attribute dice, and `effects`, each with the side that uses it, its kind (`fixed`, `optional`, `friend` or `note`), its names and conditions in English and Spanish, and what it adds (also `reroll`, `blockToEvade`, `evadeToBlock` and `overload`, `noPierce`, `surges` lent to the attack and `only` for the figures or traits that may use it, and `exhausts`); and `surges`, each with its `cost`, `damage`, `pierce`, `accuracy`, `dodge`, `hidden`, `melee`, `optional` and words in `en` and `es`.

The Components page lists what every box and ally or villain pack holds. To show pictures, put them in `components/<box code>` inside the library (`SWI01` for the Core Box, and for a pack its name in lowercase with hyphens, such as `darth-vader`), named by piece, such as `doors.png` or `agenda.png`; Spanish ones go in an `es` folder inside it. It also lists the guides and rules sheets of each box and pack that your library holds under their published file names, and opens them.

Drokkatta and Saska Teft get a counter on their sheet for their rubble and energy shield tokens; their pictures are `components/rubble.png` and `components/energy-shield.png`.

## 3D Library

Add your own STL files, or OBJ files with a PNG or JPEG picture of the same name (painted figures), to turn, zoom and move them on screen. They are kept in `models/<category>/<box>/<set>` inside the library; the box folder is left out when it is unknown. IADB ships no models.

## Hero abilities

The abilities on a hero sheet are read on the Mac from the sheet you imported; nothing is sent anywhere and no abilities ship with the app.

- The hero's screen lists them with their cost (action, strain); the team view shows their names.
- Pressing one marks it as used until the round ends.
- In the team view, rest the pointer on an ability to read its cost and wording.
- **Correct…** shows the printed box beside editable fields, for symbols the reader could not make out, for the Spanish name and wording, and for custom sheets with another layout.

## Rulebook and manual filters

Rulebooks and Manuals by Box are narrowed by box or pack, document, game mode, language and origin. **One version of each** keeps a single file of every document among editions, translations and scans, preferring the interface language and then the official edition.

## Document naming standard

Documents are listed under one name pattern, built from their properties. The files keep their own names; the original stays visible under each entry and can be searched.

    Box or pack — Document — Detail (ES|EN) · copy number

| Part | Values |
|---|---|
| Box or pack | Core Box, Twin Shadows, Return to Hoth, The Bespin Gambit, Jabba's Realm, Heart of the Empire, Tyrants of Lothal, a wave, or the figure pack |
| Document | Learn to Play, Rules Reference, Rules, Campaign Guide, Campaign Missions, Skirmish Guide, Rules Sheet, Campaign Log, FAQ, Official Changes, Tournament Rules, Squad Sheet, Score Sheet, Print and Play, Reference |
| Detail | Only when it applies: version (v4.0), with or without missions, corrected, fillable, scan, fan set |
| Language | ES or EN, the language the document is written in |
| Copy number | Only when two entries would otherwise be named alike |

Box, document and detail follow the language of the interface. To change a name, correct the document's properties (box or pack, type, language).

## Third-Party Licenses

- [Libre Franklin](https://github.com/impallari/Libre-Franklin), SIL Open Font License 1.1
  (`App/Resources/Fonts/LibreFranklin-OFL.txt`).

## License

GNU General Public License v3.0 or later. See [LICENSE](LICENSE).
Copyright (C) 2026 Jensy Leonardo Martínez Cruz.
