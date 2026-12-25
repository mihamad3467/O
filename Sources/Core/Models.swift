import Foundation
import SwiftUI

// MARK: - Execution Models

public enum ExecutionStatus: String, Codable, Equatable {
    case idle
    case running
    case succeeded
    case failed
    case cancelled
    case unsupported
}

public struct CommandResult: Equatable, Sendable {
    public let command: String
    public let stdout: String
    public let stderr: String
    public let exitCode: Int32
    public let status: ExecutionStatus
    public let duration: TimeInterval
    public let timestamp: Date

    public init(
        command: String,
        stdout: String = "",
        stderr: String = "",
        exitCode: Int32 = 0,
        status: ExecutionStatus = .succeeded,
        duration: TimeInterval = 0,
        timestamp: Date = Date()
    ) {
        self.command = command
        self.stdout = stdout
        self.stderr = stderr
        self.exitCode = exitCode
        self.status = status
        self.duration = duration
        self.timestamp = timestamp
    }
}

public enum TerminalLineKind: String, Codable {
    case prompt
    case stdout
    case stderr
    case system
    case info
}

public struct TerminalLine: Identifiable, Codable, Equatable {
    public let id: UUID
    public let text: String
    public let kind: TerminalLineKind
    public let timestamp: Date

    public init(id: UUID = UUID(), text: String, kind: TerminalLineKind, timestamp: Date = Date()) {
        self.id = id
        self.text = text
        self.kind = kind
        self.timestamp = timestamp
    }
}

// MARK: - File System Models

public struct FileItem: Identifiable, Hashable {
    public var id: String { url.path }
    public let url: URL
    public let name: String
    public let isDirectory: Bool
    public let size: Int64
    public let modifiedDate: Date
    public let permissions: String
    public let fileExtension: String

    public var formattedSize: String {
        if isDirectory { return "—" }
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useBytes, .useKB, .useMB, .useGB]
        formatter.countStyle = .file
        return formatter.string(fromByteCount: size)
    }

    public var isHidden: Bool {
        name.hasPrefix(".")
    }

    public var languageLabel: String {
        switch fileExtension.lowercased() {
        case "py": return "Python"
        case "js", "mjs", "cjs": return "JavaScript"
        case "ts": return "TypeScript"
        case "json": return "JSON"
        case "html", "htm": return "HTML"
        case "css": return "CSS"
        case "php": return "PHP"
        case "swift": return "Swift"
        case "sh", "bash", "zsh": return "Shell"
        case "md": return "Markdown"
        case "yml", "yaml": return "YAML"
        case "txt", "log": return "Text"
        default: return fileExtension.isEmpty ? "File" : fileExtension.uppercased()
        }
    }
}

// MARK: - Compatibility & Packages

public enum CompatibilityTier: String, Codable, CaseIterable, Identifiable {
    case localNative = "Local Native"
    case localCompatible = "Local Compatible"
    case apiIntegration = "API Integration"
    case unsupported = "Unsupported"

    public var id: String { rawValue }

    public var arabicTitle: String {
        switch self {
        case .localNative: return "محلي أصلي"
        case .localCompatible: return "متوافق محليًا"
        case .apiIntegration: return "تكامل API"
        case .unsupported: return "غير مدعوم محليًا"
        }
    }

    public var badgeColor: Color {
        switch self {
        case .localNative: return Color(hex: "#22C55E")
        case .localCompatible: return Color(hex: "#38BDF8")
        case .apiIntegration: return Color(hex: "#A855F7")
        case .unsupported: return Color(hex: "#F59E0B")
        }
    }
}

public struct PackageEntry: Identifiable, Codable, Equatable {
    public let id: String
    public let name: String
    public let description: String
    public let version: String
    public let category: String
    public let sizeLabel: String
    public let source: String
    public let tier: CompatibilityTier
    public let dependencies: [String]
    public let reason: String
    public var isInstalled: Bool
    public var installLog: String

    public init(
        id: String,
        name: String,
        description: String,
        version: String,
        category: String,
        sizeLabel: String,
        source: String,
        tier: CompatibilityTier,
        dependencies: [String] = [],
        reason: String,
        isInstalled: Bool = false,
        installLog: String = ""
    ) {
        self.id = id
        self.name = name
        self.description = description
        self.version = version
        self.category = category
        self.sizeLabel = sizeLabel
        self.source = source
        self.tier = tier
        self.dependencies = dependencies
        self.reason = reason
        self.isInstalled = isInstalled
        self.installLog = installLog
    }
}

