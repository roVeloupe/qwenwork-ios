import SwiftUI
import UniformTypeIdentifiers

struct FileView: View {
    @State private var files: [CloudFile] = []
    @State private var message = ""
    @State private var sessionId = ""
    @State private var showPicker = false
    @State private var busy = false

    var body: some View {
        NavigationStack {
            ZStack {
                GlassBackground()
                ScrollView {
                    VStack(spacing: 14) {
                        if files.isEmpty {
                            VStack(spacing: 12) {
                                Image(systemName: "folder.badge.plus")
                                    .font(.system(size: 44)).foregroundStyle(.white.opacity(0.7))
                                Text("暂无上传记录").foregroundStyle(.white.opacity(0.6))
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 40)
                            .glassCard()
                        } else {
                            ForEach(files) { f in
                                HStack(spacing: 12) {
                                    Image(systemName: "doc.fill")
                                        .font(.title3).foregroundStyle(.cyan)
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(f.name).foregroundStyle(.white).lineLimit(1)
                                        Text("\(f.size) 字节")
                                            .font(.caption).foregroundStyle(.white.opacity(0.55))
                                    }
                                    Spacer()
                                    Button("下载") { Task { await download(f) } }
                                        .buttonStyle(GlassSecondaryStyle())
                                }
                                .padding(14)
                                .glassEffect(.regular, in: .rect(cornerRadius: 20))
                            }
                        }

                        TextField("", text: $sessionId,
                                  prompt: Text("目标会话ID").foregroundStyle(.white.opacity(0.4)))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 16).padding(.vertical, 12)
                            .glassEffect(.regular, in: .capsule)

                        Button {
                            showPicker = true
                        } label: {
                            HStack(spacing: 8) {
                                if busy { ProgressView().tint(.white) }
                                Label(busy ? "上传中…" : "上传文件到云端",
                                      systemImage: "arrow.up.doc.fill")
                            }
                            
                        }
                        .buttonStyle(GlassPrimaryStyle())
                        .disabled(busy)

                        if !message.isEmpty {
                            Text(message).font(.footnote)
                                .foregroundStyle(.white.opacity(0.7))
                                .multilineTextAlignment(.center)
                        }
                    }
                    .padding(16)
                }
                .scrollIndicators(.hidden)
            }
            .navigationTitle("文件")
            .navigationBarTitleDisplayMode(.inline)
            .fileImporter(isPresented: $showPicker, allowedContentTypes: [.data]) { result in
                if case .success(let url) = result { Task { await upload(url) } }
            }
        }
    }

    func upload(_ url: URL) async {
        busy = true; defer { busy = false }
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        do {
            let f = try await FileService.shared.upload(fileURL: url, sessionId: sessionId.isEmpty ? "default" : sessionId)
            files.append(f)
            message = "已上传：\(f.name)"
        } catch {
            message = "上传失败：\(error.localizedDescription)"
        }
    }

    func download(_ f: CloudFile) async {
        guard !f.remotePath.isEmpty else { message = "该文件没有远端路径"; return }
        do {
            let local = try await FileService.shared.download(remotePath: f.remotePath, suggestedName: f.name)
            message = "已下载到：\(local.lastPathComponent)"
        } catch {
            message = "下载失败：\(error.localizedDescription)"
        }
    }
}
