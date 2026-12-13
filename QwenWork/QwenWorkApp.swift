import SwiftUI

@main
struct QwenWorkApp: App {
    @StateObject private var session = AppSession()
    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(session)
        }
    }
}

/// 全局会话状态
final class AppSession: ObservableObject {
    @Published var loggedIn = false
    @Published var discovery: DiscoveryResult?
    @Published var discoveryError: String?

    init() {
        AuthService.shared.restore()
        loggedIn = AuthService.shared.isLoggedIn
    }

    func refreshDiscovery() async {
        do {
            discovery = try await DiscoveryClient.shared.lookup(force: true)
            discoveryError = nil
        } catch {
            discoveryError = error.localizedDescription
        }
    }
}
