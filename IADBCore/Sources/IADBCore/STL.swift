//  SPDX-License-Identifier: GPL-3.0-or-later
//  Copyright (C) 2026 Jensy Leonardo Martínez Cruz

import Foundation
import simd

/// The triangles of an STL file, binary or text, three points each.
public enum STL {
    public static func triangles(_ data: Data) -> [SIMD3<Float>] {
        // A binary file states how many triangles follow its 80-byte header. Some begin with
        // "solid" like a text one, so the length decides.
        if data.count >= 84 {
            let count = Int(data.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: 80, as: UInt32.self) })
            if count > 0, data.count >= 84 + count * 50 {
                if data.count == 84 + count * 50 || !data.prefix(5).elementsEqual("solid".utf8) {
                    return binary(data, count: count)
                }
            }
        }
        return text(data)
    }

    private static func binary(_ data: Data, count: Int) -> [SIMD3<Float>] {
        data.withUnsafeBytes { bytes in
            var points = [SIMD3<Float>]()
            points.reserveCapacity(count * 3)
            for triangle in 0..<count {
                // Twelve bytes of normal come first; they are worked out again when drawing.
                var offset = 84 + triangle * 50 + 12
                for _ in 0..<3 {
                    var point = SIMD3<Float>.zero
                    for axis in 0..<3 {
                        point[axis] = bytes.loadUnaligned(fromByteOffset: offset + axis * 4, as: Float.self)
                    }
                    points.append(point)
                    offset += 12
                }
            }
            return points
        }
    }

    private static func text(_ data: Data) -> [SIMD3<Float>] {
        var points = [SIMD3<Float>]()
        for line in String(decoding: data, as: UTF8.self).split(whereSeparator: \.isNewline) {
            let words = line.split(whereSeparator: \.isWhitespace)
            guard words.count == 4, words[0] == "vertex",
                  let x = Float(words[1]), let y = Float(words[2]), let z = Float(words[3]) else { continue }
            points.append(SIMD3(x, y, z))
        }
        return Array(points.prefix(points.count / 3 * 3))
    }
}
