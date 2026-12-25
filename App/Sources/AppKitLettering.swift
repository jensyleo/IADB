//
//  AurebeshSystemFont.swift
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
import ObjectiveC

/// Buttons, pop-ups, menus, tabs and alerts take their lettering from AppKit's system fonts and
/// ignore the view's font. Those factories are replaced for this process only, so that they use
/// the app's lettering too: Libre Franklin, or Aurebesh when the player reads it.
enum AppKitLettering {
    private nonisolated(unsafe) static var aurebesh = false

    static func install(aurebesh: Bool) {
        self.aurebesh = aurebesh
        for name in ["systemFontOfSize:", "menuFontOfSize:", "menuBarFontOfSize:", "messageFontOfSize:",
                     "controlContentFontOfSize:", "labelFontOfSize:", "toolTipsFontOfSize:", "paletteFontOfSize:"] {
            replace(name) { (_: AnyObject, size: CGFloat) -> NSFont? in font(size, bold: false) }
        }
        for name in ["boldSystemFontOfSize:", "titleBarFontOfSize:"] {
            replace(name) { (_: AnyObject, size: CGFloat) -> NSFont? in font(size, bold: true) }
        }
        for name in ["systemFontOfSize:weight:", "monospacedDigitSystemFontOfSize:weight:"] {
            replaceWeighted(name)
        }
        // SwiftUI hands its AppKit controls a font of its own.
        for type in [NSControl.self, NSButton.self, NSPopUpButton.self, NSTextField.self,
                     NSCell.self, NSButtonCell.self, NSPopUpButtonCell.self] as [AnyClass] {
            substitute(in: type)
        }
    }

    /// Whether a font is already one of the app's own.
    private static func isOwn(_ font: NSFont) -> Bool {
        ["Aurebesh", "LibreFranklin", "StarJedi"].contains { font.fontName.hasPrefix($0) }
    }

    private static func substitute(in type: AnyClass) {
        let selector = NSSelectorFromString("setFont:")
        guard let method = class_getInstanceMethod(type, selector) else { return }
        typealias SetFont = @convention(c) (AnyObject, Selector, NSFont?) -> Void
        let original = unsafeBitCast(method_getImplementation(method), to: SetFont.self)
        let make: @convention(block) (AnyObject, NSFont?) -> Void = { target, asked in
            let own = asked.map {
                isOwn($0) ? $0 : font($0.pointSize, bold: $0.fontDescriptor.symbolicTraits.contains(.bold)) ?? $0
            }
            original(target, selector, own)
        }
        // Added to the class itself, so that a method inherited from its parent is left alone there.
        class_replaceMethod(type, selector, imp_implementationWithBlock(make), method_getTypeEncoding(method))
    }

    /// Zero means the standard size. Aurebesh letters are wide, so they are drawn a little smaller.
    private static func font(_ size: CGFloat, bold: Bool) -> NSFont? {
        let size = size > 0 ? size : 13
        if aurebesh { return NSFont(name: "AurebeshAF-Canon", size: size * 0.82) }
        return NSFont(name: bold ? "LibreFranklin-Thin_Bold" : "LibreFranklin-Thin_Regular", size: size)
    }

    private static func replace(_ name: String, with make: @escaping @convention(block) (AnyObject, CGFloat) -> NSFont?) {
        guard let method = class_getClassMethod(NSFont.self, NSSelectorFromString(name)) else { return }
        method_setImplementation(method, imp_implementationWithBlock(make))
    }

    private static func replaceWeighted(_ name: String) {
        guard let method = class_getClassMethod(NSFont.self, NSSelectorFromString(name)) else { return }
        let make: @convention(block) (AnyObject, CGFloat, CGFloat) -> NSFont? = { _, size, weight in
            font(size, bold: weight >= NSFont.Weight.semibold.rawValue)
        }
        method_setImplementation(method, imp_implementationWithBlock(make))
    }
}
