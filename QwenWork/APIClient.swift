import Foundation

/// 逆向出的鉴权/追踪请求头（so: connection/implementation.rs）
enum APIError: Error, LocalizedError {
    case badStatus(Int, String)
    case noToken
    var errorDescription: String? {
        switch self {
        case .badStatus(let c, let m): return "HTTP \(c): \(m)"
        case .noToken: return "尚未登录，缺少 Bearer token"
        }
    }
}

/// 轻量 BFF 客户端。baseURL 由 discovery 结果中的 BFF 地址决定，
/// 默认落到生产域名；token 登录后注入。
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
        guard let u = URL(string: baseURL + path) else { throw APIError.noToken }
        var req = URLRequest(url: u)
        req.httpMethod = method
        for (k, v) in headers(auth: auth) { req.setValue(v, forHTTPHeaderField: k) }
        if let b = body { req.httpBody = try JSONSerialization.data(withJSONObject: b, options: []) }

        let (data, resp) = try await URLSession.shared.data(for: req)
        let code = (resp as? HTTPURLResponse)?.statusCode ?? -1
        guard (200..<300).contains(code) else {
            throw APIError.badStatus(code, String(data: data, encoding: .utf8) ?? "")
        }
        return data
    }

    func json(_ path: String, method: String = "GET", body: [String: Any]? = nil, auth: Bool = true) async throws -> [String: Any] {
        let d = try await request(path, method: method, body: body, auth: auth)
        return (try? JSONSerialization.jsonObject(with: d) as? [String: Any]) ?? [:]
    }
}
