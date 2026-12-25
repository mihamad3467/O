import SwiftUI

struct WindowsScreen: View {
    @EnvironmentObject var env: AppEnvironment
    @EnvironmentObject var sessions: SessionManager
    @EnvironmentObject var appearance: AppearanceManager
    @State private var renamingSession: TerminalSession? = nil
    @State private var renameText: String = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("إدارة النوافذ والجلسات")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundColor(.white)
                        Text("كل نافذة مستقلة ولها مجلد وسجل أوامر وعمليات خاصة بها")
                            .font(.system(size: 11.5))
                            .foregroundColor(.gray)
                    }
                    Spacer()
                }

                HStack(spacing: 8) {
                    Button {
                        appearance.triggerHaptic()
                        sessions.createSession()
                        env.selectedTab = .terminal
                    } label: {
                        Label("نافذة جديدة", systemImage: "plus")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 12).padding(.vertical, 8)
                            .background(Color(hex: "#A855F7"))
                            .clipShape(Capsule())
                    }

                    Button {
                        appearance.triggerHaptic()
                        sessions.splitViewEnabled.toggle()
                        env.selectedTab = .terminal
                    } label: {
                        Label(sessions.splitViewEnabled ? "إلغاء التقسيم" : "عرض مقسم", systemImage: "rectangle.split.1x2")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(Color(hex: "#22C55E"))
                            .padding(.horizontal, 12).padding(.vertical, 8)
                            .background(Color(hex: "#22C55E").opacity(0.15))
                            .clipShape(Capsule())
                    }
                }

                ForEach(sessions.sessions) { s in
                    let isActive = s.id == sessions.activeSessionId
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Circle()
                                .fill(s.status == .running ? Color(hex: "#F59E0B") : Color(hex: "#22C55E"))
                                .frame(width: 8, height: 8)
                            Text(s.title)
                                .font(.system(size: 14, weight: .bold))
                                .foregroundColor(.white)
                            Spacer()
                            Text(s.status.rawValue.uppercased())
                                .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                                .foregroundColor(.gray)
                        }

                        Text(s.promptPrefix)
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundColor(Color(hex: "#22C55E"))
                            .environment(\.layoutDirection, .leftToRight)

                        if let last = s.lines.last {
                            Text(last.text)
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundColor(.white.opacity(0.65))
                                .lineLimit(2)
                                .environment(\.layoutDirection, .leftToRight)
                        }

                        HStack(spacing: 10) {
                            Button("فتح") {
                                sessions.activeSessionId = s.id
                                env.selectedTab = .terminal
                            }
                            .font(.system(size: 11, weight: .bold))
                            .foregroundColor(Color(hex: "#A855F7"))

                            Button("إعادة تسمية") {
                                renamingSession = s
                                renameText = s.title
                            }
                            .font(.system(size: 11))
                            .foregroundColor(.white.opacity(0.8))

                            Button("تكرار") {
                                sessions.duplicateSession(s)
                            }
                            .font(.system(size: 11))
                            .foregroundColor(.white.opacity(0.8))

                            Spacer()
                            if sessions.sessions.count > 1 {
                                Button("إغلاق") {
                                    sessions.closeSession(id: s.id)
                                }
                                .font(.system(size: 11))
                                .foregroundColor(Color(hex: "#F87171"))
                            }
                        }
                    }
                    .padding(14)
                    .background(Color(hex: "#0D101B"))
                    .overlay(RoundedRectangle(cornerRadius: 16).stroke(isActive ? Color(hex: "#A855F7") : Color.white.opacity(0.08), lineWidth: isActive ? 1.6 : 1))
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                }
            }
            .padding(14)
        }
        .background(Color(hex: "#050508"))
        .alert("إعادة تسمية النافذة", isPresented: Binding(get: { renamingSession != nil }, set: { if !$0 { renamingSession = nil } })) {
            TextField("الاسم الجديد", text: $renameText)
            Button("حفظ") {
                if let s = renamingSession { sessions.renameSession(id: s.id, to: renameText) }
                renamingSession = nil
            }
            Button("إلغاء", role: .cancel) { renamingSession = nil }
        }
    }
}
