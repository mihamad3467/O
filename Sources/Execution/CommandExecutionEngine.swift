import Foundation
import JavaScriptCore
import UIKit

/// Real sandbox-compliant command execution engine for TERMIUX MAJOR.
/// Supports piping (`|`), output redirection (`>`, `>>`), environment variable expansion,
/// JavaScriptCore execution (`js`), real URLSession `curl`, real FileManager CRUD,
/// and honest reporting for tools restricted by iOS.
public protocol CommandExecuting {
    func execute(
        rawLine: String,
        cwd: inout URL,
        env: inout [String: String],
        history: [String]
    ) async -> CommandResult
}

public final class CommandExecutionEngine: CommandExecuting {
    private let fs: LocalFileSystemManager
    private let startTime: Date

    public static let supportedCommands: [String] = [
        "help", "clear", "pwd", "cd", "ls", "mkdir", "touch", "cat", "head", "tail",
        "echo", "cp", "mv", "rm", "find", "grep", "wc", "sort", "uniq", "tree",
        "whoami", "uname", "date", "env", "export", "history", "which", "type",
        "du", "df", "curl", "js", "compat", "neofetch", "pkg", "cat-readme"
    ]

    public init(fs: LocalFileSystemManager = .shared, startTime: Date = Date()) {
        self.fs = fs
        self.startTime = startTime
    }

    public func autocomplete(prefix: String, cwd: URL) -> [String] {
        let trimmed = prefix.trimmingCharacters(in: .whitespaces)
        if !trimmed.contains(" ") {
            let cmds = Self.supportedCommands.filter { $0.hasPrefix(trimmed.lowercased()) }
            return cmds.sorted()
        }
        let parts = trimmed.split(separator: " ", omittingEmptySubsequences: false).map(String.init)
        guard let last = parts.last else { return [] }
        let items = fs.listDirectory(at: cwd, includeHidden: true)
        return items.map { $0.isDirectory ? $0.name + "/" : $0.name }
            .filter { $0.lowercased().hasPrefix(last.lowercased()) }
            .sorted()
    }

    public func execute(
        rawLine: String,
        cwd: inout URL,
        env: inout [String: String],
        history: [String]
    ) async -> CommandResult {
        let began = Date()
        let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !line.isEmpty else {
            return CommandResult(command: rawLine, stdout: "", exitCode: 0, status: .succeeded, duration: 0)
        }

        // Handle output redirection (`>>` or `>`)
        var redirectAppend = false
        var redirectPath: String?
        var commandPart = line

        if let range = line.range(of: ">>") {
            redirectAppend = true
            commandPart = String(line[..<range.lowerBound]).trimmingCharacters(in: .whitespaces)
            redirectPath = String(line[range.upperBound...]).trimmingCharacters(in: .whitespaces)
        } else if let range = line.range(of: ">") {
            commandPart = String(line[..<range.lowerBound]).trimmingCharacters(in: .whitespaces)
            redirectPath = String(line[range.upperBound...]).trimmingCharacters(in: .whitespaces)
        }

        // Support piping (`cmd1 | cmd2 | cmd3`)
        let segments = commandPart.split(separator: "|").map { $0.trimmingCharacters(in: .whitespaces) }
        var pipedInput: String? = nil
        var finalResult = CommandResult(command: rawLine)

        for seg in segments {
            if Task.isCancelled {
                return CommandResult(
                    command: rawLine,
                    stdout: finalResult.stdout,
                    stderr: "^C (Cancelled)",
                    exitCode: 130,
                    status: .cancelled,
                    duration: Date().timeIntervalSince(began)
                )
            }
            let expanded = expandEnv(seg, env: env, cwd: cwd)
            let tokens = tokenize(expanded)
            guard let cmd = tokens.first else { continue }
            let args = Array(tokens.dropFirst())
            finalResult = await runSingle(cmd: cmd, args: args, stdin: pipedInput, raw: rawLine, cwd: &cwd, env: &env, history: history)
            if finalResult.exitCode != 0 && segments.count > 1 {
                break
            }
            pipedInput = finalResult.stdout
        }

        // Apply redirection to real file inside sandbox
        if let targetPath = redirectPath, !targetPath.isEmpty, finalResult.exitCode == 0 {
            let url = fs.resolve(path: targetPath, relativeTo: cwd)
            do {
                if redirectAppend, let existing = try? fs.readText(at: url) {
                    try fs.writeText(existing + finalResult.stdout + (finalResult.stdout.hasSuffix("\n") ? "" : "\n"), to: url)
                } else {
                    try fs.writeText(finalResult.stdout, to: url)
                }
                finalResult = CommandResult(
                    command: rawLine,
                    stdout: "",
                    stderr: finalResult.stderr,
                    exitCode: 0,
                    status: .succeeded,
                    duration: Date().timeIntervalSince(began)
                )
            } catch {
                return CommandResult(
                    command: rawLine,
                    stderr: "redirection error: \(error.localizedDescription)",
                    exitCode: 1,
                    status: .failed,
                    duration: Date().timeIntervalSince(began)
                )
            }
        }

        return CommandResult(
            command: rawLine,
            stdout: finalResult.stdout,
            stderr: finalResult.stderr,
            exitCode: finalResult.exitCode,
            status: finalResult.status,
            duration: Date().timeIntervalSince(began)
        )
    }

