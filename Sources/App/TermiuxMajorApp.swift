import SwiftUI

public enum MainTab: String, CaseIterable, Identifiable {
    case terminal = "الطرفية"
    case files = "الملفات"
    case projects = "المشاريع"
    case tools = "الأدوات"
    case windows = "النوافذ"
    case settings = "الإعدادات"

    public var id: String { rawValue }

    public var icon: String {
        switch self {
        case .terminal: return "terminal.fill"
        case .files: return "folder.fill"
        case .projects: return "chevron.left.forwardslash.chevron.right"
        case .tools: return "square.grid.2x2.fill"
        case .windows: return "square.on.square"
        case .settings: return "slider.horizontal.3"
        }
    }
}

@MainActor
public final class AppEnvironment: ObservableObject {
    public let fs = LocalFileSystemManager.shared
    public let appearance = AppearanceManager()
    public let sessions = SessionManager()
    public let packages = LocalPackageManager()
    public let servers = LocalServerManager()
    public let projects = ProjectsManager()
    public let ssh = SSHClientManager()
    @Published public var selectedTab: MainTab = .terminal
    @Published public var editingFile: FileItem? = nil

    public init() {
        fs.bootstrapIfNeeded()
    }
}

@main
struct TermiuxMajorApp: App {
    @StateObject private var env = AppEnvironment()

    var body: some Scene {
        WindowGroup {
            RootContainerView()
                .environmentObject(env)
                .environmentObject(env.appearance)
                .environmentObject(env.sessions)
                .environmentObject(env.packages)
                .environmentObject(env.servers)
                .environmentObject(env.projects)
                .environmentObject(env.ssh)
                .preferredColorScheme(.dark)
        }
    }
}

struct RootContainerView: View {
    @EnvironmentObject var env: AppEnvironment
    @EnvironmentObject var appearance: AppearanceManager

    var body: some View {
        ZStack {
            Color(hex: appearance.activeTheme.backgroundHex).ignoresSafeArea()

            VStack(spacing: 0) {
                TopHeaderBar()
                MainTabStrip()

                Divider().overlay(Color.white.opacity(0.08))

                Group {
                    switch env.selectedTab {
                    case .terminal: TerminalScreen()
                    case .files: FilesScreen()
                    case .projects: ProjectsScreen()
                    case .tools: ToolsScreen()
                    case .windows: WindowsScreen()
                    case .settings: SettingsScreen()
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .environment(\.layoutDirection, .rightToLeft)
        .sheet(item: $env.editingFile) { file in
            CodeEditorSheet(file: file)
                .environmentObject(env)
                .environmentObject(appearance)
                .environmentObject(env.sessions)
        }
    }
}
