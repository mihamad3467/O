import SwiftUI

struct ProjectsScreen: View {
    @EnvironmentObject var env: AppEnvironment
    @EnvironmentObject var projects: ProjectsManager
    @EnvironmentObject var servers: LocalServerManager
    @EnvironmentObject var sessions: SessionManager
    @Environment(\.openURL) private var openURL

    @State private var showNewProject: Bool = false
    @State private var newName: String = ""
    @State private var newLang: String = "HTML/CSS"

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("المشاريع")
                            .font(.system(size: 18, weight: .bold))
                            .foregroundColor(.white)
                        Text("مساحة العمل المحلية داخل /projects")
                            .font(.system(size: 12))
                            .foregroundColor(.gray)
                    }
                    Spacer()
                    Button {
                        newName = ""; showNewProject = true
                    } label: {
                        Label("مشروع جديد", systemImage: "plus")
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(Color(hex: "#A855F7"))
                            .clipShape(Capsule())
                    }
                }

                ForEach(projects.projects) { project in
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Image(systemName: "folder.fill")
                                .foregroundColor(Color(hex: "#A855F7"))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(project.name)
                                    .font(.system(size: 15, weight: .bold))
                                    .foregroundColor(.white)
                                Text("\(project.projectType) • \(project.language)")
                                    .font(.system(size: 11))
                                    .foregroundColor(.gray)
                            }
                            Spacer()
                            Button {
                                sessions.createSession(title: project.name, cwd: projects.url(for: project))
                                env.selectedTab = .terminal
                            } label: {
                                Image(systemName: "terminal")
                                    .padding(8)
                                    .background(Color(hex: "#A855F7").opacity(0.2))
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                            }
                            Button {
                                let srv = servers.ensureServer(name: project.name, port: 8080, root: projects.url(for: project))
                                servers.start(serverId: srv.id)
                            } label: {
                                Image(systemName: "play.fill")
                                    .foregroundColor(Color(hex: "#22C55E"))
                                    .padding(8)
                                    .background(Color(hex: "#22C55E").opacity(0.18))
                                    .clipShape(RoundedRectangle(cornerRadius: 8))
                            }
                        }
                    }
                    .padding(14)
                    .background(Color(hex: "#0D101B"))
                    .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.white.opacity(0.10), lineWidth: 1))
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                }

                // Local Server Manager (Network.framework)
                Divider().overlay(Color.white.opacity(0.1))
                Text("الخوادم المحلية (Foreground HTTP)")
                    .font(.system(size: 16, weight: .bold))
                    .foregroundColor(.white)
                Text("تعمل الخوادم فعليًا عبر Apple Network.framework أثناء بقاء التطبيق في الواجهة الأمامية فقط (قد يوقفها iOS في الخلفية).")
                    .font(.system(size: 11))
                    .foregroundColor(Color(hex: "#F59E0B"))

                ForEach(servers.servers) { srv in
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Circle()
                                .fill(srv.isRunning ? Color(hex: "#22C55E") : Color.gray)
                                .frame(width: 9, height: 9)
                            Text(srv.name)
                                .font(.system(size: 14, weight: .bold))
                                .foregroundColor(.white)
                            Spacer()
                            Text(srv.localURLString)
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundColor(Color(hex: "#38BDF8"))
                        }

                        HStack(spacing: 8) {
                            Button(srv.isRunning ? "إيقاف" : "تشغيل") {
                                if srv.isRunning { servers.stop(serverId: srv.id) }
                                else { servers.start(serverId: srv.id) }
                            }
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 12).padding(.vertical, 6)
                            .background(srv.isRunning ? Color(hex: "#EF4444") : Color(hex: "#22C55E"))
                            .clipShape(Capsule())

                            Button("إعادة تشغيل") { servers.restart(serverId: srv.id) }
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 12).padding(.vertical, 6)
                                .background(Color.white.opacity(0.1))
                                .clipShape(Capsule())

                            if srv.isRunning, let u = URL(string: srv.localURLString) {
                                Button("فتح في Safari") { openURL(u) }
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundColor(Color(hex: "#38BDF8"))
                            }
                        }

                        if !srv.logs.isEmpty {
                            VStack(alignment: .leading, spacing: 3) {
                                ForEach(srv.logs.suffix(6), id: \.self) { line in
                                    Text(line)
                                        .font(.system(size: 10, design: .monospaced))
                                        .foregroundColor(Color(hex: "#86EFAC"))
                                }
                            }
                            .environment(\.layoutDirection, .leftToRight)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(8)
                            .background(Color.black.opacity(0.65))
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                        }
                    }
                    .padding(14)
                    .background(Color(hex: "#0D101B"))
                    .overlay(RoundedRectangle(cornerRadius: 16).stroke(srv.isRunning ? Color(hex: "#22C55E").opacity(0.6) : Color.white.opacity(0.1), lineWidth: 1))
                    .clipShape(RoundedRectangle(cornerRadius: 16))
                }
            }
            .padding(14)
        }
        .background(Color(hex: "#050508"))
        .alert("إنشاء مشروع جديد", isPresented: $showNewProject) {
            TextField("my-web-app", text: $newName)
            Button("إنشاء") {
                projects.createProject(name: newName, language: newLang, type: "Local Project")
            }
            Button("إلغاء", role: .cancel) {}
        }
    }
}
