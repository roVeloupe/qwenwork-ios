import Foundation

struct LoginResult {
    var token: String
    var deviceId: String?
    var appKey: String?
    var status: String?
    var expireAt: Int64?
    var metaLinkEndpoint: String?
}

/// 登录链路（字段已对线上 API 实测 + so 结构确认）
///  send-code: {"phone_number","country_code"} -> {"code":"ok","data":{"expires_in":300}}
///  verify   : {"phone_number","country_code","code"} ->
///             data: { access_token, app_key, device_id, expire_at, meta_link_endpoint, status }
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
    func verifyPhoneCode(phone: String, countryCode: String, code: String) async throws -> LoginResult {
        let obj = try await api.json(
            "/api/m/v1/qw/auth/phone/verify",
            method: "POST",
            body: ["phone_number": phone, "country_code": countryCode, "code": code],
            auth: false
        )
        guard let result = Self.parseLogin(obj) else {
            throw NSError(domain: "auth", code: 3,
                          userInfo: [NSLocalizedDescriptionKey: "登录响应里没有 access_token，请把返回内容贴给我"])
        }
        api.token = result.token
        UserDefaults.standard.set(result.token, forKey: "qw.token")

        // 服务端下发 device_id 是后续请求的身份标识，必须覆盖本地随机值
        if let did = result.deviceId, !did.isEmpty {
            api.deviceId = did
            UserDefaults.standard.set(did, forKey: "qw.device.id")
        }
        if let ak = result.appKey { UserDefaults.standard.set(ak, forKey: "qw.appkey") }
        return result
    }

    /// 解析 { code, data: { access_token, app_key, device_id, expire_at, meta_link_endpoint, status } }
    private static func parseLogin(_ obj: [String: Any]) -> LoginResult? {
        // data 可能是对象，也可能直接摊平在顶层
        let data = (obj["data"] as? [String: Any]) ?? obj

        func str(_ keys: [String]) -> String? {
            for k in keys {
                if let v = data[k] as? String, !v.isEmpty { return v }
                if let v = obj[k] as? String, !v.isEmpty { return v }
            }
            return nil
        }

        guard let token = str(["access_token", "accessToken", "token", "session_token"]) else {
            return nil
        }
        var r = LoginResult(token: token)
        r.deviceId = str(["device_id", "deviceId"])
        r.appKey = str(["app_key", "appKey"])
        r.status = str(["status", "state"])
        r.metaLinkEndpoint = str(["meta_link_endpoint"])
        if let e = data["expire_at"] as? Int64 { r.expireAt = e }
        else if let e = data["expire_at"] as? Int { r.expireAt = Int64(e) }
        else if let e = data["expire_at"] as? Double { r.expireAt = Int64(e) }
        return r
    }

    func restore() {
        if let t = UserDefaults.standard.string(forKey: "qw.token") { api.token = t }
        if let d = UserDefaults.standard.string(forKey: "qw.device.id") { api.deviceId = d }
    }

    func logout() async {
        try? await api.request("/api/m/v1/qw/auth/logout", method: "POST")
        api.token = nil
        UserDefaults.standard.removeObject(forKey: "qw.token")
    }
}
