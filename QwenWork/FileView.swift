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
            VStack {
                List {
                    ForEach(files) { f in
                        HStack {
                            Image(systemName: "doc.fill").foregroundColor(.blue)
                            VStack(alignment: .leading) {
                                Text(f.name)
                                Text("\(f.size) 字节").font(.caption).foregroundColor(.secondary)
                            }
                            Spacer()
                            Button("下载") {
                                Task { await download(f) }
                            }.buttonStyle(.bordered)
                        }
                    }
                    if files.isEmpty { Text("暂无上传记录").foregroundColor(.secondary) }
                }
                TextField("目标会话ID", text: $sessionId).textFieldStyle(.roundedBorder).padding()
                Button {
                    showPicker = true
                } label: {
                    HStack { if busy { ProgressView() }; Label("上传文件到云端", systemImage: "arrow.up.doc") }
                        .frame(maxWidth: .infinity).padding().foregroundColor(.white).background(Color.blue).cornerRadius(12)
                }.padding().disabled(busy)
                if !message.isEmpty { Text(message).font(.footnote).foregroundColor(.secondary).padding() }
            }
            .navigationTitle("文件")
            .fileImporter(isPresented: $showPicker, allowedContentTypes: [.data]) { result in
                if case .success(let url) = result { Task { await upload(url) } }
            }
        }
    }

    func upload(_ url: URL) async {
        busy = true; defer { busy = false }
        guard url.startAccessingSecurityScopedResource() != false else { return }
        defer { url.stopAccessingSecurityScopedResource() }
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