// MARK: - Projects

public struct ProjectItem: Identifiable, Codable, Equatable {
    public let id: UUID
    public var name: String
    public var relativePath: String
    public var projectType: String
    public var language: String
    public var createdAt: Date
    public var updatedAt: Date
    public var runCommand: String
    public var gitBranch: String?
    public var isFavorite: Bool

    public init(
        id: UUID = UUID(),
        name: String,
        relativePath: String,
        projectType: String,
        language: String,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        runCommand: String = "",
        gitBranch: String? = nil,
        isFavorite: Bool = false
    ) {
        self.id = id
        self.name = name
        self.relativePath = relativePath
        self.projectType = projectType
        self.language = language
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.runCommand = runCommand
        self.gitBranch = gitBranch
        self.isFavorite = isFavorite
    }
}

// MARK: - Local Server

public struct ServerInstance: Identifiable, Equatable {
    public let id: UUID
    public var name: String
    public var port: UInt16
    public var documentRoot: URL
    public var isRunning: Bool
    public var startedAt: Date?
    public var logs: [String]
    public var lastError: String?

    public var localURLString: String {
        "http://127.0.0.1:\(port)"
    }

    public init(
        id: UUID = UUID(),
        name: String,
        port: UInt16 = 8080,
        documentRoot: URL,
        isRunning: Bool = false,
        startedAt: Date? = nil,
        logs: [String] = [],
        lastError: String? = nil
    ) {
        self.id = id
        self.name = name
        self.port = port
        self.documentRoot = documentRoot
        self.isRunning = isRunning
        self.startedAt = startedAt
        self.logs = logs
        self.lastError = lastError
    }
}

// MARK: - Appearance

public enum CursorShape: String, Codable, CaseIterable, Identifiable {
    case block = "Block"
    case bar = "Bar"
    case underline = "Underline"
    public var id: String { rawValue }
    public var arabicLabel: String {
        switch self {
        case .block: return "كتلة (Block)"
        case .bar: return "شريط (Bar)"
        case .underline: return "تسطير (Underline)"
        }
    }
}

public struct TerminalTheme: Identifiable, Codable, Equatable {
    public let id: String
    public let name: String
    public let backgroundHex: String
    public let textHex: String
    public let promptHex: String
    public let accentHex: String
    public let secondaryHex: String
    public let errorHex: String

    public static let presets: [TerminalTheme] = [
        TerminalTheme(
            id: "termiux", name: "Termiux",
            backgroundHex: "#050508", textHex: "#F1F5F9",
            promptHex: "#22C55E", accentHex: "#A855F7",
            secondaryHex: "#38BDF8", errorHex: "#F87171"
        ),
        TerminalTheme(
            id: "green", name: "Matrix",
            backgroundHex: "#020602", textHex: "#4ADE80",
            promptHex: "#22C55E", accentHex: "#86EFAC",
            secondaryHex: "#16A34A", errorHex: "#FB7185"
        ),
        TerminalTheme(
            id: "amber", name: "Amber",
            backgroundHex: "#080502", textHex: "#FCD34D",
            promptHex: "#F59E0B", accentHex: "#FB923C",
            secondaryHex: "#FDE68A", errorHex: "#EF4444"
        ),
        TerminalTheme(
            id: "cyan", name: "Cyan",
            backgroundHex: "#02080D", textHex: "#E0F2FE",
            promptHex: "#38BDF8", accentHex: "#22D3EE",
            secondaryHex: "#7DD3FC", errorHex: "#F43F5E"
        ),
        TerminalTheme(
            id: "navy", name: "Deep Navy",
            backgroundHex: "#0B0E17", textHex: "#E2E8F0",
            promptHex: "#34D399", accentHex: "#818CF8",
            secondaryHex: "#60A5FA", errorHex: "#F87171"
        ),
        TerminalTheme(
            id: "white", name: "Mono",
            backgroundHex: "#000000", textHex: "#FFFFFF",
            promptHex: "#E5E7EB", accentHex: "#A3A3A3",
            secondaryHex: "#D4D4D8", errorHex: "#FCA5A5"
        )
    ]
}

// MARK: - Color Hex Helper

public extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch cleaned.count {
        case 6:
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8:
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (255, 0, 0, 0)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue: Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}
