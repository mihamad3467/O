import SwiftUI

struct TerminalScreen: View {
    @EnvironmentObject var sessions: SessionManager
    @EnvironmentObject var appearance: AppearanceManager
    @State private var searchQuery: String = ""
    @State private var showSearch: Bool = false

    var body: some View {
        VStack(spacing: 0) {
            // Active Session Mini Bar
            HStack(spacing: 8) {
                Menu {
                    ForEach(sessions.sessions) { s in
                        Button {
                            sessions.activeSessionId = s.id
                        } label: {
                            Label(s.title, systemImage: s.id == sessions.activeSessionId ? "checkmark.circle.fill" : "terminal")
                        }
                    }
                    Divider()
                    Button { sessions.createSession() } label: {
                        Label("نافذة جديدة", systemImage: "plus")
                    }
                } label: {
                    HStack(spacing: 6) {
                        Circle()
                            .fill(sessions.activeSession.status == .running ? Color(hex: "#F59E0B") : Color(hex: "#22C55E"))
                            .frame(width: 7, height: 7)
                        Text(sessions.activeSession.title)
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundColor(.white)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 9))
                            .foregroundColor(.gray)
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(Color.white.opacity(0.08))
                    .clipShape(Capsule())
                }

                Spacer()

                Button { showSearch.toggle() } label: {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 13))
                        .foregroundColor(showSearch ? Color(hex: "#A855F7") : .white.opacity(0.75))
                }
                Button {
                    appearance.decreaseFont()
                } label: {
                    Text("A-").font(.system(size: 12, weight: .bold)).foregroundColor(.white.opacity(0.8))
                }
                Button {
                    appearance.increaseFont()
                } label: {
                    Text("A+").font(.system(size: 13, weight: .bold)).foregroundColor(Color(hex: "#A855F7"))
                }
                Button {
                    sessions.activeSession.clear()
                } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 12))
                        .foregroundColor(.white.opacity(0.7))
                }
                if sessions.activeSession.status == .running {
                    Button {
                        sessions.activeSession.cancelRunningCommand()
                    } label: {
                        Image(systemName: "stop.circle.fill")
                            .font(.system(size: 15))
                            .foregroundColor(Color(hex: "#EF4444"))
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(Color(hex: "#0B0E17"))

            if showSearch {
                HStack {
                    Image(systemName: "magnifyingglass").foregroundColor(.gray)
                    TextField("بحث في مخرجات الطرفية...", text: $searchQuery)
                        .font(.system(size: 13))
                        .foregroundColor(.white)
                    if !searchQuery.isEmpty {
                        Button("مسح") { searchQuery = "" }.font(.system(size: 11)).foregroundColor(Color(hex: "#A855F7"))
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(Color(hex: "#111524"))
            }

            // Main Output Pane (supports Split View)
            if sessions.splitViewEnabled, let secondary = sessions.secondarySession {
                VStack(spacing: 2) {
                    TerminalPaneView(session: sessions.activeSession, searchQuery: searchQuery)
                    Divider().overlay(Color(hex: "#A855F7").opacity(0.6))
                    TerminalPaneView(session: secondary, searchQuery: searchQuery)
                }
            } else {
                TerminalPaneView(session: sessions.activeSession, searchQuery: searchQuery)
            }

            // Command Input Row
            CommandInputBar(session: sessions.activeSession)

            // Customizable Terminal Accessory Keybar
            if appearance.config.showAccessoryBar {
                TerminalAccessoryBar(session: sessions.activeSession)
            }
        }
        .background(Color(hex: appearance.activeTheme.backgroundHex))
    }
}

struct TerminalPaneView: View {
    @ObservedObject var session: TerminalSession
    @EnvironmentObject var appearance: AppearanceManager
    let searchQuery: String

    private var theme: TerminalTheme {
        if let overrideId = session.themeIdOverride,
           let t = TerminalTheme.presets.first(where: { $0.id == overrideId }) {
            return t
        }
        return appearance.activeTheme
    }

    private var fontSize: CGFloat {
        CGFloat(session.fontSizeOverride ?? appearance.config.fontSize)
    }

    private var filteredLines: [TerminalLine] {
        guard !searchQuery.trimmingCharacters(in: .whitespaces).isEmpty else { return session.lines }
        return session.lines.filter { $0.text.localizedCaseInsensitiveContains(searchQuery) }
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: appearance.config.lineSpacing * 2) {
                    ForEach(filteredLines) { line in
                        let baseColor: Color = {
                            switch line.kind {
                            case .prompt: return Color(hex: theme.promptHex)
                            case .stderr: return Color(hex: theme.errorHex)
                            case .system: return Color(hex: theme.accentHex)
                            case .info: return Color(hex: theme.secondaryHex)
                            case .stdout: return Color(hex: theme.textHex)
                            }
                        }()

                        Text(ANSIParser.parse(line.text, defaultColor: baseColor, enabled: appearance.config.ansiEnabled))
                            .font(.custom(appearance.config.fontName, size: fontSize))
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .id(line.id)
                    }
                }
                .padding(appearance.config.terminalPadding)
            }
            .environment(\.layoutDirection, .leftToRight)
            .background(Color(hex: theme.backgroundHex).opacity(appearance.config.transparency))
            .onChange(of: session.lines.count) { _ in
                if let last = filteredLines.last {
                    withAnimation(.easeOut(duration: 0.12)) {
                        proxy.scrollTo(last.id, anchor: .bottom)
                    }
                }
            }
        }
    }
}

