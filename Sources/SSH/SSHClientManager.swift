import Foundation
import Citadel
import NIOCore

public struct SSHProfile: Codable, Equatable {
    public var host: String
    public var port: Int
    public var username: String

    public init(host: String = "", port: Int = 22, username: String = "root") {
        self.host = host
        self.port = port
        self.username = username
    }
}

/// Real encrypted SSH client powered by open-source `Citadel` (swift-nio-ssh).
/// Passwords are stored exclusively inside the iOS Keychain — never in UserDefaults or logs.
@MainActor
public final class SSHClientManager: ObservableObject {
    @Published public var isConnected: Bool = false
    @Published public var isConnecting: Bool = false
    @Published public var activeHost: String = ""
    @Published public var activeUser: String = ""
    @Published public var lastError: String? = nil
    @Published public var profile: SSHProfile {
        didSet { persistProfile() }
    }

    private var client: SSHClient?
    private let profileKey = "termiux.major.ssh.profile.v1"
    private let passwordKeychainKey = "TERMIUX_SSH_PASSWORD"

    public init() {
        if let data = UserDefaults.standard.data(forKey: profileKey),
           let decoded = try? JSONDecoder().decode(SSHProfile.self, from: data) {
            self.profile = decoded
        } else {
            self.profile = SSHProfile()
        }
    }

    public func savedPassword() -> String {
        KeychainStore.shared.read(key: passwordKeychainKey) ?? ""
    }

    public func savePassword(_ password: String) {
        if !password.isEmpty {
            KeychainStore.shared.save(key: passwordKeychainKey, value: password)
        }
    }

    public func connect(host: String, port: Int = 22, username: String, password: String) async throws {
        let cleanHost = host.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanUser = username.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanHost.isEmpty, !cleanUser.isEmpty else {
            throw NSError(domain: "TERMIUX.SSH", code: 1, userInfo: [NSLocalizedDescriptionKey: "Host and username are required."])
        }

        isConnecting = true
        lastError = nil
        defer { isConnecting = false }

        disconnect()

        self.profile = SSHProfile(host: cleanHost, port: port, username: cleanUser)
        savePassword(password)

        let settings = SSHClientSettings(
            host: cleanHost,
            port: port,
            authenticationMethod: { .passwordBased(username: cleanUser, password: password) },
            hostKeyValidator: .acceptAnything()
        )

        do {
            let newClient = try await SSHClient.connect(to: settings)
            self.client = newClient
            self.activeHost = cleanHost
            self.activeUser = cleanUser
            self.isConnected = true
        } catch {
            self.isConnected = false
            self.lastError = error.localizedDescription
            throw error
        }
    }

    public func execute(_ command: String) async -> CommandResult {
        let began = Date()
        guard let client, isConnected else {
            return CommandResult(
                command: command,
                stderr: "ssh: not connected. Open Settings -> SSH to connect.",
                exitCode: 255,
                status: .failed,
                duration: 0
            )
        }

        do {
            var buffer = try await client.executeCommand(command, mergeStreams: true)
            let output = buffer.readString(length: buffer.readableBytes) ?? ""
            return CommandResult(
                command: command,
                stdout: output.trimmingCharacters(in: .newlines),
                stderr: "",
                exitCode: 0,
                status: .succeeded,
                duration: Date().timeIntervalSince(began)
            )
        } catch {
            return CommandResult(
                command: command,
                stderr: "ssh error: \(error.localizedDescription)",
                exitCode: 1,
                status: .failed,
                duration: Date().timeIntervalSince(began)
            )
        }
    }

    public func disconnect() {
        let existing = client
        client = nil
        isConnected = false
        activeHost = ""
        activeUser = ""
        if let existing {
            Task { try? await existing.close() }
        }
    }

    private func persistProfile() {
        if let data = try? JSONEncoder().encode(profile) {
            UserDefaults.standard.set(data, forKey: profileKey)
        }
    }
}
