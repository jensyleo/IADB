//
//  Uninstaller.swift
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

/// Moves the app to the Trash and removes its preferences and caches.
/// The library in Application Support is deliberately left in place.
@MainActor
enum Uninstaller {
    static func confirmAndUninstall() {
        let alert = NSAlert()
        alert.alertStyle = .critical
        alert.messageText = String(localized: "Uninstall IADB?")
        alert.informativeText = String(localized: "IADB will be moved to the Trash and its preferences and caches removed. Your library of PDFs, cards and games is kept.")
        alert.addButton(withTitle: String(localized: "Uninstall"))
        alert.addButton(withTitle: String(localized: "Cancel"))
        guard alert.runModal() == .alertFirstButtonReturn else { return }

        do {
            // Trash first: if it fails, nothing else has been touched.
            try FileManager.default.trashItem(at: Bundle.main.bundleURL, resultingItemURL: nil)
        } catch {
            NSAlert(error: error).runModal()
            return
        }
        let id = Bundle.main.bundleIdentifier ?? "com.jensyleo.iadb"
        let library = URL.libraryDirectory
        for path in ["Saved Application State/\(id).savedState", "Caches/\(id)", "HTTPStorages/\(id)"] {
            try? FileManager.default.removeItem(at: library.appending(path: path))
        }
        // cfprefsd rewrites preferences on quit, so delete them from a detached shell afterwards.
        let shell = Process()
        shell.executableURL = URL(filePath: "/bin/sh")
        shell.arguments = ["-c", "sleep 2; /usr/bin/defaults delete \"$0\" 2>/dev/null", id]
        try? shell.run()
        NSApp.terminate(nil)
    }
}
