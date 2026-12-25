import Foundation

/// Manages the real sandboxed filesystem under `On My iPhone / TERMIUX MAJOR`.
/// Exposed to Apple Files via `UIFileSharingEnabled` and `LSSupportsOpeningDocumentsInPlace`.
public final class LocalFileSystemManager {
    public static let shared = LocalFileSystemManager()

    public let rootFolderName = "TERMIUX MAJOR"
    public let documentsURL: URL
    public let rootURL: URL
    public let homeURL: URL
    public let projectsURL: URL
    public let workspaceURL: URL
    public let configURL: URL
    public let logsURL: URL
    public let tempURL: URL
    public let downloadsURL: URL

    private let fm = FileManager.default

    public static let standardDirectories: [String] = [
        "bin",
        "etc",
        "home/major",
        "lib",
        "opt",
        "root",
        "tmp",
        "downloads",
        "usr/bin",
        "usr/lib",
        "usr/local/bin",
        "usr/share",
        "var/log",
        "var/cache",
        "workspace",
        "projects",
        "projects/welcome-web",
        ".config"
    ]

    public init(baseDocumentsURL: URL? = nil) {
        let docs = baseDocumentsURL ?? FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        self.documentsURL = docs
        // Place the Linux-compatible hierarchy directly inside Documents/ so Apple Files shows:
        // On My iPhone / TERMIUX MAJOR / ...
        self.rootURL = docs
        self.homeURL = docs.appendingPathComponent("home/major", isDirectory: true)
        self.projectsURL = docs.appendingPathComponent("projects", isDirectory: true)
        self.workspaceURL = docs.appendingPathComponent("workspace", isDirectory: true)
        self.configURL = docs.appendingPathComponent(".config", isDirectory: true)
        self.logsURL = docs.appendingPathComponent("var/log", isDirectory: true)
        self.tempURL = docs.appendingPathComponent("tmp", isDirectory: true)
        self.downloadsURL = docs.appendingPathComponent("downloads", isDirectory: true)
        bootstrapIfNeeded()
    }

    /// Creates the folder hierarchy only if missing; never deletes existing user data.
    public func bootstrapIfNeeded() {
        for rel in Self.standardDirectories {
            let dir = rootURL.appendingPathComponent(rel, isDirectory: true)
            if !fm.fileExists(atPath: dir.path) {
                try? fm.createDirectory(at: dir, withIntermediateDirectories: true)
            }
        }

        let readmeURL = rootURL.appendingPathComponent("README.md")
        if !fm.fileExists(atPath: readmeURL.path) {
            let content = """
            # TERMIUX MAJOR

            Local iOS Developer Terminal & Sandboxed Linux-Compatible Workspace.

            ## Honest Environment Note
            iOS does not permit executing an unmodified Linux kernel, apt binaries, or arbitrary native ELF executables inside a sandboxed App Store / sideloaded app without Jailbreak.
            This folder (`On My iPhone / TERMIUX MAJOR`) is a real local directory synced directly with Apple Files.

            ## Directory Structure
            - `bin/` — Registered compatible command definitions
            - `etc/` — Local environment configuration
            - `home/major/` — Your home directory (`~`)
            - `projects/` — Local projects & web servers
            - `workspace/` — General workspace
            - `var/log/` — Runtime & server logs
            - `tmp/` — Temporary files
            - `.config/` — User settings & shell profile
            """
            try? content.write(to: readmeURL, atomically: true, encoding: .utf8)
        }

        let welcomeIndex = rootURL.appendingPathComponent("projects/welcome-web/index.html")
        if !fm.fileExists(atPath: welcomeIndex.path) {
            let html = """
            <!doctype html>
            <html lang="ar" dir="rtl">
            <head>
              <meta charset="utf-8">
              <meta name="viewport" content="width=device-width, initial-scale=1">
              <title>TERMIUX MAJOR Local Server</title>
              <style>
                body { background:#050508; color:#f8fafc; font-family:-apple-system,sans-serif; display:flex; align-items:center; justify-content:center; min-height:100vh; margin:0; text-align:center; }
                .card { background:#0b0e17; border:1px solid #a855f7; border-radius:20px; padding:32px; max-width:420px; }
                h1 { color:#a855f7; margin:0 0 12px; }
                p { color:#cbd5e1; line-height:1.6; }
                code { background:#111827; color:#22c55e; padding:4px 8px; border-radius:6px; }
              </style>
            </head>
            <body>
              <div class="card">
                <h1>TERMIUX MAJOR</h1>
                <p>هذا الخادم المحلي يعمل فعليًا من داخل جهاز iPhone باستخدام <code>Network.framework</code>.</p>
                <p>عدّل هذا الملف من مدير الملفات أو محرر الأكواد وأعد تحديث الصفحة.</p>
              </div>
            </body>
            </html>
            """
            try? html.write(to: welcomeIndex, atomically: true, encoding: .utf8)
        }

        let profileURL = configURL.appendingPathComponent("profile.env")
        if !fm.fileExists(atPath: profileURL.path) {
            let profile = "USER=major\nSHELL=/bin/termiux-sh\nTERM=xterm-256color\nLANG=ar_SA.UTF-8\n"
            try? profile.write(to: profileURL, atomically: true, encoding: .utf8)
        }
    }