struct CommandInputBar: View {
    @ObservedObject var session: TerminalSession
    @EnvironmentObject var appearance: AppearanceManager
    @EnvironmentObject var ssh: SSHClientManager
    @FocusState private var isFocused: Bool

    var body: some View {
        HStack(spacing: 6) {
            Text(ssh.isConnected ? "\(ssh.activeUser)@\(ssh.activeHost):~$ " : session.promptPrefix)
                .font(.custom(appearance.config.fontName, size: CGFloat(appearance.config.fontSize)))
                .foregroundColor(Color(hex: appearance.activeTheme.promptHex))
                .lineLimit(1)

            TextField("help, ls, pwd, compat, js, curl...", text: $session.inputText)
                .font(.custom(appearance.config.fontName, size: CGFloat(appearance.config.fontSize)))
                .foregroundColor(.white)
                .autocorrectionDisabled(true)
                .textInputAutocapitalization(.never)
                .focused($isFocused)
                .submitLabel(.go)
                .onSubmit {
                    appearance.triggerHaptic()
                    session.submit(scrollbackLimit: appearance.config.scrollbackLimit, ssh: ssh)
                }

            Button {
                appearance.triggerHaptic()
                session.submit(scrollbackLimit: appearance.config.scrollbackLimit, ssh: ssh)
            } label: {
                Image(systemName: "arrow.up.circle.fill")
                    .font(.system(size: 22))
                    .foregroundColor(Color(hex: "#A855F7"))
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(Color(hex: "#0D101B"))
        .overlay(Divider().overlay(Color.white.opacity(0.08)), alignment: .top)
    }
}

struct TerminalAccessoryBar: View {
    @ObservedObject var session: TerminalSession
    @EnvironmentObject var appearance: AppearanceManager

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(appearance.config.keybarOrder, id: \.self) { key in
                    Button {
                        handleKey(key)
                    } label: {
                        Text(labelForKey(key))
                            .font(.system(size: 12, weight: .bold, design: .monospaced))
                            .foregroundColor(isHighlighted(key) ? .black : .white)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(isHighlighted(key) ? Color(hex: "#A855F7") : Color.white.opacity(0.10))
                            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
        }
        .environment(\.layoutDirection, .leftToRight)
        .background(Color(hex: "#08090F"))
    }

    private func isHighlighted(_ key: String) -> Bool {
        (key == "CTRL" && session.ctrlActive) || (key == "ALT" && session.altActive)
    }

    private func labelForKey(_ key: String) -> String {
        switch key {
        case "UP": return "↑"
        case "DOWN": return "↓"
        case "LEFT": return "←"
        case "RIGHT": return "→"
        default: return key
        }
    }

    private func handleKey(_ key: String) {
        appearance.triggerHaptic()
        switch key {
        case "ESC": session.ctrlActive = false; session.altActive = false
        case "TAB": session.autocompleteCurrentInput()
        case "CTRL": session.ctrlActive.toggle()
        case "ALT": session.altActive.toggle()
        case "UP": session.historyUp()
        case "DOWN": session.historyDown()
        case "LEFT", "RIGHT": break
        default:
            if session.ctrlActive && key.lowercased() == "c" {
                session.cancelRunningCommand()
                session.ctrlActive = false
            } else {
                session.inputText.append(key)
                session.ctrlActive = false
            }
        }
    }
}
