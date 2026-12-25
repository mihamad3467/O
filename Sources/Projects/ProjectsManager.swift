import Foundation

@MainActor
public final class ProjectsManager: ObservableObject {
    @Published public var projects: [ProjectItem] = []
    private let fs: LocalFileSystemManager
    private let storageKey = "termiux.major.projects.v1"

    public init(fs: LocalFileSystemManager = .shared) {
        self.fs = fs
        load()
    }

    public func load() {
        if let data = UserDefaults.standard.data(forKey: storageKey),
           let decoded = try? JSONDecoder().decode([ProjectItem].self, from: data),
           !decoded.isEmpty {
            self.projects = decoded
        } else {
            self.projects = [
                ProjectItem(
                    name: "welcome-web",
                    relativePath: "projects/welcome-web",
                    projectType: "Static Web",
                    language: "HTML/CSS",
                    runCommand: "Serve on localhost:8080",
                    isFavorite: true
                )
            ]
            save()
        }
        syncWithDisk()
    }

    public func syncWithDisk() {
        let items = fs.listDirectory(at: fs.projectsURL, includeHidden: false).filter { $0.isDirectory }
        for item in items {
            let rel = "projects/\(item.name)"
            if !projects.contains(where: { $0.relativePath == rel }) {
                projects.append(ProjectItem(
                    name: item.name,
                    relativePath: rel,
                    projectType: "Folder",
                    language: "Mixed",
                    createdAt: item.modifiedDate,
                    updatedAt: item.modifiedDate
                ))
            }
        }
        save()
    }

    public func createProject(name: String, language: String, type: String) {
        let clean = name.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: " ", with: "-")
        guard !clean.isEmpty else { return }
        let dir = fs.projectsURL.appendingPathComponent(clean, isDirectory: true)
        try? fs.createDirectory(at: dir)
        if language == "HTML/CSS" {
            let idx = dir.appendingPathComponent("index.html")
            if !FileManager.default.fileExists(atPath: idx.path) {
                try? fs.createFile(at: idx, contents: "<!doctype html><html><body style='background:#050508;color:#fff;font-family:sans-serif;padding:40px'><h1>\(clean)</h1></body></html>")
            }
        } else {
            let readme = dir.appendingPathComponent("README.md")
            try? fs.createFile(at: readme, contents: "# \(clean)\n\nCreated in TERMIUX MAJOR.\n")
        }
        projects.insert(ProjectItem(name: clean, relativePath: "projects/\(clean)", projectType: type, language: language), at: 0)
        save()
    }

    public func deleteProject(_ project: ProjectItem) {
        let url = fs.rootURL.appendingPathComponent(project.relativePath)
        try? fs.removeItem(at: url)
        projects.removeAll { $0.id == project.id }
        save()
    }

    public func url(for project: ProjectItem) -> URL {
        fs.rootURL.appendingPathComponent(project.relativePath, isDirectory: true)
    }

    private func save() {
        if let data = try? JSONEncoder().encode(projects) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
    }
}
