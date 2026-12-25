import Foundation
import SwiftUI

/// Represents one completely independent terminal window/session.
@MainActor
public final class TerminalSession: Identifiable, ObservableObject {
    public let id: UUID
    @Published public var title: String
    @Published public var currentDirectory: URL
    @Published public var lines: [TerminalLine] = []
    @Published public var inputText: String = ""
    @Published public var history: [String] = []
    @Published public var historyIndex: Int = -1
    @Published public var status: ExecutionStatus = .idle
    @Published public var lastDuration: TimeInterval = 0
    @Published public var env: [String: String]
    @Published public var ctrlActive: Bool = false
    @Published public var altActive: Bool = false
    @Published public var fontSizeOverride: Double? = nil
    @Published public var themeIdOverride: String? = nil

    private let engine: CommandExecutionEngine
    private let fs: LocalFileSystemManager
    private var runningTask: Task<Void, Never>?

    public init(
        id: UUID = UUID(),
        title: String,
        cwd: URL? = nil,
        fs: LocalFileSystemManager = .shared
    ) {
        self.id = id
        self.title = title
        self.fs = fs
        let startDir = cwd ?? fs.homeURL
        self.currentDirectory = startDir
        self.engine = CommandExecutionEngine(fs: fs)
        self.env = [
            "USER": "major",
            "HOME": "/home/major",
            "PWD": fs.virtualPath(for: startDir),
            "TERM": "xterm-256color",
            "SHELL": "/bin/termiux-sh"
        ]
        appendBanner()
    }

    public var promptPrefix: String {
        let v = fs.virtualPath(for: currentDirectory)
        let display = v == "/home/major" ? "~" : v
        return "major@iphone:\(display)$ "
    }

    private func appendBanner() {
        lines.append(TerminalLine(
            text: "\u{001B}[35mTERMIUX MAJOR\u{001B}[0m — Local iOS Sandbox Shell",
            kind: .system
        ))
        lines.append(TerminalLine(
            text: "Type \u{001B}[32mhelp\u{001B}[0m for native commands or \u{001B}[36mcompat\u{001B}[0m for honest iOS runtime compatibility.",
            kind: .info
        ))
    }

    public func submit(_ raw: String? = nil, scrollbackLimit: Int = 2000, ssh: SSHClientManager? = nil) {
        let cmd = (raw ?? inputText).trimmingCharacters(in: .whitespacesAndNewlines)
        inputText = ""
        guard !cmd.isEmpty else { return }

        if history.last != cmd { history.append(cmd) }
        historyIndex = history.count

        lines.append(TerminalLine(text: promptPrefix + cmd, kind: .prompt))
        status = .running

        let startCwd = currentDirectory
        let startEnv = env
        let histSnapshot = history

        runningTask?.cancel()
        runningTask = Task {
            if cmd == "ssh disconnect" || cmd == "exit" && (ssh?.isConnected == true) {
                ssh?.disconnect()
                self.lines.append(TerminalLine(text: "Disconnected from SSH. Back to local iOS sandbox.", kind: .info))
                self.status = .idle
                return
            }
            if cmd == "ssh status" {
                let msg = (ssh?.isConnected == true)
                    ? "SSH connected: \(ssh!.activeUser)@\(ssh!.activeHost)"
                    : "SSH disconnected (local mode). Open Settings -> SSH to connect."
                self.lines.append(TerminalLine(text: msg, kind: .info))
                self.status = .idle
                return
            }
            var cwdCopy = startCwd
            var envCopy = startEnv
            let result: CommandResult
            if let ssh, ssh.isConnected {
                result = await ssh.execute(cmd)
            } else {
                result = await engine.execute(rawLine: cmd, cwd: &cwdCopy, env: &envCopy, history: histSnapshot)
            }
            self.currentDirectory = cwdCopy
            self.env = envCopy
            self.lastDuration = result.duration
            self.status = result.status

            if result.stdout == "__TERMIUX_CLEAR__" {
                self.lines.removeAll()
                self.status = .idle
                return
            }
            if !result.stdout.isEmpty {
                for line in result.stdout.components(separatedBy: .newlines) {
                    self.lines.append(TerminalLine(text: line, kind: .stdout))
                }
            }
            if !result.stderr.isEmpty {
                for line in result.stderr.components(separatedBy: .newlines) {
                    self.lines.append(TerminalLine(text: line, kind: .stderr))
                }
            }
            if self.lines.count > scrollbackLimit {
                self.lines.removeFirst(self.lines.count - scrollbackLimit)
            }
            self.fs.appendLog("[\(self.title)] \(cmd) -> exit \(result.exitCode)")
        }
    }

