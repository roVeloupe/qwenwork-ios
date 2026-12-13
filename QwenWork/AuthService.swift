import Foundation

/// 登录链路（逆向确认的 BFF 端点）：
///  POST /api/m/v1/qw/auth/phone/send-code   手机号发码
///  POST /api/m/v1/qw/auth/phone/verify      验证码校验 -> token
///  POST /api/m/v1/qw/auth/dingtalk/native-login  钉钉登录
///  POST /api/m/v1/qw/auth/logout            登出
final class AuthService {
    static let shared = AuthService()
    private let api = APIClient.shared

    var isLoggedIn: Bool { api.token != nil }

    /// 发验证码。响应结构静态逆向无法 100% 确定，按通用 ok/message 容错解析。
    func sendPhoneCode(_ phone: String) async throws -> String? {
        let obj = try await api.json(
            "/api/m/v1/qw/auth/phone/send-code",
            method: "POST",
            body: ["phone": phone, "platform": "ios"],
            auth: false
        )
        if let msg = obj["message"] as? String { return msg }
        if let err = obj["error"] as? String { throw NSError(domain: "auth", code: 1, userInfo: [NSLocalizedDescriptionKey: err]) }
        return nil
    }

    /// 校验验证码，成功后把 token 注入 APIClient。
    func verifyPhoneCode(_ phone: String, code: String) async throws -> Bool {
        let obj = try await api.json(
            "/api/m/v1/qw/auth/phone/verify",
            method: "POST",
            body: ["phone": phone, "code": code, "platform": "ios"],
            auth: false
        )
        if let err = obj["error"] as? String { throw NSError(domain: "auth", code: 2, userInfo: [NSLocalizedDescriptionKey: err]) }
        let token = obj["token"] as? String
            ?? obj["accessToken"] as? String
            ?? ((obj["data"] as? [String: Any])?["token"] as? String)
        if let t = token {
            api.token = t
            UserDefaults.standard.set(t, forKey: "qw.token")
            return true
        }
        return false
    }

    /// 恢复上次登录的 token
    func restore() {
        if let t = UserDefaults.standard.string(forKey: "qw.token") { api.token = t }
    }

    func logout() async {
        try? await api.request("/api/m/v1/qw/auth/logout", method: "POST")
        api.token = nil
        UserDefaults.standard.removeObject(forKey: "qw.token")
    }
}
