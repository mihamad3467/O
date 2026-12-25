import Foundation
import SwiftUI

public struct AppearanceConfig: Codable, Equatable {
    public var fontSize: Double = 14.0
    public var fontName: String = "Menlo"
    public var lineSpacing: Double = 1.25
    public var cursorShape: CursorShape = .block
    public var cursorBlink: Bool = true
    public var themeId: String = "termiux"
    public var customBackgroundHex: String = "#050508"
    public var customTextHex: String = "#F1F5F9"
    public var useCustomColors: Bool = false
    public var ansiEnabled: Bool = true
    public var transparency: Double = 1.0
    public var terminalPadding: Double = 12.0
    public var scrollbackLimit: Int = 2000
    public var hapticFeedback: Bool = true
    public var showAccessoryBar: Bool = true
    public var keybarOrder: [String] = [
        "ESC", "TAB", "CTRL", "ALT", "/", "-", "_", "|", "&", ";", ":", "$", "~",
        "(", ")", "[", "]", "{", "}", "UP", "DOWN", "LEFT", "RIGHT"
    ]
}

@MainActor
public final class AppearanceManager: ObservableObject {
    @Published public var config: AppearanceConfig {
        didSet { persist() }
    }

    private let storageKey = "termiux.major.appearance.v1"

    public init() {
        if let data = UserDefaults.standard.data(forKey: storageKey),
           let decoded = try? JSONDecoder().decode(AppearanceConfig.self, from: data) {
            self.config = decoded
        } else {
            self.config = AppearanceConfig()
        }
    }

    public var activeTheme: TerminalTheme {
        let base = TerminalTheme.presets.first(where: { $0.id == config.themeId }) ?? TerminalTheme.presets[0]
        if config.useCustomColors {
            return TerminalTheme(
                id: "custom",
                name: "Custom",
                backgroundHex: config.customBackgroundHex,
                textHex: config.customTextHex,
                promptHex: base.promptHex,
                accentHex: base.accentHex,
                secondaryHex: base.secondaryHex,
                errorHex: base.errorHex
            )
        }
        return base
    }

    public func increaseFont() {
        config.fontSize = min(28, config.fontSize + 1)
    }

    public func decreaseFont() {
        config.fontSize = max(9, config.fontSize - 1)
    }

    public func resetDefaults() {
        config = AppearanceConfig()
    }

    public func triggerHaptic(_ style: UIImpactFeedbackGenerator.FeedbackStyle = .light) {
        guard config.hapticFeedback else { return }
        UIImpactFeedbackGenerator(style: style).impactOccurred()
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(config) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
    }
}
