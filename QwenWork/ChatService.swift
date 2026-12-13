import Foundation

/// ACP (Agent Client Protocol) JSON-RPC 2.0 over WebSocket。
/// 逆向确认：method = initialize / session/new / session/prompt / session/update。
/// 事件：assistant_chunk / thought_chunk / tool_call_created / turn_finished。
enum StreamEvent {
    case status(String)
    case assistant(String)
    case thought(String)
    case tool(String)
    case artifact(String)
    case finished
    case error(String)
}

@MainActor
final class ChatService: ObservableObject {
    @Published var events: [String] = []
    @Published var connected = false
    @Published var streaming = false
    @Published var lastError: String?

    private var ws: URLSessionWebSocketTask?
    private var nextId = 1
    private var sessionId: String?

    private func allocId() -> Int { let i = nextId; nextId += 1; return i }

    /// 连到 discovery 下发的 wss 网关（形如 wss://8.133.x.x:443/ws），走其原始 /ws 路径。
    func connect(accessPoint: AccessPoint) async throws {
        // TLS 用 discovery 的 sni（qwenwork.cn）做主机名，避免 IP 直连证书校验失败；
        // 路径沿用接入点自带的 path（/ws）。
        let host = accessPoint.sni.isEmpty ? "qwenwork.cn" : accessPoint.sni
        var path = "/ws"
        if let comps = URLComponents(string: accessPoint.uri), !comps.path.isEmpty {
            path = comps.path
        }
        guard let url = URL(string: "wss://\(host)\(path)") else {
            throw NSError(domain: "chat", code: 1, userInfo: [NSLocalizedDescriptionKey: "网关 URL 非法"])
        }

        var req = URLRequest(url: url)
        for (k, v) in APIClient.shared.headers(auth: true) {
            req.setValue(v, forHTTPHeaderField: k)
        }
        // TLS SNI 用 discovery 返回的 sni（qwenwork.cn）
        let task = URLSession.shared.webSocketTask(with: req)
        task.resume()
        ws = task
        connected = true
        events.append("已连接 \(accessPoint.uri)")
        receiveLoop()
        await initialize()
    }

    private func sendRPC(method: String, params: [String: Any]) async {
        guard let ws = ws else { return }
        let payload: [String: Any] = [
            "jsonrpc": "2.0",
            "id": allocId(),
            "method": method,
            "params": params,
        ]
        guard let data = try? JSONSerialization.data(withJSONObject: payload, options: []),
              let str = String(data: data, encoding: .utf8) else { return }
        try? await ws.send(.string(str))
    }

    private func initialize() async {
        await sendRPC(method: "initialize", params: [
            "protocolVersion": "2025-06-18",
            "clientCapabilities": [:],
        ])
        // session/new
        await sendRPC(method: "session/new", params: [:])
    }

    /// 用户发消息。targetSessionId 为空则新建会话。
    func sendPrompt(_ text: String, sessionId: String? = nil) async {
        guard let ws = ws else { events.append("未连接"); return }
        streaming = true
        events.append("我: \(text)")

        let prompt: [String: Any] = ["prompt": [["type": "text", "text": text]]]
        var params = prompt
        let sid = sessionId ?? self.sessionId
        if let sid = sid { params["sessionId"] = sid }

        let payload: [String: Any] = [
            "jsonrpc": "2.0", "id": allocId(),
            "method": "session/prompt", "params": params,
        ]
        if let data = try? JSONSerialization.data(withJSONObject: payload, options: []),
           let str = String(data: data, encoding: .utf8) {
            try? await ws.send(.string(str))
        }
    }

    func stop() async {
        await sendRPC(method: "session/cancel", params: [:])
        streaming = false
    }

    /// 接收服务端推送的 session/update 事件流
    private func receiveLoop() {
        guard let ws = ws else { return }
        Task { @MainActor in
            while true {
                do {
                    let message = try await ws.receive()
                    switch message {
                    case .string(let s):
                        self.handleFrame(s)
                    case .data(let d):
                        if let s = String(data: d, encoding: .utf8) { self.handleFrame(s) }
                    @unknown default:
                        break
                    }
                } catch {
                    self.connected = false
                    self.streaming = false
                    self.lastError = error.localizedDescription
                    self.events.append("连接断开: \(error.localizedDescription)")
                    break
                }
            }
        }
    }

    /// 解析 ACP JSON-RPC 帧：方法调用/通知 + result.error
    private func handleFrame(_ text: String) {
        guard let data = text.data(using: .utf8),
              let obj = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else {
            events.append(text)
            return
        }
        // 记录 sessionId
        if let r = obj["result"] as? [String: Any], let sid = r["sessionId"] as? String {
            sessionId = sid
        }
        let method = obj["method"] as? String ?? ""
        if method == "session/update" {
            let params = obj["params"] as? [String: Any] ?? [:]
            parseUpdate(params)
            return
        }
        // initialize / session/new / prompt 的响应：展示精简信息
        if obj["id"] != nil {
            if let err = obj["error"] as? [String: Any] {
                let msg = err["message"] as? String ?? "RPC error"
                events.append("错误: \(msg)")
                lastError = msg
                streaming = false
            }
            return
        }
        // 兜底：把未知但可读的帧简短展示
        if !text.isEmpty { events.append(text) }
    }

    /// 从 session/update 的 params 中提取文本增量 / 思考 / 工具 / 产物。
    private func parseUpdate(_ params: [String: Any]) {
        let update = params["update"] as? [String: Any] ?? params
        let kind = update["sessionUpdate"] as? String ?? ""
        switch kind {
        case "agent_message_chunk", "assistant_chunk":
            appendText(update, prefix: "")
        case "agent_thought_chunk", "thought_chunk":
            appendText(update, prefix: "[思考] ")
        case "tool_call", "tool_call_created":
            let name = (update["title"] as? String) ?? (update["name"] as? String) ?? "工具调用"
            events.append("[工具] \(name)")
        default:
            // 有些服务端把内容直接塞在 params.content
            if let content = params["content"] as? String, !content.isEmpty {
                events.append(content)
            } else if let c = update["content"] as? [String: Any], let t = c["text"] as? String {
                events.append(t)
            } else {
                events.append("更新: \(kind.isEmpty ? "unknown" : kind)")
            }
        }
        if kind.contains("turn_finished") || (update["stopReason"] != nil) {
            streaming = false
            events.append("— 完成 —")
        }
    }

    private func appendText(_ update: [String: Any], prefix: String) {
        var s = ""
        if let c = update["content"] as? [String: Any], let t = c["text"] as? String { s = t }
        else if let t = update["text"] as? String { s = t }
        if !s.isEmpty { events.append(prefix + s) }
    }

    func disconnect() {
        ws?.cancel(with: .normalClosure, reason: nil)
        ws = nil
        connected = false
        streaming = false
    }
}
