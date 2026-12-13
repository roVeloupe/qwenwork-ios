import Foundation

/// 登录链路（实测确认的真实字段）
///  POST /api/m/v1/qw/auth/phone/send-code
///    {"phone_number":"152...","country_code":"+86"}  -> {"code":"ok","data":{"expires_in":300}}
///  POST /api/m/v1/qw/auth/phone/verify
///    {"phone_number":"152...","country_code":"+86","code":"123456"} -> token
final class AuthService {
    static let shared = AuthService()
    private let api = APIClient.shared

    var isLoggedIn: Bool { api.token != nil }

    func sendPhoneCode(phone: String, countryCode: String) async throws -> Int {
        let obj = try await api.json(
            "/api/m/v1/qw/auth/phone/send-code",
            method: "POST",
            body: ["phone_number": phone, "country_code": countryCode],
            auth: false
        )
        if let data = obj["data"] as? [String: Any], let exp = data["expires_in"] as? Int {
            return exp
        }
        return 300
    }

    @discardableResult
    func verifyPhoneCode(phone: String, countryCode: String, code: String) async throws -> Bool {
        let obj = try await api.json(
            "/api/m/v1/qw/auth/phone/verify",
            method: "POST",
            body: ["phone_number": phone, "country_code": countryCode, "code": code],
            auth: false
        )
        if let t = Self.extractToken(from: obj) {
            api.token = t
            UserDefaults.standard.set(t, forKey: "qw.token")
            return true
        }
        return false
    }

    /// 服务端可能把 token 放在不同层级/命名
    private static func extractToken(from obj: [String: Any]) -> String? {
        let keys = ["token", "access_token", "accessToken", "session_token", "sessionToken"]
        for k in keys { if let t = obj[k] as? String, !t.isEmpty { return t } }
        if let data = obj["data"] as? [String: Any] {
            for k in keys { if let t = data[k] as? String, !t.isEmpty { return t } }
            if let session = data["session"] as? [String: Any] {
                for k in keys { if let t = session[k] as? String, !t.isEmpty { return t } }
            }
        }
        return nil
    }

    func restore() {
        if let t = UserDefaults.standard.string(forKey: "qw.token") { api.token = t }
    }

    func logout() async {
        try? await api.request("/api/m/v1/qw/auth/logout", method: "POST")
        api.token = nil
        UserDefaults.standard.removeObject(forKey: "qw.token")
    }
}
