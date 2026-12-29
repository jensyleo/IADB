//  SPDX-License-Identifier: GPL-3.0-or-later
//  Copyright (C) 2026 Jensy Leonardo Martínez Cruz

// All of the sound of the app is here. It plays files of the player's "audio" folder, ships none,
// and is silent until turned on in Settings.

import AVFoundation
import IADBCore
import SwiftUI

@MainActor
final class Audio {
    static let shared = Audio()

    enum Effect: String, CaseIterable {
        case dice, damage, wounded, round
        /// Where the file chosen for it is kept.
        var key: String { "audioEffect-\(rawValue)" }
    }

    private var music: AVAudioPlayer?
    private var effect: AVAudioPlayer?

    private static let types = ["mp3", "m4a", "wav", "aac", "aiff"]

    static func folder(in root: URL) -> URL { root.appending(path: "audio") }

    /// The files of "music" or "effects", by name.
    static func files(_ inner: String, in root: URL) -> [String] {
        let folder = folder(in: root).appending(path: inner)
        return ((try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? [])
            .filter { types.contains(($0 as NSString).pathExtension.lowercased()) }
            .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }

    /// Plays the chosen piece over and over, or stops it.
    func music(on: Bool, track: String, volume: Double, in root: URL) {
        let tracks = Self.files("music", in: root)
        guard on, let name = tracks.contains(track) ? track : tracks.first else {
            music?.stop()
            music = nil
            return
        }
        let url = Self.folder(in: root).appending(path: "music/\(name)")
        if music?.url?.lastPathComponent != name {
            music?.stop()
            music = try? AVAudioPlayer(contentsOf: url)
            music?.numberOfLoops = -1
            music?.play()
        }
        music?.volume = Float(volume)
    }

    func play(_ what: Effect, in root: URL) {
        guard UserDefaults.standard.bool(forKey: "audioEffects") else { return }
        play(effect: UserDefaults.standard.string(forKey: what.key) ?? "", in: root)
    }

    /// Plays one file of "effects", cutting the one that was sounding; an empty name only cuts it.
    func play(effect name: String, in root: URL) {
        effect?.stop()
        effect = name.isEmpty ? nil
            : try? AVAudioPlayer(contentsOf: Self.folder(in: root).appending(path: "effects/\(name)"))
        effect?.play()
    }
}

/// Keeps the music going and sounds what happens at the table.
private struct Soundtrack: ViewModifier {
    let store: Store
    @AppStorage("audioMusic") private var on = false
    @AppStorage("audioTrack") private var track = ""
    @AppStorage("audioVolume") private var volume = 0.4

    func body(content: Content) -> some View {
        content
            .onChange(of: [on.description, track, volume.description], initial: true) { update() }
            .onChange(of: store.dataVersion) { update() }
            .onChange(of: store.db.session.round) { old, new in
                if new > old { Audio.shared.play(.round, in: store.root) }
            }
            .onChange(of: store.db.session.players.map(\.wounds).reduce(0, +)) { old, new in
                if new > old { Audio.shared.play(.damage, in: store.root) }
            }
            // After the damage: the hit that leaves a hero wounded sounds as that.
            .onChange(of: store.db.session.players.filter(\.isWounded).count) { old, new in
                if new > old { Audio.shared.play(.wounded, in: store.root) }
            }
    }

    private func update() { Audio.shared.music(on: on, track: track, volume: volume, in: store.root) }
}

extension View {
    func soundtrack(_ store: Store) -> some View { modifier(Soundtrack(store: store)) }
}

struct AudioSettings: View {
    @Environment(Store.self) private var store
    @AppStorage("audioMusic") private var music = false
    @AppStorage("audioTrack") private var track = ""
    @AppStorage("audioVolume") private var volume = 0.4
    @AppStorage("audioEffects") private var effects = false

    var body: some View {
        let tracks = Audio.files("music", in: store.root)
        let sounds = Audio.files("effects", in: store.root)
        Form {
            Section {
                Toggle("Music", isOn: $music)
                Picker("Track", selection: $track) {
                    ForEach(tracks, id: \.self) { name in
                        Text(verbatim: (name as NSString).deletingPathExtension).tag(name)
                    }
                }
                .disabled(tracks.isEmpty)
                Slider(value: $volume, in: 0...1) { Text("Volume") }
                Toggle("Sound Effects", isOn: $effects)
                EffectPicker(title: "Dice", effect: .dice, sounds: sounds)
                EffectPicker(title: "Hero Damage", effect: .damage, sounds: sounds)
                EffectPicker(title: "Wounded Hero", effect: .wounded, sounds: sounds)
                EffectPicker(title: "New Round", effect: .round, sounds: sounds)
            } footer: {
                Text("IADB plays the files in the “audio” folder of your data: music in “music” and sounds in “effects”. It includes none.")
                    .font(Theme.caption).foregroundStyle(.secondary)
            }
            Section {
                Button("Show in Finder", systemImage: "folder") {
                    let folder = Audio.folder(in: store.root)
                    for inner in ["music", "effects"] {
                        try? FileManager.default.createDirectory(at: folder.appending(path: inner), withIntermediateDirectories: true)
                    }
                    NSWorkspace.shared.activateFileViewerSelecting([folder])
                }
            }
        }
        .formStyle(.grouped)
        .onAppear { if !tracks.contains(track) { track = tracks.first ?? "" } }
    }
}

/// Which file sounds for one thing, with a button to hear it.
private struct EffectPicker: View {
    let title: LocalizedStringKey
    let effect: Audio.Effect
    let sounds: [String]
    @Environment(Store.self) private var store
    @AppStorage private var chosen: String

    init(title: LocalizedStringKey, effect: Audio.Effect, sounds: [String]) {
        (self.title, self.effect, self.sounds) = (title, effect, sounds)
        _chosen = AppStorage(wrappedValue: "", effect.key)
    }

    var body: some View {
        HStack {
            Picker(title, selection: $chosen) {
                Text("None").tag("")
                ForEach(sounds, id: \.self) { Text(verbatim: ($0 as NSString).deletingPathExtension).tag($0) }
            }
            Button("Play", systemImage: "play.fill") { Audio.shared.play(effect: chosen, in: store.root) }
                .labelStyle(.iconOnly).disabled(chosen.isEmpty)
            Button("Stop", systemImage: "stop.fill") { Audio.shared.play(effect: "", in: store.root) }
                .labelStyle(.iconOnly)
        }
    }
}
