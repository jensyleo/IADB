//  SPDX-License-Identifier: GPL-3.0-or-later
//  Copyright (C) 2026 Jensy Leonardo Martínez Cruz

import IADBCore
import RealityKit
import SwiftUI

/// The player's own miniatures, from the "models" folder of the library, turned in three dimensions.
struct ModelsView: View {
    @Environment(Store.self) private var store
    @State private var models: [Model] = []
    @State private var listing = true
    @State private var selected: URL?
    @State private var query = ""
    /// Empty for all of them.
    @State private var kind = ""
    @State private var box = ""
    /// Painted or unpainted; empty for both.
    @State private var finish = ""
    /// The groups that are open, by category and set.
    @State private var open: Set<String> = []

    /// What is worked out once per listing: there can be thousands of files.
    struct Model: Identifiable, Sendable {
        let url: URL, name: String, subject: String?, kind: ModelCategory, box: String?
        /// The picture that colours an OBJ model; an STL file has none.
        let picture: URL?
        var painted: Bool { picture != nil }
        var id: URL { url }
    }

    private static let elsewhere = "-"

    /// The files of one set: a model in pieces, its base and its variants stay together.
    private struct ModelSet: Identifiable {
        let id: String, name: String, models: [Model]
    }

    private func groups(_ models: [Model]) -> [ModelSet] {
        Dictionary(grouping: models) { $0.subject ?? $0.name }
            .map { name, members in ModelSet(id: "\(members[0].kind.rawValue)/\(name)", name: name, models: members) }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    /// A search opens every group, so that what was found can be seen.
    private func expanded(_ group: ModelSet) -> Binding<Bool> {
        Binding { !query.isEmpty || open.contains(group.id) } set: { isOpen in
            if isOpen { open.insert(group.id) } else { open.remove(group.id) }
        }
    }

    @ViewBuilder
    private func entry(_ group: ModelSet) -> some View {
        if group.models.count == 1, let model = group.models.first {
            row(model, title: group.name)
        } else {
            DisclosureGroup(isExpanded: expanded(group)) {
                // Inside a group, the name of the set is not repeated on every line.
                ForEach(group.models) { model in
                    row(model, title: model.name.replacingOccurrences(of: "\(group.name) - ", with: ""))
                }
            } label: {
                HStack {
                    Text(verbatim: group.name).font(Theme.row).lineLimit(2)
                    Spacer()
                    Text(verbatim: group.models.count.formatted()).font(Theme.caption).foregroundStyle(.secondary)
                }
                .contentShape(.rect)
                .onTapGesture { expanded(group).wrappedValue.toggle() }
                .contextMenu {
                    Menu("Move To") {
                        ForEach(ModelCategory.allCases.filter { $0 != group.models[0].kind }, id: \.self) { other in
                            Button(Self.title(other)) { move(group.models, to: other) }
                        }
                    }
                }
            }
        }
    }

    private var folder: URL { store.root.appending(path: "models") }

    private var shown: [Model] {
        models.filter { model in
            (kind.isEmpty || model.kind.rawValue == kind)
                && (finish.isEmpty || model.painted == (finish == Self.painted))
                && (box.isEmpty || model.box == (box == Self.elsewhere ? nil : box))
                && (query.isEmpty || model.name.localizedStandardContains(query)
                    || model.subject?.localizedStandardContains(query) == true)
        }
    }

    private static let painted = "painted", unpainted = "unpainted"
    private nonisolated static let pictures = ["png", "jpg", "jpeg"]

    /// The picture of an OBJ model: the file of the same name beside it.
    private nonisolated static func picture(of model: URL) -> URL? {
        guard model.pathExtension.lowercased() == "obj" else { return nil }
        return pictures.map { model.deletingPathExtension().appendingPathExtension($0) }
            .first { FileManager.default.fileExists(atPath: $0.path) }
    }

    nonisolated static func isModel(_ file: URL) -> Bool { ["stl", "obj"].contains(file.pathExtension.lowercased()) }

    nonisolated static func name(_ model: URL) -> String {
        model.deletingPathExtension().lastPathComponent.replacingOccurrences(of: "_", with: " ")
            .trimmingCharacters(in: .whitespaces)
    }

    static func title(_ category: ModelCategory) -> LocalizedStringKey {
        switch category {
        case .miniatures: "Miniatures"
        case .vehicles: "Vehicles"
        case .scenery: "Scenery"
        case .parts: "Parts"
        case .bases: "Bases"
        case .other: "Other"
        }
    }

    private func move(_ models: [Model], to category: ModelCategory) {
        var moved: URL?
        // Keeps the box and the set; only the kind changes.
        for model in models {
            var parts = Array(model.url.standardizedFileURL.pathComponents.dropFirst(folder.standardizedFileURL.pathComponents.count))
            if parts.count > 1, ModelCategory(rawValue: parts[0]) != nil { parts.removeFirst() }
            let target = folder.appending(path: ([category.rawValue] + parts).joined(separator: "/"))
            try? FileManager.default.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
            if (try? FileManager.default.moveItem(at: model.url, to: target)) != nil {
                moved = target
                // Its picture goes with it.
                if let picture = model.picture {
                    try? FileManager.default.moveItem(at: picture, to: target.deletingPathExtension()
                        .appendingPathExtension(picture.pathExtension))
                }
            }
        }
        Task { await refresh(selecting: moved) }
    }

    private var list: some View {
        let shown = shown
        let sections = ModelCategory.allCases.map { category in (category, groups(shown.filter { $0.kind == category })) }
        return VStack(spacing: 8) {
            TextField("Search", text: $query).textFieldStyle(.roundedBorder)
            Picker("Category", selection: $kind) {
                Text("All").tag("")
                ForEach(ModelCategory.allCases, id: \.self) { category in
                    Text(Self.title(category)).tag(category.rawValue)
                }
            }
            Picker("Box", selection: $box) {
                Text("All").tag("")
                ForEach(ModelCategory.boxes.filter { name in models.contains { $0.box == name } }, id: \.self) { name in
                    Text(verbatim: name).tag(name)
                }
                Text("Other sources").tag(Self.elsewhere)
            }
            Picker("Finish", selection: $finish) {
                Text("All").tag("")
                Text("Painted").tag(Self.painted)
                Text("Unpainted").tag(Self.unpainted)
            }
            List(selection: $selected) {
                ForEach(sections.filter { !$0.1.isEmpty }, id: \.0) { category, listed in
                    Section {
                        ForEach(listed) { group in entry(group) }
                    } header: {
                        Text(Self.title(category)).font(Theme.caption)
                    }
                }
            }
            .scrollContentBackground(.hidden)
            Text("\(shown.count) models").font(Theme.caption).foregroundStyle(.secondary)
            HStack {
                Button("Add Models…", action: add)
                Button("Show in Finder", systemImage: "folder", action: reveal).labelStyle(.iconOnly).help("Show in Finder")
            }
            .buttonStyle(NeonButtonStyle())
        }
        .frame(width: 260)
        .padding(10).neonPanel()
    }

    private func row(_ model: Model, title: String) -> some View {
        HStack {
            Text(verbatim: title).font(Theme.row)
            if model.painted {
                Spacer()
                Image(systemName: "paintbrush.fill").font(Theme.caption).foregroundStyle(.secondary)
                    .help("Painted").accessibilityLabel("Painted")
            }
        }
        .tag(model.url)
        .contextMenu {
            Menu("Move To") {
                ForEach(ModelCategory.allCases.filter { $0 != model.kind }, id: \.self) { other in
                    Button(Self.title(other)) { move([model], to: other) }
                }
            }
        }
    }

    var body: some View {
        HStack(spacing: 8) {
            list

            Group {
                if let selected {
                    ModelViewer(url: selected, picture: models.first { $0.url == selected }?.picture).id(selected)
                } else if listing {
                    ProgressView()
                } else {
                    EmptyNotice(title: "No Models Yet", symbol: "cube",
                                detail: "Add the STL or OBJ files of your miniatures. They stay in your data folder.")
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .neonPanel()
        }
        .padding(8)
        .onAppear(perform: reload)
    }

    private func reload() {
        Task { await refresh() }
    }

    private func refresh(selecting wanted: URL? = nil) async {
        let folder = folder
        models = await Task.detached(priority: .userInitiated) { Self.listed(folder) }.value
        listing = false
        if let wanted, let match = models.first(where: { $0.url.standardizedFileURL == wanted.standardizedFileURL }) {
            selected = match.url
        } else if !models.contains(where: { $0.url == selected }) {
            selected = models.first { $0.kind == .miniatures }?.url ?? models.first?.url
        }
    }

    private nonisolated static func listed(_ folder: URL) -> [Model] {
        let files = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: nil)?.allObjects as? [URL] ?? []
        let depth = folder.standardizedFileURL.pathComponents.count
        return files.filter(isModel)
            .map { url in
                let parts = url.standardizedFileURL.pathComponents.dropFirst(depth)
                let path = parts.joined(separator: "/")
                let subject = parts.dropLast().last.flatMap {
                    ModelCategory(rawValue: $0) == nil && !ModelCategory.boxes.contains($0) ? $0 : nil
                }
                return Model(url: url, name: name(url), subject: subject,
                             kind: ModelCategory.of(path: path), box: ModelCategory.box(path: path), picture: picture(of: url))
            }
            .sorted { (a: Model, b: Model) in
                let order = (a.subject ?? a.name).localizedStandardCompare(b.subject ?? b.name)
                return order == .orderedSame ? a.name.localizedStandardCompare(b.name) == .orderedAscending : order == .orderedAscending
            }
    }

    private func reveal() {
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        NSWorkspace.shared.activateFileViewerSelecting([selected ?? folder])
    }

    /// Copies the chosen models, and those inside chosen folders, into the library.
    private func add() {
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = true
        panel.canChooseDirectories = true
        guard panel.runModal() == .OK else { return }
        let manager = FileManager.default
        try? manager.createDirectory(at: folder, withIntermediateDirectories: true)
        for url in panel.urls {
            let inside = manager.enumerator(at: url, includingPropertiesForKeys: nil)?.allObjects as? [URL]
            let files = url.hasDirectoryPath ? inside ?? [] : [url]
            for file in files where Self.isModel(file) {
                // The folders it came in, the chosen one included, say what kind it is.
                let from = url.deletingLastPathComponent().standardizedFileURL.path
                let kind = ModelCategory.of(path: String(file.standardizedFileURL.path.dropFirst(from.count + 1)))
                let target = folder.appending(path: kind.rawValue)
                try? manager.createDirectory(at: target, withIntermediateDirectories: true)
                // A file already there under that name is kept.
                try? manager.copyItem(at: file, to: target.appending(path: file.lastPathComponent))
                if let picture = Self.picture(of: file) {
                    try? manager.copyItem(at: picture, to: target.appending(path: picture.lastPathComponent))
                }
            }
        }
        reload()
    }
}

private struct ModelViewer: View {
    let url: URL
    let picture: URL?

    @State private var mesh: MeshResource?
    @State private var colours: TextureResource?
    @State private var failed = false
    @State private var turn: Float = 0
    @State private var tilt = Self.startTilt
    @State private var distance = Self.startDistance
    /// Height the camera looks at, to reach the head or the base when close up.
    @State private var height: Float = 0
    /// What the current drag or pinch started from.
    @State private var dragged: (turn: Float, tilt: Float)?
    @State private var pinched: Float?
    @State private var hovering = false
    @State private var wheel: Any?

    private static let startTilt: Float = 0.16
    private static let startDistance: Float = 2.2

    var body: some View {
        Group {
            if let mesh {
                scene(mesh)
                    .gesture(DragGesture()
                        .onChanged { drag in
                            let from = dragged ?? (turn, tilt)
                            dragged = from
                            turn = from.turn + Float(drag.translation.width) * 0.01
                            tilt = clamped(from.tilt + Float(drag.translation.height) * 0.01)
                        }
                        .onEnded { _ in dragged = nil })
                    .simultaneousGesture(MagnifyGesture()
                        .onChanged { pinch in
                            let from = pinched ?? distance
                            pinched = from
                            zoom(to: from / Float(pinch.magnification))
                        }
                        .onEnded { _ in pinched = nil })
                    .onHover { hovering = $0 }
                    .onAppear(perform: followWheel)
                    .onDisappear { wheel.map(NSEvent.removeMonitor) }
                    .overlay(alignment: .bottom) { controls }
                    .overlay(alignment: .trailing) { lift }
            } else if failed {
                EmptyNotice(title: "This File Cannot Be Shown", symbol: "exclamationmark.triangle",
                            detail: "It holds no triangles.")
            } else {
                ProgressView()
            }
        }
        .task {
            let url = url
            let shape = await Task.detached(priority: .userInitiated) { Self.shape(url) }.value
            if let picture { colours = try? await TextureResource(contentsOf: picture) }
            if let shape, let made = Self.mesh(shape) { mesh = made } else { failed = true }
        }
    }

    private func scene(_ mesh: MeshResource) -> some View {
        // Read here, so that a change of any of them draws the scene again.
        let (turn, tilt, distance, height) = (turn, tilt, distance, height)
        let figure = "figure", eye = "eye"
        return RealityView { content in
            content.camera = .virtual
            let grey = SimpleMaterial(color: .init(white: 0.68, alpha: 1), roughness: 0.55, isMetallic: false)
            var material: any RealityKit.Material = grey
            if let colours {
                var painted = PhysicallyBasedMaterial()
                painted.baseColor = .init(texture: .init(colours))
                painted.roughness = 0.6
                painted.metallic = 0.0
                // The meshes of game mods are not always closed or turned outwards.
                painted.faceCulling = .none
                material = painted
            }
            let model = ModelEntity(mesh: mesh, materials: [material])
            model.name = figure
            content.add(model)
            for (from, strength) in [(SIMD3<Float>(1, 1.5, 2), 2600), (SIMD3<Float>(-2, 0.5, -1), 1200)] {
                let light = DirectionalLight()
                light.light.intensity = Float(strength)
                light.look(at: .zero, from: from, relativeTo: nil)
                content.add(light)
            }
            let camera = PerspectiveCamera()
            camera.name = eye
            camera.camera.fieldOfViewInDegrees = 35
            content.add(camera)
        } update: { content in
            content.entities.first { $0.name == figure }?.orientation = simd_quatf(angle: turn, axis: [0, 1, 0])
            content.entities.first { $0.name == eye }?
                .look(at: [0, height, 0], from: [0, height + sin(tilt) * distance, cos(tilt) * distance], relativeTo: nil)
        }
        .contentShape(.rect)
    }

    private var controls: some View {
        VStack(spacing: 6) {
            HStack(spacing: 6) {
                Button("Turn Left", systemImage: "arrow.counterclockwise") { turn -= .pi / 8 }.help("Turn Left")
                Button("Turn Right", systemImage: "arrow.clockwise") { turn += .pi / 8 }.help("Turn Right")
                Button("Tilt Up", systemImage: "arrow.up.to.line") { tilt = clamped(tilt + .pi / 12) }.help("Tilt Up")
                Button("Tilt Down", systemImage: "arrow.down.to.line") { tilt = clamped(tilt - .pi / 12) }.help("Tilt Down")
                Button("Zoom Out", systemImage: "minus.magnifyingglass") { zoom(to: distance * 1.25) }.help("Zoom Out")
                Button("Zoom In", systemImage: "plus.magnifyingglass") { zoom(to: distance / 1.25) }.help("Zoom In")
                Button("Reset View", systemImage: "arrow.uturn.backward") {
                    (turn, tilt, distance, height) = (0, Self.startTilt, Self.startDistance, 0)
                }
            }
            .labelStyle(.iconOnly).buttonStyle(NeonButtonStyle())
            Text("Drag to turn · scroll or pinch to zoom").font(Theme.caption).foregroundStyle(.secondary)
        }
        // A backing of their own: the figure can be large enough to pass behind them.
        .padding(8).background(Theme.panel.opacity(0.92), in: .rect(cornerRadius: 6))
        .padding(8)
    }

    /// Slides the figure up and down the screen, in smaller steps the closer the camera is.
    private var lift: some View {
        VStack(spacing: 6) {
            Button("Move Up", systemImage: "chevron.up") { slide(-1) }.help("Move Up")
            Button("Move Down", systemImage: "chevron.down") { slide(1) }.help("Move Down")
        }
        .labelStyle(.iconOnly).buttonStyle(NeonButtonStyle()).buttonRepeatBehavior(.enabled)
        .padding(8).background(Theme.panel.opacity(0.92), in: .rect(cornerRadius: 6))
        .padding(8)
    }

    private func slide(_ direction: Float) { height = min(max(height + direction * distance * 0.05, -0.6), 0.6) }

    private func clamped(_ angle: Float) -> Float { min(max(angle, -1.4), 1.4) }

    private func zoom(to value: Float) { distance = min(max(value, 0.5), 6) }

    /// SwiftUI has no scroll gesture for a plain view: the wheel is followed while the pointer is over the figure.
    private func followWheel() {
        wheel = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { event in
            guard hovering else { return event }
            let step = Float(event.scrollingDeltaY) * (event.hasPreciseScrollingDeltas ? 0.005 : 0.08)
            zoom(to: distance * exp(-step))
            return nil
        }
    }

    private struct Shape: Sendable {
        var points: [SIMD3<Float>]
        /// Empty for a model without a picture.
        var places: [SIMD2<Float>] = []
        var smooth: Bool { !places.isEmpty }
    }

    /// Reads the file and stands the figure up, centred and one unit across at most. STL files are
    /// drawn with Z upwards, the screen and OBJ files with Y.
    private nonisolated static func shape(_ url: URL) -> Shape? {
        guard let data = try? Data(contentsOf: url, options: .mappedIfSafe) else { return nil }
        var shape: Shape
        if url.pathExtension.lowercased() == "obj" {
            let mesh = OBJ.mesh(data)
            shape = Shape(points: mesh.points, places: mesh.places)
        } else {
            shape = Shape(points: STL.triangles(data).map { SIMD3($0.x, $0.z, -$0.y) })
        }
        guard let first = shape.points.first else { return nil }
        let (low, high) = shape.points.reduce((first, first)) { (simd_min($0.0, $1), simd_max($0.1, $1)) }
        let size = (high - low).max()
        guard size.isFinite, size > 0 else { return nil }
        let middle = (low + high) / 2
        shape.points = shape.points.map { ($0 - middle) / size }
        return shape
    }

    private static func mesh(_ shape: Shape) -> MeshResource? {
        let points = shape.points
        var normals = points
        // A painted figure is rounded off: each point takes the mean of the faces around it.
        var around: [SIMD3<Float>: SIMD3<Float>] = [:]
        for start in stride(from: 0, to: points.count, by: 3) {
            let cross = simd_cross(points[start + 1] - points[start], points[start + 2] - points[start])
            let normal = simd_length_squared(cross) > 0 ? simd_normalize(cross) : SIMD3(0, 1, 0)
            (normals[start], normals[start + 1], normals[start + 2]) = (normal, normal, normal)
            if shape.smooth {
                for corner in start..<start + 3 { around[points[corner], default: .zero] += cross }
            }
        }
        if shape.smooth {
            for index in points.indices {
                let sum = around[points[index]] ?? .zero
                if simd_length_squared(sum) > 0 { normals[index] = simd_normalize(sum) }
            }
        }
        var descriptor = MeshDescriptor()
        descriptor.positions = MeshBuffer(points)
        descriptor.normals = MeshBuffer(normals)
        if shape.smooth { descriptor.textureCoordinates = MeshBuffer(shape.places) }
        descriptor.primitives = .triangles(Array(0..<UInt32(points.count)))
        return try? MeshResource.generate(from: [descriptor])
    }
}
