//  SPDX-License-Identifier: GPL-3.0-or-later
//  Copyright (C) 2026 Jensy Leonardo Martínez Cruz

import Foundation
import simd

/// The triangles of a Wavefront OBJ file with the place of each corner on its picture: what a painted
/// model is made of. Materials, groups and the normals of the file are not read.
public enum OBJ {
    public struct Mesh: Sendable {
        /// Three corners to a triangle, in order.
        public var points: [SIMD3<Float>] = []
        /// One for each point; the origin of the picture is its lower left corner.
        public var places: [SIMD2<Float>] = []
    }

    public static func mesh(_ data: Data) -> Mesh {
        var points: [SIMD3<Float>] = [], places: [SIMD2<Float>] = []
        var mesh = Mesh()
        for line in String(decoding: data, as: UTF8.self).split(whereSeparator: \.isNewline) {
            let words = line.split(whereSeparator: \.isWhitespace)
            guard let kind = words.first else { continue }
            if kind == "v", words.count >= 4, let x = Float(words[1]), let y = Float(words[2]), let z = Float(words[3]) {
                points.append(SIMD3(x, y, z))
            } else if kind == "vt", words.count >= 3, let u = Float(words[1]), let v = Float(words[2]) {
                places.append(SIMD2(u, v))
            } else if kind == "f", words.count >= 4 {
                let corners = words.dropFirst().compactMap { corner($0, points: points, places: places) }
                guard corners.count == words.count - 1 else { continue }
                // A face of more than three corners is cut into a fan of triangles.
                for next in 2..<corners.count {
                    for (point, place) in [corners[0], corners[next - 1], corners[next]] {
                        mesh.points.append(point)
                        mesh.places.append(place)
                    }
                }
            }
        }
        return mesh
    }

    /// "7", "7/3", "7//2" or "7/3/2": numbers from one, or negative to count back from the last.
    private static func corner(_ word: Substring, points: [SIMD3<Float>], places: [SIMD2<Float>]) -> (SIMD3<Float>, SIMD2<Float>)? {
        let parts = word.split(separator: "/", omittingEmptySubsequences: false)
        func index(_ text: Substring, _ count: Int) -> Int? {
            guard let number = Int(text), number != 0 else { return nil }
            let index = number > 0 ? number - 1 : count + number
            return (0..<count).contains(index) ? index : nil
        }
        guard let point = index(parts[0], points.count) else { return nil }
        let place = parts.count > 1 ? index(parts[1], places.count) : nil
        return (points[point], place.map { places[$0] } ?? .zero)
    }
}
