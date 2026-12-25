//
//  PDFCropper.swift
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

import PDFKit
import Vision

public enum PDFCropper {
    /// Renders a page at the given scale, honoring its rotation.
    public static func render(_ page: PDFPage, scale: CGFloat) -> CGImage? {
        var size = page.bounds(for: .cropBox).size
        if page.rotation % 180 != 0 { size = CGSize(width: size.height, height: size.width) }
        let target = CGSize(width: size.width * scale, height: size.height * scale)
        var rect = CGRect(origin: .zero, size: target)
        return page.thumbnail(of: target, for: .cropBox).cgImage(forProposedRect: &rect, context: nil, hints: nil)
    }

    /// `selection` is normalized (0...1) with its origin at the top-left corner.
    public static func crop(_ image: CGImage, to selection: CGRect) -> CGImage? {
        let rect = CGRect(
            x: selection.minX * CGFloat(image.width),
            y: selection.minY * CGFloat(image.height),
            width: selection.width * CGFloat(image.width),
            height: selection.height * CGFloat(image.height)
        ).integral
        return image.cropping(to: rect)
    }

    /// On-device OCR, so it also works with scanned documents.
    public static func recognizeText(in image: CGImage) async -> String {
        var request = RecognizeTextRequest()
        // Both languages are always enabled; the one the app runs in goes first.
        var languages = ["en-US", "es-ES"]
        if Bundle.main.preferredLocalizations.first?.hasPrefix("es") == true { languages.reverse() }
        request.recognitionLanguages = languages.map { Locale.Language(identifier: $0) }
        request.usesLanguageCorrection = true
        let observations = (try? await request.perform(on: image)) ?? []
        return observations.compactMap { $0.topCandidates(1).first?.string }.joined(separator: "\n")
    }
}
