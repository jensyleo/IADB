//
//  HelpView.swift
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

import SwiftUI

struct HelpView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var selection: HelpTopic.ID? = HelpLibrary.topics.first?.id
    @State private var query = ""

    var body: some View {
        VStack(spacing: 0) {
            NavigationSplitView {
                List(selection: $selection) {
                    ForEach(HelpLibrary.topics.filter { $0.matches(query) }) { topic in
                        Label(topic.title, systemImage: topic.symbol).lettered().tag(topic.id)
                    }
                }
                .searchable(text: $query, placement: .sidebar, prompt: "Search help")
                .navigationSplitViewColumnWidth(min: 220, ideal: 240)
            } detail: {
                if let topic = HelpLibrary.topics.first(where: { $0.id == selection }) {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 14) {
                            Text(topic.title).starTitle(38)
                            ForEach(topic.paragraphs, id: \.self) { Text($0).foregroundStyle(.secondary) }
                            if topic.id == "sources" { sources }
                        }
                        .textSelection(.enabled)
                        .frame(maxWidth: 620, alignment: .leading)
                        .padding(32)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                } else {
                    EmptyNotice(title: "Pick a topic", symbol: "book")
                }
            }
            Divider()
            HStack {
                Spacer()
                Button("Done") { dismiss() }.keyboardShortcut(.defaultAction)
            }
            .padding()
        }
        .frame(minWidth: 760, minHeight: 500)
        .closesOnEscape { dismiss() }
        .letteredButtons()
    }

    private var sources: some View {
        ForEach(WebSource.all) { source in
            if let url = URL(string: source.address) {
                VStack(alignment: .leading, spacing: 2) {
                    Link(source.name, destination: url)
                    Text(String(localized: source.gave)).font(Theme.caption).foregroundStyle(.secondary)
                }
                .help(source.address)
            }
        }
    }
}
