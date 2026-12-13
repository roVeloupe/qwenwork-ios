import SwiftUI

struct ChatView: View {
    @EnvironmentObject var session: AppSession
    @StateObject private var chat = ChatService()
    @State private var input = ""
    @State private var sessionId = ""

    var body: some View {
        NavigationStack {
            ZStack {
                GlassBackground()

                VStack(spacing: 12) {
                    // 事件流
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 10) {
                            ForEach(chat.events.indices, id: \.self) { i in
                                Text(chat.events[i])
                                    .font(.system(.subheadline, design: .monospaced))
                                    .foregroundStyle(.white.opacity(0.92))
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(12)
                                    .glassEffect(.regular, in: .rect(cornerRadius: 16))
                            }
                            if chat.streaming {
                                HStack(spacing: 8) {
                                    ProgressView().tint(.cyan)
                                    Text("生成中…").font(.caption).foregroundStyle(.white.opacity(0.7))
                                }
                                .padding(12)
                                .glassEffect(.regular, in: .capsule)
                            }
                        }
                        .padding(.horizontal, 14)
                        .padding(.top, 8)
                    }
                    .scrollIndicators(.hidden)

                    // 输入区
                    HStack(spacing: 10) {
                        TextField("", text: $input, prompt: Text("给云端发消息…").foregroundStyle(.white.opacity(0.4)))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 16).padding(.vertical, 12)
                            .glassEffect(.regular, in: .capsule)

                        Button {
                            let t = input; input = ""
                            Task { await chat.sendPrompt(t, sessionId: sessionId.isEmpty ? nil : sessionId) }
                        } label: {
                            Image(systemName: "arrow.up")
                        }
                        .buttonStyle(GlassCircleStyle())
                        .disabled(input.isEmpty || !chat.connected)
                    }
                    .padding(.horizontal, 14)

                    HStack(spacing: 10) {
                        Text(chat.connected ? "已连接" : "未连接")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(chat.connected ? .green : .orange)
                            .glassChip()
                        TextField("", text: $sessionId, prompt: Text("会话ID(可选)").foregroundStyle(.white.opacity(0.4)))
                            .font(.caption)
                            .foregroundStyle(.white)
                            .padding(.horizontal, 12).padding(.vertical, 7)
                            .glassEffect(.regular, in: .capsule)
                    }
                    .padding(.horizontal, 14)
                    .padding(.bottom, 6)
                }
            }
            .navigationTitle("对话")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        Task { await toggleConnection() }
                    } label: {
                        Label(chat.connected ? "断开" : "连接",
                              systemImage: chat.connected ? "bolt.slash.fill" : "bolt.fill")
                    }
                    .buttonStyle(GlassSecondaryStyle())
                }
            }
        }
    }

    private func toggleConnection() async {
        if chat.connected { chat.disconnect(); return }
        if session.discovery == nil { await session.refreshDiscovery() }
        guard let ap = session.discovery?.accessPoints.first else {
            chat.events.append("没有可用网关，请到「网关」页刷新")
            return
        }
        do { try await chat.connect(accessPoint: ap) }
        catch { chat.events.append("连接失败: \(error.localizedDescription)") }
    }
}
