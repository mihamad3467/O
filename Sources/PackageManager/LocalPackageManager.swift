import Foundation

/// Real local package registry backed by `var/cache/packages.json` and `opt/`.
/// Strictly refuses to fake-install unsupported Linux/ELF/apt tools.
@MainActor
public final class LocalPackageManager: ObservableObject {
    @Published public private(set) var packages: [PackageEntry] = []
    private let fs: LocalFileSystemManager
    private let registryURL: URL

    public init(fs: LocalFileSystemManager = .shared) {
        self.fs = fs
        self.registryURL = fs.rootURL.appendingPathComponent("var/cache/packages.json")
        load()
    }

    public func load() {
        if let data = try? Data(contentsOf: registryURL),
           let saved = try? JSONDecoder().decode([PackageEntry].self, from: data),
           !saved.isEmpty {
            self.packages = saved
        } else {
            self.packages = CompatibilityMatrix.defaultPackages()
            save()
        }
    }

    private func save() {
        if let data = try? JSONEncoder().encode(packages) {
            try? data.write(to: registryURL, options: .atomic)
        }
    }

    public func search(_ query: String) -> [PackageEntry] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return packages }
        return packages.filter {
            $0.name.lowercased().contains(q) ||
            $0.description.lowercased().contains(q) ||
            $0.category.lowercased().contains(q) ||
            $0.tier.rawValue.lowercased().contains(q)
        }
    }

    public var installedCount: Int {
        packages.filter { $0.isInstalled }.count
    }

    /// Installs only Local Native / Local Compatible / API Adapter packages truthfully.
    public func install(id: String) -> CommandResult {
        guard let idx = packages.firstIndex(where: { $0.id == id }) else {
            return CommandResult(command: "pkg install \(id)", stderr: "pkg: package '\(id)' not found.", exitCode: 1, status: .failed)
        }
        var pkg = packages[idx]
        if pkg.tier == .unsupported {
            let msg = "pkg: '\(pkg.name)' is NOT supported natively on non-jailbroken iOS.\nReason: \(pkg.reason)"
            return CommandResult(command: "pkg install \(id)", stderr: msg, exitCode: 126, status: .unsupported)
        }
        if pkg.isInstalled {
            return CommandResult(command: "pkg install \(id)", stdout: "'\(pkg.name)' is already registered (\(pkg.version)).", exitCode: 0, status: .succeeded)
        }

        // Write real manifest file in opt/<id>/manifest.json
        let optDir = fs.rootURL.appendingPathComponent("opt/\(pkg.id)", isDirectory: true)
        try? fs.createDirectory(at: optDir)
        let manifest = optDir.appendingPathComponent("manifest.json")
        pkg.isInstalled = true
        pkg.installLog = "Registered on \(ISO8601DateFormatter().string(from: Date()))"
        packages[idx] = pkg
        if let data = try? JSONEncoder().encode(pkg) {
            try? data.write(to: manifest, options: .atomic)
        }
        save()
        fs.appendLog("pkg install \(pkg.id) -> registered (\(pkg.tier.rawValue))")
        return CommandResult(
            command: "pkg install \(id)",
            stdout: "Registered \(pkg.name) [\(pkg.tier.rawValue)] at /opt/\(pkg.id)\nNote: \(pkg.reason)",
            exitCode: 0,
            status: .succeeded
        )
    }

    public func remove(id: String) -> CommandResult {
        guard let idx = packages.firstIndex(where: { $0.id == id }) else {
            return CommandResult(command: "pkg remove \(id)", stderr: "pkg: package '\(id)' not found.", exitCode: 1, status: .failed)
        }
        if packages[idx].tier == .localNative && packages[idx].sizeLabel == "Built-in" {
            return CommandResult(command: "pkg remove \(id)", stderr: "pkg: cannot remove built-in component '\(id)'.", exitCode: 1, status: .failed)
        }
        let optDir = fs.rootURL.appendingPathComponent("opt/\(id)", isDirectory: true)
        try? FileManager.default.removeItem(at: optDir)
        packages[idx].isInstalled = false
        packages[idx].installLog = "Removed on \(ISO8601DateFormatter().string(from: Date()))"
        save()
        return CommandResult(command: "pkg remove \(id)", stdout: "Removed \(packages[idx].name).", exitCode: 0, status: .succeeded)
    }

    public func verifyAll() -> CommandResult {
        let nativeOK = packages.filter { $0.tier == .localNative }.count
        let apiCount = packages.filter { $0.tier == .apiIntegration }.count
        let compatCount = packages.filter { $0.tier == .localCompatible }.count
        let unsuppCount = packages.filter { $0.tier == .unsupported }.count
        let out = """
        TERMIUX MAJOR Package Verification
        ----------------------------------
        Local Native (active):   \(nativeOK)
        Local Compatible:        \(compatCount)
        API Integration adapters:\(apiCount)
        Unsupported on iOS:      \(unsuppCount)
        Registry path:           /var/cache/packages.json
        """
        return CommandResult(command: "pkg verify", stdout: out, exitCode: 0, status: .succeeded)
    }
}
