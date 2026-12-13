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
        ScrollView {
            VStack(spacing: 26) {
                Spacer(minLength: 50)

                VStack(spacing: 14) {
                    Image(systemName: "sparkles.rectangle.stack.fill")
                        .font(.system(size: 62))
                        .foregroundStyle(.white, .cyan)
                        .shadow(color: .cyan.opacity(0.6), radius: 24)
                    GlassTitle(text: "千问办公")
                    Text("QwenWork · iOS 26 · Liquid Glass")
                        .font(.footnote.weight(.medium))
                        .foregroundStyle(.white.opacity(0.65))
                }

                VStack(spacing: 16) {
                    if stage == .phone {
                        field(icon: "phone.fill", placeholder: "手机号", text: $phone, keyboard: .phonePad)
                        Button {
                            Task { await sendCode() }
                        } label: {
                            HStack(spacing: 8) {
                                if busy { ProgressView().tint(.white) }
                                Text(busy ? "发送中…" : "获取验证码")
                            }
                        }
                        .buttonStyle(GlassPrimaryStyle())
                        .disabled(busy || phone.isEmpty)
                    } else {
                        field(icon: "lock.fill", placeholder: "验证码", text: $code, keyboard: .numberPad)
                        Button {
                            Task { await verify() }
                        } label: {
                            HStack(spacing: 8) {
                                if busy { ProgressView().tint(.white) }
                                Text(busy ? "登录中…" : "登录")
                            }
                        }
                        .buttonStyle(GlassPrimaryStyle())
                        .disabled(busy || code.isEmpty)

                        Button("修改手机号") { stage = .phone; code = "" }
                            .buttonStyle(GlassSecondaryStyle())
                    }

                    if !message.isEmpty {
                        Text(message)
                            .font(.footnote)
                            .foregroundStyle(.white.opacity(0.7))
                            .multilineTextAlignment(.center)
                    }
                }
                .glassCard(cornerRadius: 30)
                .padding(.horizontal, 4)

                Text("验证码由你的手机接收，客户端不存储密码。")
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.45))
                    .multilineTextAlignment(.center)

                Spacer(minLength: 30)
            }
            .padding(.horizontal, 22)
        }
        .scrollIndicators(.hidden)
    }

    private func field(icon: String, placeholder: String, text: Binding<String>, keyboard: UIKeyboardType) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon).foregroundStyle(.white.opacity(0.65)).frame(width: 20)
            TextField("", text: text, prompt: Text(placeholder).foregroundStyle(.white.opacity(0.4)))
                .keyboardType(keyboard)
                .textInputAutocapitalization(.never)
                .foregroundStyle(.white)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 13)
        .glassEffect(.regular, in: .rect(cornerRadius: 16))
    }

    func sendCode() async {
        busy = true; defer { busy = false }
        do {
            let msg = try await AuthService.shared.sendPhoneCode(phone)
            message = msg ?? "验证码已发送（若号码已注册）"
            withAnimation(.snappy) { stage = .code }
        } catch {
            message = "发码失败：\(error.localizedDescription)"
        }
    }

    func verify() async {
        busy = true; defer { busy = false }
        do {
            let ok = try await AuthService.shared.verifyPhoneCode(phone, code: code)
            if ok {
                withAnimation(.smooth) { session.loggedIn = true }
            } else {
                message = "未返回 token，请检查端点/schema"
            }
        } catch {
            message = "登录失败：\(error.localizedDescription)"
        }
    }
}
