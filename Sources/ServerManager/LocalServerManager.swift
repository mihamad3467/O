import Foundation
import Network

/// Real embedded HTTP static file server using Apple's `Network.framework` (`NWListener`).
/// Honest iOS lifecycle note: serves traffic while the app is in foreground / active.
/// iOS may suspend the listener when backgrounded.
@MainActor
public final class LocalServerManager: ObservableObject {
    @Published public var servers: [ServerInstance] = []
    private var listeners: [UUID: NWListener] = [:]
    private let queue = DispatchQueue(label: "com.major.termiuxmajor.httpserver")

    public init(fs: LocalFileSystemManager = .shared) {
        let welcomeRoot = fs.projectsURL.appendingPathComponent("welcome-web", isDirectory: true)
        servers = [
            ServerInstance(name: "welcome-web", port: 8080, documentRoot: welcomeRoot)
        ]
    }

    public func start(serverId: UUID) {
        guard let idx = servers.firstIndex(where: { $0.id == serverId }) else { return }
        stop(serverId: serverId)
        let srv = servers[idx]

        guard let nwPort = NWEndpoint.Port(rawValue: srv.port) else {
            servers[idx].lastError = "Invalid port \(srv.port)"
            return
        }

        do {
            let listener = try NWListener(using: .tcp, on: nwPort)
            listener.newConnectionHandler = { [weak self] conn in
                self?.handle(connection: conn, root: srv.documentRoot, serverId: serverId)
            }
            listener.stateUpdateHandler = { [weak self] state in
                Task { @MainActor in
                    guard let self, let i = self.servers.firstIndex(where: { $0.id == serverId }) else { return }
                    switch state {
                    case .ready:
                        self.servers[i].isRunning = true
                        self.servers[i].startedAt = Date()
                        self.servers[i].lastError = nil
                        self.appendLog(serverId: serverId, "Listening on http://127.0.0.1:\(srv.port) (foreground)")
                    case .failed(let error):
                        self.servers[i].isRunning = false
                        self.servers[i].lastError = error.localizedDescription
                        self.appendLog(serverId: serverId, "ERROR: \(error.localizedDescription)")
                    case .cancelled:
                        self.servers[i].isRunning = false
                    default:
                        break
                    }
                }
            }
            listeners[serverId] = listener
            listener.start(queue: queue)
        } catch {
            servers[idx].lastError = error.localizedDescription
        }
    }

    public func stop(serverId: UUID) {
        listeners[serverId]?.cancel()
        listeners.removeValue(forKey: serverId)
        if let idx = servers.firstIndex(where: { $0.id == serverId }) {
            servers[idx].isRunning = false
            servers[idx].startedAt = nil
            appendLog(serverId: serverId, "Server stopped.")
        }
    }

    public func restart(serverId: UUID) {
        stop(serverId: serverId)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25) { [weak self] in
            self?.start(serverId: serverId)
        }
    }

    public func ensureServer(name: String, port: UInt16 = 8080, root: URL) -> ServerInstance {
        if let existing = servers.first(where: { $0.documentRoot.path == root.path }) {
            return existing
        }
        let srv = ServerInstance(name: name, port: port, documentRoot: root)
        servers.append(srv)
        return srv
    }

    private func appendLog(serverId: UUID, _ message: String) {
        guard let idx = servers.firstIndex(where: { $0.id == serverId }) else { return }
        let df = DateFormatter()
        df.dateFormat = "HH:mm:ss"
        servers[idx].logs.append("[\(df.string(from: Date()))] \(message)")
        if servers[idx].logs.count > 120 {
            servers[idx].logs.removeFirst(servers[idx].logs.count - 120)
        }
    }

    private nonisolated func handle(connection: NWConnection, root: URL, serverId: UUID) {
        connection.start(queue: queue)
        connection.receive(minimumIncompleteLength: 1, maximumLength: 16384) { [weak self] data, _, _, _ in
            guard let self, let data, let requestText = String(data: data, encoding: .utf8) else {
                connection.cancel()
                return
            }
            let firstLine = requestText.components(separatedBy: "\r\n").first ?? "GET / HTTP/1.1"
            let parts = firstLine.split(separator: " ")
            var reqPath = parts.count >= 2 ? String(parts[1]) : "/"
            if reqPath == "/" { reqPath = "/index.html" }
            let clean = reqPath.trimmingCharacters(in: CharacterSet(charactersIn: "/")).components(separatedBy: "?").first ?? "index.html"
            let fileURL = root.appendingPathComponent(clean).standardizedFileURL

            let insideRoot = fileURL.path.hasPrefix(root.standardizedFileURL.path)
            let body: Data
            let status: String
            let mime: String

            if insideRoot, let fileData = try? Data(contentsOf: fileURL) {
                body = fileData
                status = "200 OK"
                mime = Self.mimeType(for: fileURL.pathExtension)
            } else {
                body = Data("404 Not Found — \(clean)".utf8)
                status = "404 Not Found"
                mime = "text/plain; charset=utf-8"
            }

            let header = "HTTP/1.1 \(status)\r\nContent-Type: \(mime)\r\nContent-Length: \(body.count)\r\nConnection: close\r\n\r\n"
            var response = Data(header.utf8)
            response.append(body)

            connection.send(content: response, completion: .contentProcessed { _ in
                connection.cancel()
            })

            Task { @MainActor in
                self.appendLog(serverId: serverId, "\(firstLine) -> \(status)")
            }
        }
    }

    private nonisolated static func mimeType(for ext: String) -> String {
        switch ext.lowercased() {
        case "html", "htm": return "text/html; charset=utf-8"
        case "css": return "text/css; charset=utf-8"
        case "js": return "application/javascript; charset=utf-8"
        case "json": return "application/json; charset=utf-8"
        case "svg": return "image/svg+xml"
        case "png": return "image/png"
        case "jpg", "jpeg": return "image/jpeg"
        default: return "text/plain; charset=utf-8"
        }
    }
}
