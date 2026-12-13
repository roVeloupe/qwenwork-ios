import Foundation

enum APIError: Error, LocalizedError {
    case badStatus(Int, String)
    case noToken
    var errorDescription: String? {
        switch self {
        case .badStatus(let c, let m): return "HTTP \(c)：\(m)"
        case .noToken: return "尚未登录，缺少 Bearer token"
        }
    }
}

/// 轻量 BFF 客户端（真实端点 qwenwork.cn）
final class APIClient {
    static let shared = APIClient()

    var baseURL = "https://qwenwork.cn"
    var token: String?
    var deviceId: String = {
        let k = "qw.device.id"
        if let v = UserDefaults.standard.string(forKey: k) { return v }
        let v = UUID().uuidString.lowercased()
        UserDefaults.standard.set(v, forKey: k)
        return v
    }()

    func headers(auth: Bool = true) -> [String: String] {
        var h: [String: String] = [
            "X-Client-Source": "mobile_app",
            "X-Client-Platform": "ios",
            "Content-Type": "application/json",
            "x-qwenwork-device-id": deviceId,
            "x-request-id": UUID().uuidString,
            "x-trace-id": UUID().uuidString,
            "Accept": "application/json",
        ]
        if auth, let t = token { h["Authorization"] = "Bearer \(t)" }
        return h
    }

    @discardableResult
    func request(
        _ path: String,
        method: String = "GET",
        body: [String: Any]? = nil,
        auth: Bool = true
    ) async throws -> Data {
        guard let u = URL(string: baseURL + path) else {
            throw APIError.badStatus(0, "非法 URL")
        }
        var req = URLRequest(url: u)
        req.httpMethod = method
        for (k, v) in headers(auth: auth) { req.setValue(v, forHTTPHeaderField: k) }
        if let b = body { req.httpBody = try JSONSerialization.data(withJSONObject: b, options: []) }

        let (data, resp) = try await URLSession.shared.data(for: req)
        let code = (resp as? HTTPURLResponse)?.statusCode ?? -1
        guard (200..<300).contains(code) else {
            throw APIError.badStatus(code, Self.errorMessage(from: data))
        }
        return data
    }

    func json(_ path: String, method: String = "GET", body: [String: Any]? = nil, auth: Bool = true) async throws -> [String: Any] {
        let d = try await request(path, method: method, body: body, auth: auth)
        return (try? JSONSerialization.jsonObject(with: d) as? [String: Any]) ?? [:]
    }

    /// 服务端错误体：{"code":"bad-request","msg":"...","data":null,"trace_id":"..."}
    /// 优先取 msg，其次 code，避免把整坨 JSON 甩给用户。
    static func errorMessage(from data: Data) -> String {
        if let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] {
            if let msg = obj["msg"] as? String, !msg.isEmpty { return msg }
            if let code = obj["code"] as? String, code != "ok" { return code }
            if let err = obj["error"] as? String, !err.isEmpty { return err }
        }
        let raw = String(data: data, encoding: .utf8) ?? ""
        return raw.isEmpty ? "请求失败" : String(raw.prefix(200))
    }
}
