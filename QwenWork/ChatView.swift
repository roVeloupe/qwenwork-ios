import SwiftUI

struct ChatView: View {
    @EnvironmentObject var session: AppSession
    @StateObject private var chat = ChatService()
    @State private var input = ""
    @State private var sessionId = ""

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // 事件流
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 10) {
                        ForEach(chat.events.indices, id: \.self) { i in
                            Text(chat.events[i])
                                .font(.system(.body, design: .monospaced))
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(8).background(Color(.secondarySystemBackground)).cornerRadius(8)
                        }
                        if chat.streaming {
                            HStack { ProgressView(); Text("生成中…").font(.caption).foregroundColor(.secondary) }
                        }
                    }.padding()
                }
                Divider()
                // 输入区
                HStack {
                    TextField("给云端发消息…", text: $input)
                        .textFieldStyle(.roundedBorder)
                    Button {
                        let text = input; input = ""
                        Task { await chat.sendPrompt(text, sessionId: sessionId.isEmpty ? nil : sessionId) }
                    } label: {
                        Image(systemName: "paperplane.fill")
                    }
                    .buttonStyle(.borderedProminent).disabled(input.isEmpty || !chat.connected)
                }
                .padding()
                HStack {
                    Text(chat.connected ? "已连接" : "未连接").font(.caption2)
                        .foregroundColor(chat.connected ? .green : .orange)
                    Spacer()
                    TextField("会话ID(可选)", text: $sessionId).font(.caption)
                        .textFieldStyle(.roundedBorder).frame(maxWidth: 160)
                }.padding(.horizontal)
            }
            .navigationTitle("对话")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button(chat.connected ? "断开" : "连接") {
                        Task {
                            if chat.connected { chat.disconnect() }
                            else if let ap = session.discovery?.accessPoints.first {
                                do { try await chat.connect(accessPoint: ap) }
                                catch { chat.events.append("连接失败: \(error.localizedDescription)") }
                            } else {
                                await session.refreshDiscovery()
                                if let ap = session.discovery?.accessPoints.first {
                                    try? await chat.connect(accessPoint: ap)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
