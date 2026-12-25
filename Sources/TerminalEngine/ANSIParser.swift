import Foundation
import SwiftUI

/// Parses real ANSI SGR escape sequences (`\e[32m`, `\e[1;35m`, `\e[0m`, etc.)
/// into a styled SwiftUI `AttributedString`.
public enum ANSIParser {
    public static func parse(_ input: String, defaultColor: Color, enabled: Bool = true) -> AttributedString {
        guard enabled, input.contains("\u{001B}[") else {
            var plain = AttributedString(input)
            plain.foregroundColor = defaultColor
            return plain
        }

        var result = AttributedString()
        var currentColor = defaultColor
        var isBold = false

        let pattern = "\u{001B}\\[([0-9;]*)m"
        guard let regex = try? NSRegularExpression(pattern: pattern) else {
            var plain = AttributedString(input)
            plain.foregroundColor = defaultColor
            return plain
        }

        let ns = input as NSString
        var cursor = 0
        let matches = regex.matches(in: input, range: NSRange(location: 0, length: ns.length))

        for match in matches {
            if match.range.location > cursor {
                let chunk = ns.substring(with: NSRange(location: cursor, length: match.range.location - cursor))
                var attr = AttributedString(chunk)
                attr.foregroundColor = currentColor
                if isBold { attr.inlinePresentationIntent = .stronglyEmphasized }
                result.append(attr)
            }

            let codeStr = ns.substring(with: match.range(at: 1))
            let codes = codeStr.split(separator: ";").compactMap { Int($0) }
            if codes.isEmpty {
                currentColor = defaultColor
                isBold = false
            } else {
                for code in codes {
                    switch code {
                    case 0: currentColor = defaultColor; isBold = false
                    case 1: isBold = true
                    case 30: currentColor = Color(hex: "#64748B")
                    case 31, 91: currentColor = Color(hex: "#F87171")
                    case 32, 92: currentColor = Color(hex: "#22C55E")
                    case 33, 93: currentColor = Color(hex: "#FBBF24")
                    case 34, 94: currentColor = Color(hex: "#60A5FA")
                    case 35, 95: currentColor = Color(hex: "#A855F7")
                    case 36, 96: currentColor = Color(hex: "#22D3EE")
                    case 37, 97: currentColor = Color(hex: "#F8FAFC")
                    default: break
                    }
                }
            }
            cursor = match.range.location + match.range.length
        }

        if cursor < ns.length {
            let tail = ns.substring(from: cursor)
            var attr = AttributedString(tail)
            attr.foregroundColor = currentColor
            if isBold { attr.inlinePresentationIntent = .stronglyEmphasized }
            result.append(attr)
        }
        return result
    }
}
