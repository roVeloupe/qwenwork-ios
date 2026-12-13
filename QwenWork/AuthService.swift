import Foundation

struct LoginResult {
    var token: String              // 用于 Authorization: Bearer
    var loginToken: String?
    var qwenNoteToken: String?
    var deviceId: String?
    var appKey: String?
    var status: String?
    var requiresPhoneBinding: Bool?
    var userId: String?
    var maskedPhone: String?
}

/// 登录链路（字段对线上 API 实测 + so 结构确认）
///
/// send-code: {"phone_number","country_code"} -> {"code":"ok","data":{"expires_in":300}}
///
/// verify 响应（so: Envelope<VerifyPhoneCodeResponseWithQwenNoteToken>）：
/// {
///   "code":"ok",
///   "data":{
///     "login_token":"...",
///     "user_id":"...",
///     "masked_phone":"152****9570",
///     "requires_phone_binding":false,
///     "status":"...",
///     "qwen_note_token":{
///        "access_token":"...","app_key":"...","device_id":"...",
///        "expire_at":..., "meta_link_endpoint":"...","status":"..."
///     }
///   },
///   "trace_id":"..."
/// }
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
            // 把原始响应带出来，便于下一次直接定位（截断 600 字）
            let raw = (try? JSONSerialization.data(withJSONObject: obj, options: [.sortedKeys]))
                .flatMap { String(data: $0, encoding: .utf8) } ?? "\(obj)"
            throw NSError(domain: "auth", code: 3, userInfo: [
                NSLocalizedDescriptionKey: "登录成功但未解析到 token。原始响应：" + String(raw.prefix(600))
            ])
        }

        api.token = result.token
        UserDefaults.standard.set(result.token, forKey: "qw.token")

        // 服务端下发 device_id 是后续请求身份，必须覆盖本地随机值
        if let did = result.deviceId, !did.isEmpty {
            api.deviceId = did
            UserDefaults.standard.set(did, forKey: "qw.device.id")
        }
        if let ak = result.appKey { UserDefaults.standard.set(ak, forKey: "qw.appkey") }
        if let lt = result.loginToken { UserDefaults.standard.set(lt, forKey: "qw.login_token") }
        if let nt = result.qwenNoteToken { UserDefaults.standard.set(nt, forKey: "qw.note_token") }
        return result
    }

    /// 递归拍平所有层级（data 可能是对象/字符串/数组），再按键取值
    private static func parseLogin(_ obj: [String: Any]) -> LoginResult? {
        var flat: [String: Any] = [:]
        func walk(_ any: Any, depth: Int) {
            guard depth < 6 else { return }
            if let d = any as? [String: Any] {
                for (k, v) in d {
                    if flat[k] == nil { flat[k] = v }
                    walk(v, depth: depth + 1)
                }
            } else if let a = any as? [Any] {
                for v in a { walk(v, depth: depth + 1) }
            } else if let s = any as? String, s.hasPrefix("{"), s.hasSuffix("}"),
                      let d = (try? JSONSerialization.jsonObject(with: Data(s.utf8))) as? [String: Any] {
                walk(d, depth: depth + 1)
            }
        }
        walk(obj, depth: 0)

        func str(_ keys: [String]) -> String? {
            for k in keys {
                if let v = flat[k] as? String, !v.isEmpty { return v }
            }
            return nil
        }

        let loginToken = str(["login_token", "loginToken"])
        let noteToken = str(["access_token", "accessToken"])
        // 优先 login_token 作为 BFF Bearer；没有再退回 access_token
        guard let primary = loginToken ?? noteToken else { return nil }

        var r = LoginResult(token: primary)
        r.loginToken = loginToken
        r.qwenNoteToken = noteToken
        r.deviceId = str(["device_id", "deviceId"])
        r.appKey = str(["app_key", "appKey"])
        r.status = str(["status", "state"])
        r.userId = str(["user_id", "userId"])
        r.maskedPhone = str(["masked_phone"])
        if let b = flat["requires_phone_binding"] as? Bool { r.requiresPhoneBinding = b }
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
