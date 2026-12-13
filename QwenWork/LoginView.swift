import SwiftUI

struct LoginView: View {
    @EnvironmentObject var session: AppSession
    @State private var phone = ""
    @State private var code = ""
    @State private var stage: Stage = .phone
    @State private var message = ""
    @State private var busy = false

    enum Stage { case phone, code }

    var body: some View {
        VStack(spacing: 22) {
            Spacer()
            Image(systemName: "sparkles.rectangle.stack.fill")
                .font(.system(size: 60))
                .foregroundStyle(.blue)
            Text("千问办公").font(.largeTitle.bold())
            Text("QwenWork · iOS 客户端（协议级还原）")
                .font(.subheadline).foregroundColor(.secondary)

            VStack(spacing: 14) {
                if stage == .phone {
                    TextField("手机号", text: $phone)
                        .keyboardType(.phonePad).textFieldStyle(.roundedBorder)
                        .autocapitalization(.none)
                    Button {
                        Task { await sendCode() }
                    } label: {
                        HStack { if busy { ProgressView() }; Text("获取验证码") }
                            .frame(maxWidth: .infinity).padding().foregroundColor(.white)
                            .background(Color.blue).cornerRadius(12)
                    }.disabled(busy || phone.isEmpty)
                } else {
                    TextField("验证码", text: $code)
                        .keyboardType(.numberPad).textFieldStyle(.roundedBorder)
                    Button {
                        Task { await verify() }
                    } label: {
                        HStack { if busy { ProgressView() }; Text("登录") }
                            .frame(maxWidth: .infinity).padding().foregroundColor(.white)
                            .background(Color.blue).cornerRadius(12)
                    }.disabled(busy || code.isEmpty)
                    Button("返回修改手机号") { stage = .phone; code = "" }
                        .font(.footnote)
                }
            }
            .padding(.horizontal)

            if !message.isEmpty {
                Text(message).font(.footnote).foregroundColor(.secondary)
                    .multilineTextAlignment(.center).padding(.horizontal)
            }
            Text("登录凭证由你本人验证码换取，客户端不存储密码。")
                .font(.caption2).foregroundColor(.secondary).multilineTextAlignment(.center)
            Spacer()
        }
        .padding()
    }

    func sendCode() async {
        busy = true; defer { busy = false }
        do {
            let msg = try await AuthService.shared.sendPhoneCode(phone)
            message = msg ?? "验证码已发送（若号码已注册）"
            stage = .code
        } catch {
            message = "发码失败：\(error.localizedDescription)"
        }
    }

    func verify() async {
        busy = true; defer { busy = false }
        do {
            let ok = try await AuthService.shared.verifyPhoneCode(phone, code: code)
            if ok {
                withAnimation { session.loggedIn = true }
            } else {
                message = "未返回 token，请检查端点/schema（见 README 调试说明）"
            }
        } catch {
            message = "登录失败：\(error.localizedDescription)"
        }
    }
}
