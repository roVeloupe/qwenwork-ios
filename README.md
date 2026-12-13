# QwenWork iOS 客户端（协议级还原）

基于对 `QwenWork-latest.apk` 的完整逆向，用 SwiftUI 重写、面向 **iOS 26 / Liquid Glass** 的 iOS 客户端。由 GitHub Actions 的 macOS runner 编译打包成 IPA。

## 真实还原的部分（非模拟）

- **云端发现 Discovery**：从 `libqw_ffi.so` 机器码逆向出 `LookupReq` 精确结构，Swift 原生实现请求 + CryptoKit Ed25519 验签 + protobuf 解码，拿当日真实网关（如 `wss://8.133.224.85:443/ws`）。已在本环境用 Python 版实测 HTTP 200 且验签通过。
- **登录**：手机号发码 / 验证码校验，走真实 BFF 端点，字段已实测确认：
  - `POST /api/m/v1/qw/auth/phone/send-code` → `{"phone_number":"...","country_code":"+86"}`，返回 `{"code":"ok","data":{"expires_in":300}}`
  - `POST /api/m/v1/qw/auth/phone/verify` → `{"phone_number":"...","country_code":"+86","code":"123456"}`
  - 成功响应（so 结构 `VerifyPhoneCodeResponseWithQwenNoteToken` 确认）：`access_token / app_key / device_id / expire_at / meta_link_endpoint / status`；服务端下发的 `device_id` 会覆盖本地随机值用于后续请求头。
- **发消息**：WebSocket `/api/chat-ws` + ACP JSON-RPC 2.0（`initialize`/`session/new`/`session/prompt`/`session/update`），流式解析 assistant/thought/tool 事件。
- **文件**：上传 `/api/m/v1/qw/files/upload/{session_id}`、下载 `/api/m/v1/qw/files/files/{path}`、产物列表。
- **UI**：iOS 26 原生 Liquid Glass（`glassEffect` / 玻璃卡片 / 浮动玻璃 Tab/导航栏）。
- **请求头**：按 so 逆向的 `X-Client-Source/X-Client-Platform/x-qwenwork-device-id/x-trace-id/Authorization` 等。

## 边界

- 登录凭证（验证码）必须你本人手机号接收，客户端不存储密码。
- 部分 BFF 响应的 JSON schema 静态逆向无法 100% 确定，已做多字段容错；如连真云端时某端点返回结构不符，按 README 抓包校准即可。
- 本工程用于安全研究与学习。

## 构建 IPA

推送到 main 分支会自动触发 `.github/workflows/build.yml`：
1. macOS runner + Xcode 15
2. XcodeGen 生成工程
3. `xcodebuild` 编译（ad-hoc，无签名）
4. 打包 `Payload/*.app` 为 `QwenWork.ipa`
5. 上传为 artifact `QwenWork-IPA`

下载的 IPA 为 ad-hoc 未签名，需用 AltStore / Sideloadly / 企业签名重签后安装到真机。

## 文件结构

```
QwenWork/
  QwenWorkApp.swift      App 入口 + 全局会话
  RootView.swift         根视图 + Tab
  DiscoveryClient.swift  云端发现 + 验签（真实链路）
  Protobuf.swift         protobuf wire 解码器
  APIClient.swift        BFF HTTP + 鉴权头
  AuthService.swift      登录
  ChatService.swift      WebSocket + ACP 发消息
  FileService.swift      文件上传下载
  LoginView / DiscoveryView / ChatView / FileView / SettingsView
project.yml              XcodeGen 配置
.github/workflows/build.yml  构建 IPA
```
