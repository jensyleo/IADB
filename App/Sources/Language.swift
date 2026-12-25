//
//  Language.swift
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

import AppKit
import SwiftUI

/// The languages the interface is written in. Card and manual content keeps the language it was printed in.
enum AppLanguage: String, CaseIterable {
    case english = "en"
    case spanish = "es"
    case aurebesh = "aurebesh"

    /// Each language is named in itself, so it can be found from the other one.
    var name: String {
        switch self {
        case .english: "English"
        case .spanish: "Español"
        case .aurebesh: "Aurebesh"
        }
    }

    /// Aurebesh is only offered when its font is in the library.
    static var offered: [AppLanguage] { Theme.hasAurebeshFont ? allCases : [.english, .spanish] }

    static var current: AppLanguage {
        if Theme.aurebesh { return .aurebesh }
        return Bundle.main.preferredLocalizations.first?.hasPrefix("es") == true ? .spanish : .english
    }

    /// Takes effect the next time the app opens.
    func apply() {
        // Aurebesh writes English in other letters.
        UserDefaults.standard.set([self == .spanish ? "es" : "en"], forKey: "AppleLanguages")
        UserDefaults.standard.set(self == .aurebesh, forKey: Theme.aurebeshKey)
    }
}

struct LanguagePicker: View {
    @State private var chosen = AppLanguage.current
    @State private var askingToRestart = false

    var body: some View {
        HStack {
            // The pop-up is drawn by the system, so its names stay readable; in Aurebesh the label gives it room.
            if !Theme.aurebesh { Text("Language") }
            Picker("Language", selection: $chosen) {
                ForEach(AppLanguage.offered, id: \.self) { Text(verbatim: $0.name).font($0 == .aurebesh ? Theme.row : nil).tag($0) }
            }
            .labelsHidden()
        }
        .onChange(of: chosen) {
            chosen.apply()
            askingToRestart = chosen != .current
        }
        .alert("Restart IADB to change the language.", isPresented: $askingToRestart) {
            Button("Restart Now") { restart() }
            Button("Later", role: .cancel) {}
        }
    }

    /// Only one copy may run, so a small script reopens the app once this one is gone.
    private func restart() {
        let script = Process()
        script.executableURL = URL(filePath: "/bin/sh")
        script.arguments = ["-c", "while kill -0 \"$1\" 2>/dev/null; do sleep 0.2; done; /usr/bin/open \"$2\"",
                            "sh", String(ProcessInfo.processInfo.processIdentifier), Bundle.main.bundlePath]
        guard (try? script.run()) != nil else { return }
        NSApp.terminate(nil)
    }
}