    private func runSingle(
        cmd: String,
        args: [String],
        stdin: String?,
        raw: String,
        cwd: inout URL,
        env: inout [String: String],
        history: [String]
    ) async -> CommandResult {
        switch cmd {
        case "help":
            let out = """
            \u{001B}[35mTERMIUX MAJOR — Built-in Local Commands\u{001B}[0m
            Files:    pwd, cd, ls [-la], mkdir [-p], touch, cat, head, tail, cp, mv, rm [-r], find, tree, du
            Text:     echo, grep, wc, sort, uniq
            System:   whoami, uname [-a], date, env, export, history, which, type, df, clear, neofetch
            Runtime:  js <code> (real Apple JavaScriptCore), curl <url> (real URLSession GET/HEAD)
            Status:   compat (honest iOS compatibility matrix), pkg list|verify|info <name>
            Pipes:    Supports |, >, and >> inside On My iPhone / TERMIUX MAJOR
            """
            return ok(raw, out)

        case "clear":
            return ok(raw, "__TERMIUX_CLEAR__")

        case "pwd":
            return ok(raw, fs.virtualPath(for: cwd))

        case "cd":
            let target = args.first ?? "~"
            let resolved = fs.resolve(path: target, relativeTo: cwd)
            var isDir: ObjCBool = false
            if FileManager.default.fileExists(atPath: resolved.path, isDirectory: &isDir), isDir.boolValue {
                cwd = resolved
                env["PWD"] = fs.virtualPath(for: cwd)
                return ok(raw, "")
            }
            return err(raw, "cd: \(target): No such directory")

        case "ls":
            let flags = args.filter { $0.hasPrefix("-") }.joined()
            let showAll = flags.contains("a")
            let longFmt = flags.contains("l")
            let pathArg = args.first { !$0.hasPrefix("-") }
            let targetDir = pathArg != nil ? fs.resolve(path: pathArg!, relativeTo: cwd) : cwd
            let items = fs.listDirectory(at: targetDir, includeHidden: showAll)
            if longFmt {
                let df = DateFormatter()
                df.dateFormat = "MMM dd HH:mm"
                let lines = items.map { item -> String in
                    let nameColor = item.isDirectory ? "\u{001B}[35m\(item.name)/\u{001B}[0m" : item.name
                    return "\(item.permissions)  \(item.formattedSize.padding(toLength: 8, withPad: " ", startingAt: 0))  \(df.string(from: item.modifiedDate))  \(nameColor)"
                }
                return ok(raw, lines.joined(separator: "\n"))
            } else {
                let names = items.map { $0.isDirectory ? "\u{001B}[35m\($0.name)/\u{001B}[0m" : $0.name }
                return ok(raw, names.joined(separator: "  "))
            }

        case "mkdir":
            let paths = args.filter { !$0.hasPrefix("-") }
            guard !paths.isEmpty else { return err(raw, "mkdir: missing operand") }
            for p in paths {
                do { try fs.createDirectory(at: fs.resolve(path: p, relativeTo: cwd)) }
                catch { return err(raw, "mkdir: \(p): \(error.localizedDescription)") }
            }
            return ok(raw, "")

        case "touch":
            guard !args.isEmpty else { return err(raw, "touch: missing file operand") }
            for p in args {
                let url = fs.resolve(path: p, relativeTo: cwd)
                if !FileManager.default.fileExists(atPath: url.path) {
                    do { try fs.createFile(at: url, contents: "") }
                    catch { return err(raw, "touch: \(p): \(error.localizedDescription)") }
                }
            }
            return ok(raw, "")

        case "cat":
            if let text = stdin, args.isEmpty { return ok(raw, text) }
            guard let target = args.first else { return err(raw, "cat: missing file operand") }
            let url = fs.resolve(path: target, relativeTo: cwd)
            do { return ok(raw, try fs.readText(at: url)) }
            catch { return err(raw, "cat: \(target): \(error.localizedDescription)") }

        case "head":
            let n = parseLineCount(args: args, defaultCount: 10)
            let content = resolveTextInput(args: args, stdin: stdin, cwd: cwd)
            guard let text = content else { return err(raw, "head: file not found") }
            return ok(raw, text.components(separatedBy: .newlines).prefix(n).joined(separator: "\n"))

        case "tail":
            let n = parseLineCount(args: args, defaultCount: 10)
            let content = resolveTextInput(args: args, stdin: stdin, cwd: cwd)
            guard let text = content else { return err(raw, "tail: file not found") }
            return ok(raw, text.components(separatedBy: .newlines).suffix(n).joined(separator: "\n"))

        case "echo":
            return ok(raw, args.joined(separator: " "))

        case "cp":
            guard args.count >= 2 else { return err(raw, "cp: usage: cp <source> <dest>") }
            let src = fs.resolve(path: args[0], relativeTo: cwd)
            let dst = fs.resolve(path: args[1], relativeTo: cwd)
            do { try fs.copyItem(from: src, to: dst); return ok(raw, "") }
            catch { return err(raw, "cp: \(error.localizedDescription)") }

        case "mv":
            guard args.count >= 2 else { return err(raw, "mv: usage: mv <source> <dest>") }
            let src = fs.resolve(path: args[0], relativeTo: cwd)
            let dst = fs.resolve(path: args[1], relativeTo: cwd)
            do { try fs.moveItem(from: src, to: dst); return ok(raw, "") }
            catch { return err(raw, "mv: \(error.localizedDescription)") }

        case "rm":
            let paths = args.filter { !$0.hasPrefix("-") }
            guard !paths.isEmpty else { return err(raw, "rm: missing operand") }
            for p in paths {
                let url = fs.resolve(path: p, relativeTo: cwd)
                if url.standardizedFileURL.path == fs.rootURL.standardizedFileURL.path {
                    return err(raw, "rm: refusing to remove sandbox root directory")
                }
                do { try fs.removeItem(at: url) }
                catch { return err(raw, "rm: \(p): \(error.localizedDescription)") }
            }
            return ok(raw, "")

        case "find":
            let start = args.first.map { fs.resolve(path: $0, relativeTo: cwd) } ?? cwd
            guard let en = FileManager.default.enumerator(at: start, includingPropertiesForKeys: nil) else {
                return ok(raw, "")
            }
            var out: [String] = []
            for case let u as URL in en {
                out.append(fs.virtualPath(for: u))
                if out.count >= 300 { out.append("... (truncated at 300 entries)"); break }
            }
            return ok(raw, out.joined(separator: "\n"))

        case "tree":
            let start = args.first.map { fs.resolve(path: $0, relativeTo: cwd) } ?? cwd
            return ok(raw, buildTree(url: start, prefix: "", depth: 0, maxDepth: 3))

        case "grep":
            guard let pattern = args.first else { return err(raw, "grep: missing pattern") }
            let rest = Array(args.dropFirst())
            let sourceText: String?
            if let s = stdin, rest.isEmpty { sourceText = s }
            else if let file = rest.first { sourceText = try? fs.readText(at: fs.resolve(path: file, relativeTo: cwd)) }
            else { sourceText = nil }
            guard let text = sourceText else { return err(raw, "grep: no input") }
            let matches = text.components(separatedBy: .newlines).filter { $0.localizedCaseInsensitiveContains(pattern) }
            return ok(raw, matches.joined(separator: "\n"))

        case "wc":
            let content = resolveTextInput(args: args, stdin: stdin, cwd: cwd)
            guard let text = content else { return err(raw, "wc: no input") }
            let lines = text.isEmpty ? 0 : text.components(separatedBy: .newlines).count
            let words = text.split { $0.isWhitespace || $0.isNewline }.count
            let bytes = text.utf8.count
            return ok(raw, "\(lines) lines  \(words) words  \(bytes) bytes")

        case "sort":
            let content = resolveTextInput(args: args, stdin: stdin, cwd: cwd)
            guard let text = content else { return err(raw, "sort: no input") }
            return ok(raw, text.components(separatedBy: .newlines).sorted().joined(separator: "\n"))

        case "uniq":
            let content = resolveTextInput(args: args, stdin: stdin, cwd: cwd)
            guard let text = content else { return err(raw, "uniq: no input") }
            var out: [String] = []
            for line in text.components(separatedBy: .newlines) where out.last != line { out.append(line) }
            return ok(raw, out.joined(separator: "\n"))

        case "whoami":
            return ok(raw, env["USER"] ?? "major")

        case "uname":
            let ver = await MainActor.run { UIDevice.current.systemVersion }
            if args.contains("-a") {
                return ok(raw, "iOS-Sandbox TERMIUX-MAJOR \(ver) arm64 (No Linux Kernel)")
            }
            return ok(raw, "iOS-Sandbox")

        case "date":
            let df = DateFormatter()
            df.dateStyle = .full
            df.timeStyle = .medium
            return ok(raw, df.string(from: Date()))

        case "env":
            let out = env.sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" }.joined(separator: "\n")
            return ok(raw, out)

        case "export":
            for pair in args {
                let kv = pair.split(separator: "=", maxSplits: 1)
                if kv.count == 2 { env[String(kv[0])] = String(kv[1]) }
            }
            return ok(raw, "")

        case "history":
            let out = history.enumerated().map { "\($0.offset + 1)  \($0.element)" }.joined(separator: "\n")
            return ok(raw, out)

        case "which", "type":
            guard let target = args.first else { return err(raw, "\(cmd): missing operand") }
            if Self.supportedCommands.contains(target) {
                return ok(raw, "/bin/\(target) (TERMIUX native built-in)")
            }
            return err(raw, "\(target): not installed natively in iOS sandbox (run 'compat' for details)")

        case "du":
            let target = args.first.map { fs.resolve(path: $0, relativeTo: cwd) } ?? cwd
            let bytes = fs.directorySize(at: target)
            return ok(raw, "\(ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file))  \(fs.virtualPath(for: target))")

        case "df":
            let info = fs.diskSpaceInfo()
            let used = max(0, info.totalBytes - info.freeBytes)
            let f = ByteCountFormatter()
            f.countStyle = .file
            return ok(raw, "Total: \(f.string(fromByteCount: info.totalBytes))  Used: \(f.string(fromByteCount: used))  Free: \(f.string(fromByteCount: info.freeBytes))")

        case "js":
            let code = args.joined(separator: " ")
            guard !code.isEmpty else { return err(raw, "js: usage: js \"1 + 2 * 3\"") }
            guard let ctx = JSContext() else { return err(raw, "js: failed to initialize JavaScriptCore") }
            var jsError: String?
            ctx.exceptionHandler = { _, exc in jsError = exc?.toString() }
            let val = ctx.evaluateScript(code)
            if let jsError { return err(raw, "JS Error: \(jsError)") }
            return ok(raw, val?.toString() ?? "undefined")

        case "curl":
            guard let urlStr = args.first(where: { !$0.hasPrefix("-") }),
                  let url = URL(string: urlStr) else {
                return err(raw, "curl: usage: curl [-I] <https://example.com>")
            }
            let headOnly = args.contains("-I") || args.contains("--head")
            var req = URLRequest(url: url, timeoutInterval: 15)
            req.httpMethod = headOnly ? "HEAD" : "GET"
            do {
                let (data, response) = try await URLSession.shared.data(for: req)
                if let http = response as? HTTPURLResponse {
                    if headOnly {
                        let headers = http.allHeaderFields.map { "\($0.key): \($0.value)" }.joined(separator: "\n")
                        return ok(raw, "HTTP \(http.statusCode)\n\(headers)")
                    }
                    let body = String(data: data.prefix(8192), encoding: .utf8) ?? "<binary \(data.count) bytes>"
                    let note = data.count > 8192 ? "\n... (truncated from \(data.count) bytes)" : ""
                    return ok(raw, body + note)
                }
                return ok(raw, String(data: data.prefix(4096), encoding: .utf8) ?? "")
            } catch {
                return err(raw, "curl: \(error.localizedDescription)")
            }

        case "compat":
            let list = CompatibilityMatrix.defaultPackages()
            let lines = list.map { p in
                let c: String
                switch p.tier {
                case .localNative: c = "\u{001B}[32m"
                case .localCompatible: c = "\u{001B}[36m"
                case .apiIntegration: c = "\u{001B}[35m"
                case .unsupported: c = "\u{001B}[33m"
                }
                return "\(c)[\(p.tier.rawValue)]\u{001B}[0m  \(p.name)"
            }
            return ok(raw, lines.joined(separator: "\n"))

        case "neofetch":
            let devInfo = await MainActor.run {
                (UIDevice.current.model, UIDevice.current.systemName, UIDevice.current.systemVersion)
            }
            let disk = fs.diskSpaceInfo()
            let freeStr = ByteCountFormatter.string(fromByteCount: disk.freeBytes, countStyle: .file)
            let uptimeSec = Int(Date().timeIntervalSince(startTime))
            let pkgCount = CompatibilityMatrix.defaultPackages().filter { $0.isInstalled }.count
            let art = """
            \u{001B}[35m  _____ __  __ \u{001B}[0m   \u{001B}[32mmajor@iphone\u{001B}[0m
            \u{001B}[35m |_   _|  \\/  |\u{001B}[0m   OS: \(devInfo.1) \(devInfo.2) (iOS Sandbox)
            \u{001B}[35m   | | | |\\/| |\u{001B}[0m   Host: \(devInfo.0) (arm64)
            \u{001B}[35m   | | | |  | |\u{001B}[0m   Env: TERMIUX Compatibility Layer
            \u{001B}[35m   |_| |_|  |_|\u{001B}[0m   Shell: termiux-sh (native Swift)
                              Uptime: \(uptimeSec)s
                              Registered: \(pkgCount) native/API packs
                              Free Disk: \(freeStr)
                              Files Path: On My iPhone / TERMIUX MAJOR
            """
            return ok(raw, art)

        case "pkg":
            let sub = args.first ?? "list"
            let list = CompatibilityMatrix.defaultPackages()
            if sub == "list" {
                return ok(raw, list.map { "\($0.isInstalled ? "[installed]" : "[available]") \($0.name) — \($0.tier.rawValue)" }.joined(separator: "\n"))
            }
            if sub == "verify" {
                return await MainActor.run { LocalPackageManager(fs: fs).verifyAll() }
            }
            if sub == "info", let name = args.dropFirst().first,
               let p = list.first(where: { $0.id == name || $0.name.lowercased().contains(name.lowercased()) }) {
                return ok(raw, "\(p.name) (\(p.tier.rawValue))\nVersion: \(p.version)\nSource: \(p.source)\nReason: \(p.reason)")
            }
            return err(raw, "pkg: usage: pkg list | pkg verify | pkg info <name>")

        case "python", "python3", "node", "npm", "apt", "apt-get", "sudo", "git", "gcc", "clang", "rustc", "go", "java", "php", "ruby", "cmake", "make":
            let entry = CompatibilityMatrix.defaultPackages().first {
                $0.id.contains(cmd) || $0.name.lowercased().contains(cmd)
            }
            let reason = entry?.reason ?? "Not installed inside the iOS app sandbox."
            return CommandResult(
                command: raw,
                stderr: "\u{001B}[33m\(cmd): unavailable locally in this iOS build.\u{001B}[0m\nReason: \(reason)\nTip: Run 'compat' to view real native commands & API adapters.",
                exitCode: 127,
                status: .unsupported
            )

        case "gemini", "claude", "hermes":
            let keyName = cmd == "gemini" ? "GEMINI_API_KEY" : (cmd == "claude" ? "ANTHROPIC_API_KEY" : "HERMES_API_URL")
            let hasKey = KeychainStore.shared.exists(key: keyName)
            let msg = hasKey
                ? "\(cmd): API credential found in Keychain. Open Tools tab to configure adapter requests."
                : "\(cmd): not running locally on iOS (API Integration tier).\nAdd \(keyName) in Settings -> Keychain Vault."
            return CommandResult(command: raw, stdout: msg, exitCode: hasKey ? 0 : 126, status: .unsupported)

        default:
            return CommandResult(
                command: raw,
                stderr: "termiux-sh: command not found: \(cmd)\nType 'help' for real built-in commands or 'compat' for iOS compatibility.",
                exitCode: 127,
                status: .failed
            )
        }
    }

