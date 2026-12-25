import SwiftUI

struct FilesScreen: View {
    @EnvironmentObject var env: AppEnvironment
    @EnvironmentObject var appearance: AppearanceManager

    @State private var currentDir: URL = LocalFileSystemManager.shared.rootURL
    @State private var items: [FileItem] = []
    @State private var showHidden: Bool = true
    @State private var isGrid: Bool = false
    @State private var searchQuery: String = ""
    @State private var showNewFileAlert: Bool = false
    @State private var showNewFolderAlert: Bool = false
    @State private var newItemName: String = ""
    @State private var backupMessage: String? = nil

    private var filteredItems: [FileItem] {
        guard !searchQuery.isEmpty else { return items }
        return items.filter { $0.name.localizedCaseInsensitiveContains(searchQuery) }
    }

    var body: some View {
        VStack(spacing: 10) {
            // Apple Files Integration Banner
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Image(systemName: "folder.fill")
                        .font(.system(size: 20))
                        .foregroundColor(Color(hex: "#A855F7"))
                    VStack(alignment: .leading, spacing: 2) {
                        Text("مجلد TERMIUX MAJOR المحلي")
                            .font(.system(size: 14, weight: .bold))
                            .foregroundColor(.white)
                        Text("مربوط رسميًا بتطبيق الملفات عبر UIFileSharingEnabled")
                            .font(.system(size: 11))
                            .foregroundColor(.white.opacity(0.65))
                    }
                    Spacer()
                    Text("محلي")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(Color(hex: "#22C55E"))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Color(hex: "#22C55E").opacity(0.16))
                        .clipShape(Capsule())
                }
                Text("On My iPhone / TERMIUX MAJOR\(env.fs.virtualPath(for: currentDir) == "/" ? "" : env.fs.virtualPath(for: currentDir))")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundColor(Color(hex: "#D8B4FE"))
                    .environment(\.layoutDirection, .leftToRight)
            }
            .padding(12)
            .background(Color(hex: "#0D101B"))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color(hex: "#A855F7").opacity(0.5), lineWidth: 1))
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .padding(.horizontal, 12)
            .padding(.top, 10)

            // Toolbar
            HStack(spacing: 8) {
                if currentDir.standardizedFileURL.path != env.fs.rootURL.standardizedFileURL.path {
                    Button {
                        currentDir = currentDir.deletingLastPathComponent()
                        refresh()
                    } label: {
                        Image(systemName: "chevron.right")
                            .padding(8)
                            .background(Color.white.opacity(0.08))
                            .clipShape(Circle())
                    }
                }
                TextField("بحث في الملفات...", text: $searchQuery)
                    .font(.system(size: 13))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(Color(hex: "#0F1320"))
                    .clipShape(RoundedRectangle(cornerRadius: 10))

                Button { newItemName = ""; showNewFileAlert = true } label: {
                    Image(systemName: "doc.badge.plus").foregroundColor(Color(hex: "#22C55E"))
                }
                Button { newItemName = ""; showNewFolderAlert = true } label: {
                    Image(systemName: "folder.badge.plus").foregroundColor(Color(hex: "#A855F7"))
                }
                Button { showHidden.toggle(); refresh() } label: {
                    Image(systemName: showHidden ? "eye.fill" : "eye.slash").foregroundColor(.white.opacity(0.75))
                }
                Button { isGrid.toggle() } label: {
                    Image(systemName: isGrid ? "list.bullet" : "square.grid.2x2").foregroundColor(.white.opacity(0.75))
                }
            }
            .padding(.horizontal, 12)

            // File List / Grid
            if isGrid {
                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 110), spacing: 10)], spacing: 10) {
                        ForEach(filteredItems) { item in
                            Button { handleTap(item) } label: {
                                VStack(spacing: 6) {
                                    Image(systemName: item.isDirectory ? "folder.fill" : "doc.text.fill")
                                        .font(.system(size: 28))
                                        .foregroundColor(item.isDirectory ? Color(hex: "#A855F7") : Color(hex: "#38BDF8"))
                                    Text(item.name)
                                        .font(.system(size: 11, design: .monospaced))
                                        .foregroundColor(.white)
                                        .lineLimit(1)
                                    Text(item.formattedSize)
                                        .font(.system(size: 9))
                                        .foregroundColor(.gray)
                                }
                                .frame(maxWidth: .infinity)
                                .padding(10)
                                .background(Color(hex: "#0D101B"))
                                .clipShape(RoundedRectangle(cornerRadius: 12))
                            }
                        }
                    }
                    .padding(.horizontal, 12)
                }
            } else {
                List {
                    ForEach(filteredItems) { item in
                        Button { handleTap(item) } label: {
                            HStack(spacing: 10) {
                                Image(systemName: item.isDirectory ? "folder.fill" : "doc.text.fill")
                                    .foregroundColor(item.isDirectory ? Color(hex: "#A855F7") : Color(hex: "#38BDF8"))
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.name)
                                        .font(.system(size: 13, weight: .semibold, design: .monospaced))
                                        .foregroundColor(.white)
                                    Text("\(item.permissions)  •  \(item.languageLabel)")
                                        .font(.system(size: 10, design: .monospaced))
                                        .foregroundColor(.gray)
                                }
                                Spacer()
                                Text(item.formattedSize)
                                    .font(.system(size: 11, design: .monospaced))
                                    .foregroundColor(.white.opacity(0.65))
                            }
                        }
                        .listRowBackground(Color(hex: "#0B0E17"))
                        .swipeActions {
                            Button(role: .destructive) {
                                try? env.fs.removeItem(at: item.url)
                                refresh()
                            } label: { Label("حذف", systemImage: "trash") }
                        }
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
            }

            // Storage & Backup Bar
            HStack {
                let info = env.fs.diskSpaceInfo()
                let free = ByteCountFormatter.string(fromByteCount: info.freeBytes, countStyle: .file)
                Text("المساحة المتاحة: \(free)")
                    .font(.system(size: 11))
                    .foregroundColor(.white.opacity(0.7))
                Spacer()
                Button {
                    if let snap = try? env.fs.createBackupSnapshot() {
                        backupMessage = "تم إنشاء نسخة احتياطية: \(snap.lastPathComponent)"
                    }
                } label: {
                    Label("نسخة احتياطية", systemImage: "arrow.down.doc.fill")
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(Color(hex: "#22C55E"))
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(Color(hex: "#08090F"))

            if let msg = backupMessage {
                Text(msg).font(.system(size: 10)).foregroundColor(Color(hex: "#22C55E")).padding(.bottom, 4)
            }
        }
        .background(Color(hex: "#050508"))
        .onAppear { refresh() }
        .alert("ملف جديد", isPresented: $showNewFileAlert) {
            TextField("example.txt", text: $newItemName)
            Button("إنشاء") {
                guard !newItemName.isEmpty else { return }
                try? env.fs.createFile(at: currentDir.appendingPathComponent(newItemName), contents: "")
                refresh()
            }
            Button("إلغاء", role: .cancel) {}
        }
        .alert("مجلد جديد", isPresented: $showNewFolderAlert) {
            TextField("my-folder", text: $newItemName)
            Button("إنشاء") {
                guard !newItemName.isEmpty else { return }
                try? env.fs.createDirectory(at: currentDir.appendingPathComponent(newItemName))
                refresh()
            }
            Button("إلغاء", role: .cancel) {}
        }
    }

    private func handleTap(_ item: FileItem) {
        appearance.triggerHaptic()
        if item.isDirectory {
            currentDir = item.url
            refresh()
        } else {
            env.editingFile = item
        }
    }

    private func refresh() {
        items = env.fs.listDirectory(at: currentDir, includeHidden: showHidden)
    }
}
