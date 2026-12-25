import SwiftUI

struct CodeEditorSheet: View {
    let file: FileItem
    @EnvironmentObject var env: AppEnvironment
    @EnvironmentObject var appearance: AppearanceManager
    @EnvironmentObject var sessions: SessionManager
    @Environment(\.dismiss) private var dismiss

    @State private var text: String = ""
    @State private var findText: String = ""
    @State private var replaceText: String = ""
    @State private var showFind: Bool = false
    @State private var statusMsg: String = ""

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if showFind {
                    HStack(spacing: 8) {
                        TextField("بحث...", text: $findText)
                            .font(.system(size: 12, design: .monospaced))
                            .padding(6).background(Color.white.opacity(0.08)).clipShape(RoundedRectangle(cornerRadius: 8))
                        TextField("استبدال...", text: $replaceText)
                            .font(.system(size: 12, design: .monospaced))
                            .padding(6).background(Color.white.opacity(0.08)).clipShape(RoundedRectangle(cornerRadius: 8))
                        Button("استبدال") {
                            guard !findText.isEmpty else { return }
                            text = text.replacingOccurrences(of: findText, with: replaceText)
                        }
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(Color(hex: "#A855F7"))
                    }
                    .padding(10)
                    .background(Color(hex: "#0D101B"))
                }

                HStack(alignment: .top, spacing: 0) {
                    // Line numbers gutter
                    let count = max(1, text.components(separatedBy: .newlines).count)
                    ScrollView(showsIndicators: false) {
                        VStack(alignment: .trailing, spacing: 4) {
                            ForEach(1...min(count, 400), id: \.self) { n in
                                Text("\(n)")
                                    .font(.custom("Menlo", size: 11))
                                    .foregroundColor(.gray.opacity(0.6))
                            }
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 10)
                    }
                    .frame(width: 42)
                    .background(Color(hex: "#080A12"))

                    TextEditor(text: $text)
                        .font(.custom(appearance.config.fontName, size: CGFloat(appearance.config.fontSize)))
                        .foregroundColor(Color(hex: "#F1F5F9"))
                        .scrollContentBackground(.hidden)
                        .background(Color(hex: "#050508"))
                        .autocorrectionDisabled(true)
                        .textInputAutocapitalization(.never)
                }
                .environment(\.layoutDirection, .leftToRight)

                if !statusMsg.isEmpty {
                    Text(statusMsg)
                        .font(.system(size: 11))
                        .foregroundColor(Color(hex: "#22C55E"))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(8)
                        .background(Color(hex: "#0B0E17"))
                }
            }
            .background(Color(hex: "#050508"))
            .navigationTitle(file.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("إغلاق") { dismiss() }
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button { showFind.toggle() } label: {
                        Image(systemName: "magnifyingglass")
                    }
                    if file.fileExtension.lowercased() == "js" {
                        Button {
                            try? env.fs.writeText(text, to: file.url)
                            sessions.activeSession.submit("js \(text)")
                            env.selectedTab = .terminal
                            dismiss()
                        } label: {
                            Image(systemName: "play.fill").foregroundColor(Color(hex: "#22C55E"))
                        }
                    }
                    Button("حفظ") {
                        do {
                            try env.fs.writeText(text, to: file.url)
                            statusMsg = "تم حفظ الملف بنجاح"
                            appearance.triggerHaptic()
                        } catch {
                            statusMsg = "خطأ في الحفظ: \(error.localizedDescription)"
                        }
                    }
                    .fontWeight(.bold)
                    .foregroundColor(Color(hex: "#A855F7"))
                }
            }
        }
        .onAppear {
            text = (try? env.fs.readText(at: file.url)) ?? ""
        }
    }
}
