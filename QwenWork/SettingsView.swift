import SwiftUI

struct SettingsView: View {
    @EnvironmentObject var session: AppSession
    var body: some View {
        NavigationStack {
            List {
                Section("账号") {
                    HStack { Text("登录状态"); Spacer()
                        Text(AuthService.shared.isLoggedIn ? "已登录" : "未登录").foregroundColor(.secondary) }
                }
                Section("端点信息（逆向还原）") {
                    Text("discovery: qwenwork.cn/discovery/v1/lookup").font(.caption2)
                    Text("auth: /api/m/v1/qw/auth/phone/*").font(.caption2)
                    Text("chat: /api/chat-ws (ACP 2.0)").font(.caption2)
                    Text("files: /api/m/v1/qw/files/*").font(.caption2)
                }
                Section {
                    Button("退出登录", role: .destructive) {
                        Task {
                            await AuthService.shared.logout()
                            withAnimation { session.loggedIn = false }
                        }
                    }
                }
            }
            .navigationTitle("我的")
        }
    }
}
