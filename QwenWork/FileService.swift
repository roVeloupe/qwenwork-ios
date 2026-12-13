import Foundation

struct CloudFile: Identifiable {
    let id = UUID()
    var name: String
    var size: Int64
    var remotePath: String = ""
    var url: String = ""
}

/// 文件链路（逆向确认的端点）：
///  POST /api/m/v1/qw/files/upload/{session_id}          上传会话文件
///  POST /api/m/v1/qw/files/upload/{session_id}/chunks   分片上传
///  GET  /api/m/v1/qw/files/files/{path}                 文件访问/下载
///  OSS 桶: mulerun-userdata-28f7.oss-cn-shanghai.aliyuncs.com
final class FileService {
    static let shared = FileService()
    private let api = APIClient.shared

    /// 上传本地文件到指定会话（multipart/form-data）。
    func upload(fileURL: URL, sessionId: String) async throws -> CloudFile {
        guard let u = URL(string: "\(api.baseURL)/api/m/v1/qw/files/upload/\(sessionId)") else {
            throw NSError(domain: "file", code: 1, userInfo: [NSLocalizedDescriptionKey: "非法 URL"])
        }
        let data = try Data(contentsOf: fileURL)
        let boundary = "----QWBoundary\(UUID().uuidString)"
        var body = Data()
        let fileName = fileURL.lastPathComponent
        func append(_ s: String) { body.append(s.data(using: .utf8)!) }
        append("--\(boundary)\r\n")
        append("Content-Disposition: form-data; name=\"file\"; filename=\"\(fileName)\"\r\n")
        append("Content-Type: application/octet-stream\r\n\r\n")
        body.append(data)
        append("\r\n--\(boundary)--\r\n")

        var req = URLRequest(url: u)
        req.httpMethod = "POST"
        for (k, v) in api.headers(auth: true) { req.setValue(v, forHTTPHeaderField: k) }
        req.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
        req.httpBody = body

        let (respData, resp) = try await URLSession.shared.data(for: req)
        let code = (resp as? HTTPURLResponse)?.statusCode ?? -1
        guard (200..<300).contains(code) else {
            throw NSError(domain: "file", code: code, userInfo: [NSLocalizedDescriptionKey: String(data: respData, encoding: .utf8) ?? "上传失败"])
        }
        var cf = CloudFile(name: fileName, size: Int64(data.count))
        if let obj = (try? JSONSerialization.jsonObject(with: respData)) as? [String: Any] {
            cf.remotePath = (obj["path"] as? String) ?? (obj["objectKey"] as? String) ?? ""
            cf.url = (obj["url"] as? String) ?? ""
        }
        return cf
    }

    /// 下载云端文件到本地临时目录，返回本地 URL。
    func download(remotePath: String, suggestedName: String? = nil) async throws -> URL {
        let encoded = remotePath.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? remotePath
        guard let u = URL(string: "\(api.baseURL)/api/m/v1/qw/files/files/\(encoded)") else {
            throw NSError(domain: "file", code: 2, userInfo: [NSLocalizedDescriptionKey: "非法下载 URL"])
        }
        var req = URLRequest(url: u)
        for (k, v) in api.headers(auth: true) { req.setValue(v, forHTTPHeaderField: k) }
        let (data, resp) = try await URLSession.shared.data(for: req)
        let code = (resp as? HTTPURLResponse)?.statusCode ?? -1
        guard (200..<300).contains(code) else {
            throw NSError(domain: "file", code: code, userInfo: [NSLocalizedDescriptionKey: "下载失败 HTTP \(code)"])
        }
        let name = suggestedName ?? (u.lastPathComponent.isEmpty ? "download.bin" : u.lastPathComponent)
        let dest = FileManager.default.temporaryDirectory.appendingPathComponent(name)
        try data.write(to: dest)
        return dest
    }

    /// 列出会话产物（逆向端点：desktop artifacts / Barn）
    func listArtifacts(sessionId: String) async throws -> [[String: Any]] {
        let obj = try await api.json("/api/m/v1/qw/chat/desktop/sessions/\(sessionId)/artifacts")
        return (obj["items"] as? [[String: Any]]) ?? (obj["artifacts"] as? [[String: Any]]) ?? []
    }
}
