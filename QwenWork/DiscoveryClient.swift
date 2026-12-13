import Foundation
import CryptoKit

/// 千问办公云端接入点
struct AccessPoint {
    var uri: String = ""
    var weight: Int = 0
    var expires: Int64 = 0
    var sni: String = ""
}

struct DiscoveryResult {
    var accessPoints: [AccessPoint] = []
    var verified: Bool = false
    var fetchedAt: Date = Date()
    var rawPayloadHex: String = ""
}

enum DiscoveryError: Error, LocalizedError {
    case badStatus(Int, String)
    case missingField
    case signatureInvalid
    case noAccessPoint
    var errorDescription: String? {
        switch self {
        case .badStatus(let c, let m): return "discovery HTTP \(c): \(m)"
        case .missingField: return "响应缺少 payload/sign"
        case .signatureInvalid: return "Ed25519 验签失败，响应可能被篡改"
        case .noAccessPoint: return "未解析到任何接入点"
        }
    }
}

/// 从 libqw_ffi.so 逆向还原的官方 discovery 客户端。
/// LookupReq 精确结构（serialize 机器码反编译）：platform/app_key/org_id/user_id/key_id(u32)。
/// 响应 payload 为 protobuf，sign 为 Ed25519 签名，公钥内嵌于 so。
final class DiscoveryClient {
    static let shared = DiscoveryClient()

    let primaryURL = "https://qwenwork.cn/discovery/v1/lookup"
    let backupURL  = "https://cn-main-3uvzij.mulerun.cn/discovery/v1/lookup"
    // 内嵌信任根 (so @ 0x2b4d6f7)
    let publicKeyB64 = "t/RKDkg3wp29a1pKzSc9n2Bl0ETU17bsf5oulkxM9II="

    private var cache: DiscoveryResult?
    private let ttl: TimeInterval = 45  // 网关几十分钟轮换，留足余量

    /// 取当日真实云端网关；带缓存。失败自动切备用域名。
    func lookup(force: Bool = false) async throws -> DiscoveryResult {
        if !force, let c = cache, Date().timeIntervalSince(c.fetchedAt) < ttl, !c.accessPoints.isEmpty {
            return c
        }
        do {
            let r = try await perform(url: primaryURL)
            cache = r
            return r
        } catch {
            let r = try await perform(url: backupURL)
            cache = r
            return r
        }
    }

    private func perform(url: String) async throws -> DiscoveryResult {
        guard let u = URL(string: url) else { throw DiscoveryError.missingField }
        let body: [String: Any] = [
            "platform": "mobile",
            "app_key": "qwenwork",
            "org_id": "",
            "user_id": "",
            "key_id": 1,            // 0/2 -> unsupported key_id
        ]
        let json = try JSONSerialization.data(withJSONObject: body, options: [.sortedKeys])
        var req = URLRequest(url: u)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("okhttp/4.12.0", forHTTPHeaderField: "User-Agent")
        req.httpBody = json

        let (data, resp) = try await URLSession.shared.data(for: req)
        let code = (resp as? HTTPURLResponse)?.statusCode ?? -1
        guard code == 200 else {
            let msg = String(data: data, encoding: .utf8) ?? ""
            throw DiscoveryError.badStatus(code, msg)
        }
        guard let obj = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let payloadB64 = obj["payload"] as? String,
              let signB64 = obj["sign"] as? String,
              let payload = Data(base64Encoded: payloadB64),
              let sign = Data(base64Encoded: signB64) else {
            throw DiscoveryError.missingField
        }
        guard verify(payload: payload, signature: sign) else {
            throw DiscoveryError.signatureInvalid
        }
        let aps = try parseAccessPoints(payload)
        guard !aps.isEmpty else { throw DiscoveryError.noAccessPoint }
        var result = DiscoveryResult()
        result.accessPoints = aps
        result.verified = true
        result.rawPayloadHex = payload.map { String(format: "%02x", $0) }.joined()
        return result
    }

    /// CryptoKit Ed25519 验签（对应 so 内嵌公钥）
    func verify(payload: Data, signature: Data) -> Bool {
        guard let keyData = Data(base64Encoded: publicKeyB64) else { return false }
        do {
            let key = try Ed25519.PublicKey(rawRepresentation: keyData)
            let sig = try Ed25519.Signature(rawRepresentation: signature)
            return key.isValidSignature(sig, for: payload)
        } catch {
            return false
        }
    }

    /// LookupResp { repeated AccessPoint aps=1 }
    /// AccessPoint { uri=1, weight=2, expires=3, sni=4 }
    func parseAccessPoints(_ payload: Data) throws -> [AccessPoint] {
        let top = try Protobuf.decode(payload)
        var result: [AccessPoint] = []
        for f in top where f.number == 1 && f.wireType == 2 {
            guard let msg = f.data else { continue }
            var ap = AccessPoint()
            for inner in (try? Protobuf.decode(msg)) ?? [] {
                switch inner.number {
                case 1: ap.uri = inner.data.flatMap { String(data: $0, encoding: .utf8) } ?? ""
                case 2: ap.weight = Int(inner.varint ?? 0)
                case 3: ap.expires = Int64(inner.varint ?? 0)
                case 4: ap.sni = inner.data.flatMap { String(data: $0, encoding: .utf8) } ?? ""
                default: break
                }
            }
            if !ap.uri.isEmpty { result.append(ap) }
        }
        return result
    }
}
