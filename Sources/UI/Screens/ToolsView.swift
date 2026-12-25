import SwiftUI

struct ToolsScreen: View {
    @EnvironmentObject var packages: LocalPackageManager
    @EnvironmentObject var appearance: AppearanceManager
    @State private var searchQuery: String = ""
    @State private var selectedTier: CompatibilityTier? = nil
    @State private var lastLog: String = ""

    private var filtered: [PackageEntry] {
        packages.search(searchQuery).filter { selectedTier == nil || $0.tier == selectedTier }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("الأدوات وإدارة الحزم")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(.white)
                    Text("مصفوفة توافق حقيقية وصادقة لبيئة iOS Sandbox — بدون أي ادعاء بتثبيت APT أو Ubuntu وهمي.")
                        .font(.system(size: 11.5))
                        .foregroundColor(.white.opacity(0.68))
                }

                // Summary KPI Row
                HStack(spacing: 8) {
                    StatCard(title: "مثبت/مدمج", value: "\(packages.installedCount)", color: Color(hex: "#22C55E"))
                    StatCard(title: "محلي أصلي", value: "\(packages.packages.filter { $0.tier == .localNative }.count)", color: Color(hex: "#38BDF8"))
                    StatCard(title: "غير مدعوم", value: "\(packages.packages.filter { $0.tier == .unsupported }.count)", color: Color(hex: "#F59E0B"))
                }

                TextField("البحث عن أداة أو حزمة...", text: $searchQuery)
                    .font(.system(size: 13))
                    .padding(10)
                    .background(Color(hex: "#0D101B"))
                    .overlay(RoundedRectangle(cornerRadius: 12).stroke(Color.white.opacity(0.12), lineWidth: 1))
                    .clipShape(RoundedRectangle(cornerRadius: 12))

                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        FilterChip(title: "الكل", active: selectedTier == nil) { selectedTier = nil }
                        ForEach(CompatibilityTier.allCases) { tier in
                            FilterChip(title: tier.arabicTitle, active: selectedTier == tier) {
                                selectedTier = (selectedTier == tier ? nil : tier)
                            }
                        }
                    }
                }

                if !lastLog.isEmpty {
                    Text(lastLog)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundColor(Color(hex: "#D8B4FE"))
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color(hex: "#150D22"))
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                }

                ForEach(filtered) { pkg in
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(pkg.name)
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundColor(.white)
                                Text("\(pkg.version) • \(pkg.source)")
                                    .font(.system(size: 10, design: .monospaced))
                                    .foregroundColor(.gray)
                            }
                            Spacer()
                            Text(pkg.tier.arabicTitle)
                                .font(.system(size: 10, weight: .bold))
                                .foregroundColor(pkg.tier.badgeColor)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(pkg.tier.badgeColor.opacity(0.15))
                                .clipShape(Capsule())
                        }

                        Text(pkg.description)
                            .font(.system(size: 12))
                            .foregroundColor(.white.opacity(0.82))

                        Text("السبب/الحالة: \(pkg.reason)")
                            .font(.system(size: 10.5))
                            .foregroundColor(.white.opacity(0.55))

                        HStack {
                            if pkg.tier == .unsupported {
                                Text("ممنوع بنظام iOS")
                                    .font(.system(size: 10, weight: .bold))
                                    .foregroundColor(Color(hex: "#F59E0B"))
                            } else if pkg.isInstalled {
                                Label("مسجل/مثبت", systemImage: "checkmark.circle.fill")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundColor(Color(hex: "#22C55E"))
                                Spacer()
                                if pkg.sizeLabel != "Built-in" {
                                    Button("إزالة") {
                                        let res = packages.remove(id: pkg.id)
                                        lastLog = res.stdout.isEmpty ? res.stderr : res.stdout
                                    }
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundColor(Color(hex: "#F87171"))
                                }
                            } else {
                                Button("تفعيل / تسجيل") {
                                    appearance.triggerHaptic()
                                    let res = packages.install(id: pkg.id)
                                    lastLog = res.stdout.isEmpty ? res.stderr : res.stdout
                                }
                                .font(.system(size: 11, weight: .bold))
                                .foregroundColor(.white)
                                .padding(.horizontal, 12).padding(.vertical, 6)
                                .background(Color(hex: "#A855F7"))
                                .clipShape(Capsule())
                            }
                        }
                    }
                    .padding(12)
                    .background(Color(hex: "#0D101B"))
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(Color.white.opacity(0.09), lineWidth: 1))
                    .clipShape(RoundedRectangle(cornerRadius: 14))
                }
            }
            .padding(14)
        }
        .background(Color(hex: "#050508"))
    }
}

struct StatCard: View {
    let title: String
    let value: String
    let color: Color

    var body: some View {
        VStack(spacing: 4) {
            Text(value).font(.system(size: 18, weight: .heavy, design: .monospaced)).foregroundColor(color)
            Text(title).font(.system(size: 10)).foregroundColor(.white.opacity(0.7))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 10)
        .background(Color(hex: "#0D101B"))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(color.opacity(0.35), lineWidth: 1))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}

struct FilterChip: View {
    let title: String
    let active: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 11, weight: active ? .bold : .medium))
                .foregroundColor(active ? .white : .white.opacity(0.7))
                .padding(.horizontal, 12).padding(.vertical, 6)
                .background(active ? Color(hex: "#A855F7") : Color.white.opacity(0.08))
                .clipShape(Capsule())
        }
    }
}