    // MARK: - Helpers

    private func ok(_ raw: String, _ out: String) -> CommandResult {
        CommandResult(command: raw, stdout: out, exitCode: 0, status: .succeeded)
    }

    private func err(_ raw: String, _ msg: String) -> CommandResult {
        CommandResult(command: raw, stderr: msg, exitCode: 1, status: .failed)
    }

    private func expandEnv(_ s: String, env: [String: String], cwd: URL) -> String {
        var out = s
        out = out.replacingOccurrences(of: "$PWD", with: fs.virtualPath(for: cwd))
        for (k, v) in env {
            out = out.replacingOccurrences(of: "$\(k)", with: v)
        }
        return out
    }

    private func tokenize(_ input: String) -> [String] {
        var tokens: [String] = []
        var current = ""
        var quote: Character? = nil
        for ch in input {
            if let q = quote {
                if ch == q { quote = nil } else { current.append(ch) }
            } else if ch == "\"" || ch == "'" {
                quote = ch
            } else if ch.isWhitespace {
                if !current.isEmpty { tokens.append(current); current = "" }
            } else {
                current.append(ch)
            }
        }
        if !current.isEmpty { tokens.append(current) }
        return tokens
    }

    private func parseLineCount(args: [String], defaultCount: Int) -> Int {
        if let idx = args.firstIndex(of: "-n"), idx + 1 < args.count, let n = Int(args[idx + 1]) {
            return max(1, n)
        }
        return defaultCount
    }

