import SwiftUI

struct TopHeaderBar: View {
    @EnvironmentObject var env: AppEnvironment
    @EnvironmentObject var appearance: AppearanceManager
    @EnvironmentObject var sessions: SessionManager
    @EnvironmentObject var ssh: SSHClientManager

    private var activeStatus: ExecutionStatus {
        sessions.activeSession.status
    }

    var body: some View {
        HStack(spacing: 10) {
            Button {
                appearance.triggerHaptic()
                env.selectedTab = .settings
            } label: {
                ZStack {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color(hex: "#A855F7").opacity(0.22))
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .stroke(Color(hex: "#A855F7").opacity(0.7), lineWidth: 1.2)
                        )
                    Image(systemName: "terminal.fill")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundColor(Color(hex: "#D8B4FE"))
                }
                .frame(width: 38, height: 38)
            }

            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 4) {
                    Text("TERMIUX")
                        .font(.system(size: 16, weight: .heavy, design: .rounded))
                        .foregroundColor(.white)
                    Text("MAJOR")
                        .font(.system(size: 16, weight: .heavy, design: .rounded))
                        .foregroundColor(Color(hex: "#A855F7"))
                }
                Text("iOS Local Sandbox Environment")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(Color.white.opacity(0.55))
            }
            .environment(\.layoutDirection, .leftToRight)

            Spacer()

            // Status Badges
            HStack(spacing: 6) {
                Button { env.selectedTab = .settings } label: { StatusPill(icon: ssh.isConnected ? "network" : "desktopcomputer", text: ssh.isConnected ? "SSH" : "Local", color: ssh.isConnected ? Color(hex: "#38BDF8") : Color(hex: "#22C55E")) }
                StatusPill(
                    icon: activeStatus == .running ? "bolt.fill" : "checkmark.circle.fill",
                    text: activeStatus == .running ? "Running" : "Ready",
                    color: activeStatus == .running ? Color(hex: "#F59E0B") : Color(hex: "#22C55E")
                )
            }
            .environment(\.layoutDirection, .leftToRight)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Color(hex: "#08090F"))
    }
}

struct StatusPill: View {
    let icon: String
    let text: String
    let color: Color

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.system(size: 9, weight: .bold))
            Text(text)
                .font(.system(size: 10, weight: .semibold, design: .monospaced))
        }
        .foregroundColor(color)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(color.opacity(0.14))
        .overlay(Capsule().stroke(color.opacity(0.5), lineWidth: 1))
        .clipShape(Capsule())
    }
}

struct MainTabStrip: View {
    @EnvironmentObject var env: AppEnvironment
    @EnvironmentObject var appearance: AppearanceManager

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 4) {
                ForEach(MainTab.allCases) { tab in
                    let isSelected = env.selectedTab == tab
                    Button {
                        appearance.triggerHaptic()
                        withAnimation(.easeInOut(duration: 0.16)) {
                            env.selectedTab = tab
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: tab.icon)
                                .font(.system(size: 12, weight: .semibold))
                            Text(tab.rawValue)
                                .font(.system(size: 12.5, weight: isSelected ? .bold : .medium))
                        }
                        .foregroundColor(isSelected ? .white : Color.white.opacity(0.58))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(
                            VStack {
                                Spacer()
                                if isSelected {
                                    Rectangle()
                                        .fill(Color(hex: "#A855F7"))
                                        .frame(height: 2.5)
                                }
                            }
                        )
                        .background(isSelected ? Color(hex: "#A855F7").opacity(0.12) : Color.clear)
                    }
                }
            }
            .padding(.horizontal, 8)
        }
        .background(Color(hex: "#08090F"))
    }
}
