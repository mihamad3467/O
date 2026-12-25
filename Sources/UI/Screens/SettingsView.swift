import SwiftUI

struct SettingsScreen: View {
    @EnvironmentObject var appearance: AppearanceManager
    @EnvironmentObject var ssh: SSHClientManager
    @State private var sshHost: String = ""
    @State private var sshPort: String = "22"
    @State private var sshUser: String = "root"
    @State private var sshPass: String = ""
    @State private var sshMsg: String = ""
    @State private var geminiKey: String = ""
    @State private var claudeKey: String = ""
    @State private var hermesURL: String = ""
    @State private var vaultStatus: String = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("مظهر الطرفية والإعدادات")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(.white)

                // Live Preview Card
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Circle().fill(Color.red.opacity(0.8)).frame(width: 9, height: 9)
                        Circle().fill(Color.yellow.opacity(0.8)).frame(width: 9, height: 9)
                        Circle().fill(Color.green.opacity(0.8)).frame(width: 9, height: 9)
                        Spacer()
                        Text("معاينة مباشرة").font(.system(size: 10, weight: .bold)).foregroundColor(Color(hex: "#22C55E"))
                    }
                    Text("major@iphone:~$ pwd\n/home/major\nmajor@iphone:~$ ls\nprojects/  workspace/  .config/")
                        .font(.custom(appearance.config.fontName, size: CGFloat(appearance.config.fontSize)))
                        .foregroundColor(Color(hex: appearance.activeTheme.textHex))
                        .lineSpacing(CGFloat(appearance.config.lineSpacing * 3))
                        .environment(\.layoutDirection, .leftToRight)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(hex: appearance.activeTheme.backgroundHex))
                .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color(hex: appearance.activeTheme.accentHex).opacity(0.7), lineWidth: 1.2))
                .clipShape(RoundedRectangle(cornerRadius: 16))

                // Font Size AA
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("AA  حجم النص الطرفي").font(.system(size: 14, weight: .bold)).foregroundColor(.white)
                        Spacer()
                        Text("\(Int(appearance.config.fontSize)) pt").font(.system(size: 12, design: .monospaced)).foregroundColor(Color(hex: "#A855F7"))
                    }
                    HStack {
                        Button { appearance.decreaseFont() } label: {
                            Image(systemName: "minus.circle.fill").font(.title3).foregroundColor(.white.opacity(0.75))
                        }
                        Slider(value: $appearance.config.fontSize, in: 9...28, step: 1)
                            .tint(Color(hex: "#A855F7"))
                        Button { appearance.increaseFont() } label: {
                            Image(systemName: "plus.circle.fill").font(.title3).foregroundColor(Color(hex: "#A855F7"))
                        }
                    }
                }
                .padding(14)
                .background(Color(hex: "#0D101B"))
                .clipShape(RoundedRectangle(cornerRadius: 14))

                // Themes
                VStack(alignment: .leading, spacing: 8) {
                    Text("ثيمات الطرفية").font(.system(size: 14, weight: .bold)).foregroundColor(.white)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(TerminalTheme.presets) { theme in
                                let selected = appearance.config.themeId == theme.id
                                Button {
                                    appearance.config.useCustomColors = false
                                    appearance.config.themeId = theme.id
                                    appearance.triggerHaptic()
                                } label: {
                                    VStack(spacing: 4) {
                                        Text(">_")
                                            .font(.system(size: 16, weight: .bold, design: .monospaced))
                                            .foregroundColor(Color(hex: theme.accentHex))
                                        Text(theme.name)
                                            .font(.system(size: 10))
                                            .foregroundColor(.white)
                                    }
                                    .frame(width: 78, height: 60)
                                    .background(Color(hex: theme.backgroundHex))
                                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(selected ? Color(hex: "#A855F7") : Color.white.opacity(0.14), lineWidth: selected ? 2 : 1))
                                    .clipShape(RoundedRectangle(cornerRadius: 12))
                                }
                            }
                        }
                    }
                }
                .padding(14)
                .background(Color(hex: "#0D101B"))
                .clipShape(RoundedRectangle(cornerRadius: 14))

                // Toggles
                VStack(spacing: 12) {
                    Toggle("شريط الاختصارات فوق لوحة المفاتيح", isOn: $appearance.config.showAccessoryBar)
                    Toggle("الاهتزاز اللمسي (Haptics)", isOn: $appearance.config.hapticFeedback)
                    Toggle("ألوان ANSI Escape Sequences", isOn: $appearance.config.ansiEnabled)
                    Toggle("وميض المؤشر (Cursor Blink)", isOn: $appearance.config.cursorBlink)

                    HStack {
                        Text("شكل المؤشر")
                        Spacer()
                        Picker("", selection: $appearance.config.cursorShape) {
                            ForEach(CursorShape.allCases) { s in Text(s.arabicLabel).tag(s) }
                        }
                        .tint(Color(hex: "#A855F7"))
                    }
                }
                .font(.system(size: 13))
                .foregroundColor(.white)
                .tint(Color(hex: "#A855F7"))
                .padding(14)
                .background(Color(hex: "#0D101B"))
                .clipShape(RoundedRectangle(cornerRadius: 14))


                // FREE Open-Source SSH Client (Citadel) — Run Claude Code & Hermes Agent on any Linux server!
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Label("عميل SSH مجاني (Citadel)", systemImage: "network")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(Color(hex: "#38BDF8"))
                        Spacer()
                        Text(ssh.isConnected ? "متصل" : "غير متصل")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(ssh.isConnected ? Color(hex: "#22C55E") : .gray)
                            .padding(.horizontal, 8).padding(.vertical, 4)
                            .background((ssh.isConnected ? Color(hex: "#22C55E") : Color.gray).opacity(0.16))
                            .clipShape(Capsule())
                    }
                    Text("اتصل بأي سيرفر Linux مجاني (Oracle Cloud / Codespaces / كمبيوترك) لتشغيل Claude Code و Hermes Agent و Python و Node فعليًا داخل الطرفية.")
                        .font(.system(size: 11)).foregroundColor(.white.opacity(0.72))

                    TextField("Host / IP (مثال: 192.168.1.10)", text: $sshHost)
                        .autocorrectionDisabled(true).textInputAutocapitalization(.never)
                        .padding(8).background(Color.white.opacity(0.07)).clipShape(RoundedRectangle(cornerRadius: 8))
                        .environment(\.layoutDirection, .leftToRight)
                    HStack(spacing: 8) {
                        TextField("Username", text: $sshUser)
                            .autocorrectionDisabled(true).textInputAutocapitalization(.never)
                            .padding(8).background(Color.white.opacity(0.07)).clipShape(RoundedRectangle(cornerRadius: 8))
                            .environment(\.layoutDirection, .leftToRight)
                        TextField("Port", text: $sshPort)
                            .keyboardType(.numberPad)
                            .frame(width: 80)
                            .padding(8).background(Color.white.opacity(0.07)).clipShape(RoundedRectangle(cornerRadius: 8))
                            .environment(\.layoutDirection, .leftToRight)
                    }
                    SecureField("Password (يُحفظ بأمان في Keychain)", text: $sshPass)
                        .padding(8).background(Color.white.opacity(0.07)).clipShape(RoundedRectangle(cornerRadius: 8))
                        .environment(\.layoutDirection, .leftToRight)

                    HStack(spacing: 10) {
                        Button(ssh.isConnecting ? "جاري الاتصال..." : "اتصال SSH") {
                            Task {
                                do {
                                    let p = Int(sshPort) ?? 22
                                    try await ssh.connect(host: sshHost, port: p, username: sshUser, password: sshPass)
                                    sshMsg = "تم الاتصال بنجاح بـ \(sshUser)@\(sshHost) — ارجع للطرفية!"
                                } catch {
                                    sshMsg = "فشل الاتصال: \(error.localizedDescription)"
                                }
                            }
                        }
                        .font(.system(size: 12, weight: .bold))
                        .foregroundColor(.white)
                        .padding(.horizontal, 14).padding(.vertical, 8)
                        .background(Color(hex: "#38BDF8"))
                        .clipShape(Capsule())
                        .disabled(ssh.isConnecting)

                        if ssh.isConnected {
                            Button("قطع الاتصال") {
                                ssh.disconnect()
                                sshMsg = "تم قطع الاتصال."
                            }
                            .font(.system(size: 12, weight: .bold))
                            .foregroundColor(.white)
                            .padding(.horizontal, 14).padding(.vertical, 8)
                            .background(Color(hex: "#EF4444"))
                            .clipShape(Capsule())
                        }
                    }
                    if !sshMsg.isEmpty {
                        Text(sshMsg).font(.system(size: 11)).foregroundColor(ssh.isConnected ? Color(hex: "#22C55E") : Color(hex: "#FBBF24"))
                    }
                }
                .padding(14)
                .background(Color(hex: "#0D101B"))
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color(hex: "#38BDF8").opacity(0.45), lineWidth: 1))
                .clipShape(RoundedRectangle(cornerRadius: 14))
                .onAppear {
                    if sshHost.isEmpty { sshHost = ssh.profile.host }
                    sshPort = String(ssh.profile.port)
                    sshUser = ssh.profile.username
                    if sshPass.isEmpty { sshPass = ssh.savedPassword() }
                }

                // Keychain API Vault
                VStack(alignment: .leading, spacing: 10) {
                    Label("خزنة المفاتيح الآمنة (iOS Keychain)", systemImage: "lock.shield.fill")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(Color(hex: "#22C55E"))
                    Text("تُحفظ المفاتيح مشفّرة داخل Keychain فقط ولا تُكتب أبدًا في ملفات Logs أو الكود.")
                        .font(.system(size: 11)).foregroundColor(.gray)

                    SecureField("GEMINI_API_KEY", text: $geminiKey)
                        .padding(8).background(Color.white.opacity(0.07)).clipShape(RoundedRectangle(cornerRadius: 8))
                    SecureField("ANTHROPIC_API_KEY", text: $claudeKey)
                        .padding(8).background(Color.white.opacity(0.07)).clipShape(RoundedRectangle(cornerRadius: 8))
                    TextField("HERMES_API_URL (https://...)", text: $hermesURL)
                        .padding(8).background(Color.white.opacity(0.07)).clipShape(RoundedRectangle(cornerRadius: 8))

                    Button("حفظ في Keychain") {
                        if !geminiKey.isEmpty { KeychainStore.shared.save(key: "GEMINI_API_KEY", value: geminiKey) }
                        if !claudeKey.isEmpty { KeychainStore.shared.save(key: "ANTHROPIC_API_KEY", value: claudeKey) }
                        if !hermesURL.isEmpty { KeychainStore.shared.save(key: "HERMES_API_URL", value: hermesURL) }
                        vaultStatus = "تم حفظ المفاتيح بأمان في Keychain."
                        geminiKey = ""; claudeKey = ""
                    }
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(.white)
                    .padding(.horizontal, 14).padding(.vertical, 8)
                    .background(Color(hex: "#22C55E"))
                    .clipShape(Capsule())

                    if !vaultStatus.isEmpty {
                        Text(vaultStatus).font(.system(size: 11)).foregroundColor(Color(hex: "#22C55E"))
                    }
                }
                .padding(14)
                .background(Color(hex: "#0D101B"))
                .clipShape(RoundedRectangle(cornerRadius: 14))

                Button(role: .destructive) {
                    appearance.resetDefaults()
                } label: {
                    Text("إعادة تعيين إعدادات المظهر")
                        .frame(maxWidth: .infinity)
                        .padding(12)
                        .background(Color(hex: "#EF4444").opacity(0.18))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                }
            }
            .padding(14)
        }
        .background(Color(hex: "#050508"))
    }
}