    public func cancelRunningCommand() {
        runningTask?.cancel()
        runningTask = nil
        status = .cancelled
        lines.append(TerminalLine(text: "^C", kind: .stderr))
    }

    public func autocompleteCurrentInput() {
        let matches = engine.autocomplete(prefix: inputText, cwd: currentDirectory)
        guard !matches.isEmpty else { return }
        if matches.count == 1 {
            if let space = inputText.lastIndex(of: " ") {
                inputText = String(inputText[...space]) + matches[0]
            } else {
                inputText = matches[0]
            }
        } else {
            lines.append(TerminalLine(text: matches.joined(separator: "  "), kind: .info))
        }
    }

    public func historyUp() {
        guard !history.isEmpty else { return }
        historyIndex = max(0, historyIndex - 1)
        inputText = history[historyIndex]
    }

    public func historyDown() {
        guard !history.isEmpty else { return }
        historyIndex = min(history.count, historyIndex + 1)
        inputText = historyIndex < history.count ? history[historyIndex] : ""
    }

    public func clear() {
        lines.removeAll()
    }
}

@MainActor
public final class SessionManager: ObservableObject {
    @Published public var sessions: [TerminalSession] = []
    @Published public var activeSessionId: UUID
    @Published public var splitViewEnabled: Bool = false
    @Published public var secondarySessionId: UUID? = nil

    private let fs: LocalFileSystemManager

    public init(fs: LocalFileSystemManager = .shared) {
        self.fs = fs
        let main = TerminalSession(title: "Main Shell", cwd: fs.homeURL, fs: fs)
        let server = TerminalSession(title: "Local Server", cwd: fs.projectsURL, fs: fs)
        let work = TerminalSession(title: "Workspace", cwd: fs.workspaceURL, fs: fs)
        self.sessions = [main, server, work]
        self.activeSessionId = main.id
        self.secondarySessionId = server.id
    }

    public var activeSession: TerminalSession {
        sessions.first(where: { $0.id == activeSessionId }) ?? sessions[0]
    }

    public var secondarySession: TerminalSession? {
        guard let id = secondarySessionId else { return nil }
        return sessions.first(where: { $0.id == id })
    }

    @discardableResult
    public func createSession(title: String? = nil, cwd: URL? = nil) -> TerminalSession {
        let name = title ?? "Window \(sessions.count + 1)"
        let session = TerminalSession(title: name, cwd: cwd ?? fs.homeURL, fs: fs)
        sessions.append(session)
        activeSessionId = session.id
        return session
    }

    public func duplicateSession(_ session: TerminalSession) {
        let copy = TerminalSession(title: "\(session.title) Copy", cwd: session.currentDirectory, fs: fs)
        sessions.append(copy)
        activeSessionId = copy.id
    }

    public func closeSession(id: UUID) {
        guard sessions.count > 1 else { return }
        sessions.removeAll { $0.id == id }
        if activeSessionId == id { activeSessionId = sessions[0].id }
        if secondarySessionId == id { secondarySessionId = sessions.first?.id }
    }

    public func renameSession(id: UUID, to newName: String) {
        guard let s = sessions.first(where: { $0.id == id }) else { return }
        let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { s.title = trimmed }
    }
}
