import SwiftUI

struct RootView: View {
    @EnvironmentObject var session: AppSession
    var body: some View {
        if session.loggedIn {
            MainTabView()
        } else {
            LoginView()
        }
    }
}

struct MainTabView: View {
    @EnvironmentObject var session: AppSession
    var body: some View {
        TabView {
            ChatView().tabItem { Label("对话", systemImage: "bubble.left.and.bubble.right") }
            FileView().tabItem { Label("文件", systemImage: "folder") }
            DiscoveryView().tabItem { Label("网关", systemImage: "network") }
            SettingsView().tabItem { Label("我的", systemImage: "person") }
        }
        .task { await session.refreshDiscovery() }
    }
}
