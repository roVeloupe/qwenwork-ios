import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var session: AppSession
    var body: some View {
        NavigationStack {
            ZStack {
                GlassBackground()
                ScrollView {
                    VStack(spacing: 14) {
                        HStack(spacing: 14) {
                            Image(systemName: "person.crop.circle.fill")
                                .font(.system(size: 46))
                                .foregroundStyle(.white, .cyan)
                            VStack(alignment: .leading, spacing: 4) {
                                Text("QwenWork 用户")
                                    .font(.headline).foregroundStyle(.white)
                                Text(AuthService.shared.isLoggedIn ? "已登录" : "未登录")
                                    .font(.caption).foregroundStyle(.white.opacity(0.6))
                            }
                            Spacer()
                        }
                        .glassCard()

                        VStack(alignment: .leading, spacing: 12) {
                            Text("端点信息（逆向还原）")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.white.opacity(0.85))
                            endpointRow("discovery", "qwenwork.cn/discovery/v1/lookup")
                            endpointRow("auth", "/api/m/v1/qw/auth/phone/*")
                            endpointRow("chat", "/api/chat-ws · ACP 2.0")
                            endpointRow("files", "/api/m/v1/qw/files/*")
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .glassCard()

                        Button(role: .destructive) {
                            Task {
                                await AuthService.shared.logout()
                                withAnimation(.smooth) { session.loggedIn = false }
                            }
                        } label: {
                            Text("退出登录").foregroundStyle(.red)
                        }
                        .buttonStyle(GlassPrimaryStyle())
                    }
                    .padding(16)
                }
                .scrollIndicators(.hidden)
            }
            .navigationTitle("我的")
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private func endpointRow(_ name: String, _ path: String) -> some View {
        HStack(alignment: .top) {
            Text(name).font(.caption.weight(.semibold))
                .foregroundStyle(.cyan).frame(width: 74, alignment: .leading)
            Text(path).font(.system(.caption, design: .monospaced))
                .foregroundStyle(.white.opacity(0.75))
        }
    }
}
