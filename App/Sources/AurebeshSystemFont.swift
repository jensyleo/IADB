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
/// ignore the view's font. In Aurebesh those factories are replaced for this process only, so that
/// nothing is left in Latin letters.
enum AurebeshSystemFont {
    static func install() {
        for name in ["systemFontOfSize:", "boldSystemFontOfSize:", "menuFontOfSize:", "menuBarFontOfSize:",
                     "messageFontOfSize:", "controlContentFontOfSize:", "labelFontOfSize:",
                     "titleBarFontOfSize:", "toolTipsFontOfSize:", "paletteFontOfSize:"] {
            replace(name) { (_: AnyObject, size: CGFloat) -> NSFont? in font(size) }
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

    private static func substitute(in type: AnyClass) {
        let selector = NSSelectorFromString("setFont:")
        guard let method = class_getInstanceMethod(type, selector) else { return }
        typealias SetFont = @convention(c) (AnyObject, Selector, NSFont?) -> Void
        let original = unsafeBitCast(method_getImplementation(method), to: SetFont.self)
        let make: @convention(block) (AnyObject, NSFont?) -> Void = { target, asked in
            let own = asked.map { $0.fontName.hasPrefix("Aurebesh") ? $0 : font($0.pointSize) ?? $0 }
            original(target, selector, own)
        }
        // Added to the class itself, so that a method inherited from its parent is left alone there.
        class_replaceMethod(type, selector, imp_implementationWithBlock(make), method_getTypeEncoding(method))
    }

    /// Aurebesh letters are wide, so they are drawn a little smaller. Zero means the standard size.
    private static func font(_ size: CGFloat) -> NSFont? {
        NSFont(name: "AurebeshAF-Canon", size: (size > 0 ? size : 13) * 0.82)
    }

    private static func replace(_ name: String, with make: @escaping @convention(block) (AnyObject, CGFloat) -> NSFont?) {
        guard let method = class_getClassMethod(NSFont.self, NSSelectorFromString(name)) else { return }
        method_setImplementation(method, imp_implementationWithBlock(make))
    }

    private static func replaceWeighted(_ name: String) {
        guard let method = class_getClassMethod(NSFont.self, NSSelectorFromString(name)) else { return }
        let make: @convention(block) (AnyObject, CGFloat, CGFloat) -> NSFont? = { _, size, _ in font(size) }
        method_setImplementation(method, imp_implementationWithBlock(make))
    }
}