    // MARK: - Path Resolution (Sandbox Safe)

    public func virtualPath(for url: URL) -> String {
        let rootStd = rootURL.standardizedFileURL.path
        let targetStd = url.standardizedFileURL.path
        if targetStd == rootStd { return "/" }
        if targetStd.hasPrefix(rootStd) {
            let suffix = String(targetStd.dropFirst(rootStd.count))
            return suffix.hasPrefix("/") ? suffix : "/" + suffix
        }
        return "/"
    }

    public func resolve(path: String, relativeTo currentDir: URL) -> URL {
        let trimmed = path.trimmingCharacters(in: .whitespacesAndNewlines)
        let expanded: String
        if trimmed == "~" || trimmed.isEmpty {
            expanded = "/home/major"
        } else if trimmed.hasPrefix("~/") {
            expanded = "/home/major/" + String(trimmed.dropFirst(2))
        } else {
            expanded = trimmed
        }

        let candidate: URL
        if expanded.hasPrefix("/") {
            let clean = String(expanded.dropFirst())
            candidate = rootURL.appendingPathComponent(clean)
        } else {
            candidate = currentDir.appendingPathComponent(expanded)
        }

        let standardized = candidate.standardizedFileURL
        // Enforce strict sandbox boundary — never escape rootURL
        let rootPath = rootURL.standardizedFileURL.path
        if standardized.path == rootPath || standardized.path.hasPrefix(rootPath + "/") {
            return standardized
        }
        return rootURL
    }

    // MARK: - Directory Listing & CRUD

    public func listDirectory(at url: URL, includeHidden: Bool = false) -> [FileItem] {
        let keys: [URLResourceKey] = [.isDirectoryKey, .fileSizeKey, .contentModificationDateKey]
        guard let urls = try? fm.contentsOfDirectory(at: url, includingPropertiesForKeys: keys, options: []) else {
            return []
        }

        return urls.compactMap { itemURL in
            let name = itemURL.lastPathComponent
            if !includeHidden && name.hasPrefix(".") { return nil }
            let values = try? itemURL.resourceValues(forKeys: Set(keys))
            let isDir = values?.isDirectory ?? false
            let size = Int64(values?.fileSize ?? 0)
            let modified = values?.contentModificationDate ?? Date()
            let attrs = try? fm.attributesOfItem(atPath: itemURL.path)
            let posix = (attrs?[.posixPermissions] as? NSNumber)?.intValue ?? (isDir ? 0o755 : 0o644)
            let perm = Self.formatPermissions(isDir: isDir, posix: posix)
            return FileItem(
                url: itemURL,
                name: name,
                isDirectory: isDir,
                size: size,
                modifiedDate: modified,
                permissions: perm,
                fileExtension: itemURL.pathExtension
            )
        }
        .sorted {
            if $0.isDirectory != $1.isDirectory { return $0.isDirectory }
            return $0.name.localizedStandardCompare($1.name) == .orderedAscending
        }
    }