    private func resolveTextInput(args: [String], stdin: String?, cwd: URL) -> String? {
        if let s = stdin, args.allSatisfy({ $0.hasPrefix("-") }) { return s }
        if let file = args.last(where: { !$0.hasPrefix("-") && Int($0) == nil }) {
            return try? fs.readText(at: fs.resolve(path: file, relativeTo: cwd))
        }
        return stdin
    }

    private func buildTree(url: URL, prefix: String, depth: Int, maxDepth: Int) -> String {
        if depth > maxDepth { return "" }
        let items = fs.listDirectory(at: url, includeHidden: false)
        var lines: [String] = []
        if depth == 0 { lines.append(fs.virtualPath(for: url)) }
        for (idx, item) in items.enumerated() {
            let last = idx == items.count - 1
            let branch = last ? "└── " : "├── "
            lines.append("\(prefix)\(branch)\(item.name)\(item.isDirectory ? "/" : "")")
            if item.isDirectory && depth < maxDepth {
                let nextPrefix = prefix + (last ? "    " : "│   ")
                let sub = buildTree(url: item.url, prefix: nextPrefix, depth: depth + 1, maxDepth: maxDepth)
                if !sub.isEmpty { lines.append(sub) }
            }
        }
        return lines.joined(separator: "\n")
    }
}
