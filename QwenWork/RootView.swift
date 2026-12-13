import SwiftUI

struct RootView: View {
    @EnvironmentObject var session: AppSession
    var body: some View {
        ZStack {
            GlassBackground()
            if session.loggedIn {
                MainTabView().transition(.opacity)
            } else {
                LoginView().transition(.opacity)
            }
        }
        .preferredColorScheme(.dark)
    }
}

struct MainTabView: View {
    @EnvironmentObject var session: AppSession
    var body: some View {
        TabView {
            ChatView()
                .tabItem { Label("对话", systemImage: "bubble.left.and.bubble.right.fill") }
            FileView()
                .tabItem { Label("文件", systemImage: "folder.fill") }
            DiscoveryView()
                .tabItem { Label("网关", systemImage: "network") }
            SettingsView()
                .tabItem { Label("我的", systemImage: "person.crop.circle.fill") }
        }
        .tint(.cyan)
        .task { await session.refreshDiscovery() }
    }
}