    public func readText(at url: URL) throws -> String {
        try String(contentsOf: url, encoding: .utf8)
    }

    public func writeText(_ text: String, to url: URL) throws {
        try text.write(to: url, atomically: true, encoding: .utf8)
    }

    public func createDirectory(at url: URL) throws {
        try fm.createDirectory(at: url, withIntermediateDirectories: true)
    }

    public func createFile(at url: URL, contents: String = "") throws {
        try contents.write(to: url, atomically: true, encoding: .utf8)
    }

    public func removeItem(at url: URL) throws {
        try fm.removeItem(at: url)
    }

    public func renameItem(at url: URL, to newName: String) throws -> URL {
        let target = url.deletingLastPathComponent().appendingPathComponent(newName)
        try fm.moveItem(at: url, to: target)
        return target
    }

    public func copyItem(from src: URL, to dst: URL) throws {
        if fm.fileExists(atPath: dst.path) { try fm.removeItem(at: dst) }
        try fm.copyItem(at: src, to: dst)
    }

    public func moveItem(from src: URL, to dst: URL) throws {
        if fm.fileExists(atPath: dst.path) { try fm.removeItem(at: dst) }
        try fm.moveItem(at: src, to: dst)
    }

    public func directorySize(at url: URL) -> Int64 {
        guard let enumerator = fm.enumerator(at: url, includingPropertiesForKeys: [.fileSizeKey, .isRegularFileKey]) else {
            return 0
        }
        var total: Int64 = 0
        for case let fileURL as URL in enumerator {
            if let values = try? fileURL.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey]),
               values.isRegularFile == true {
                total += Int64(values.fileSize ?? 0)
            }
        }
        return total
    }

    public func diskSpaceInfo() -> (totalBytes: Int64, freeBytes: Int64) {
        if let attrs = try? fm.attributesOfFileSystem(forPath: rootURL.path) {
            let total = (attrs[.systemSize] as? NSNumber)?.int64Value ?? 0
            let free = (attrs[.systemFreeSize] as? NSNumber)?.int64Value ?? 0
            return (total, free)
        }
        return (0, 0)
    }

    /// Creates a real backup snapshot folder under `var/backups/backup-<timestamp>`
    public func createBackupSnapshot() throws -> URL {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyyMMdd-HHmmss"
        let stamp = formatter.string(from: Date())
        let backupsRoot = rootURL.appendingPathComponent("var/backups", isDirectory: true)
        try fm.createDirectory(at: backupsRoot, withIntermediateDirectories: true)
        let dest = backupsRoot.appendingPathComponent("backup-\(stamp)", isDirectory: true)
        try fm.createDirectory(at: dest, withIntermediateDirectories: true)

        for folder in ["home", "projects", "workspace", ".config"] {
            let src = rootURL.appendingPathComponent(folder)
            if fm.fileExists(atPath: src.path) {
                try? fm.copyItem(at: src, to: dest.appendingPathComponent(folder))
            }
        }
        return dest
    }

    public func appendLog(_ line: String, file: String = "termiux.log") {
        let logFile = logsURL.appendingPathComponent(file)
        let stamp = ISO8601DateFormatter().string(from: Date())
        let entry = "[\(stamp)] \(line)\n"
        if let data = entry.data(using: .utf8) {
            if fm.fileExists(atPath: logFile.path),
               let handle = try? FileHandle(forWritingTo: logFile) {
                handle.seekToEndOfFile()
                handle.write(data)
                try? handle.close()
            } else {
                try? data.write(to: logFile)
            }
        }
    }

    public static func formatPermissions(isDir: Bool, posix: Int) -> String {
        let typeChar = isDir ? "d" : "-"
        let masks = [0o400, 0o200, 0o100, 0o040, 0o020, 0o010, 0o004, 0o002, 0o001]
        let chars = ["r", "w", "x", "r", "w", "x", "r", "w", "x"]
        return typeChar + zip(masks, chars).map { (posix & $0) != 0 ? $1 : "-" }.joined()
    }
}
