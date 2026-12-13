import SwiftUI

struct LoginView: View {
    @EnvironmentObject var session: AppSession
    @State private var countryCode = "+86"
    @State private var phone = ""
    @State private var code = ""
    @State private var stage: Stage = .phone
    @State private var message = ""
    @State private var isError = false
    @State private var busy = false
    @State private var countdown = 0

    enum Stage { case phone, code }

    var body: some View {
        ScrollView {
            VStack(spacing: 26) {
                Spacer(minLength: 44)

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

                VStack(spacing: 14) {
                    if stage == .phone {
                        // 国家码 + 手机号
                        HStack(spacing: 8) {
                            Image(systemName: "phone.fill")
                                .foregroundStyle(.white.opacity(0.65))
                                .frame(width: 20)
                            TextField("", text: $countryCode,
                                      prompt: Text("+86").foregroundStyle(.white.opacity(0.4)))
                                .keyboardType(.phonePad)
                                .frame(width: 62)
                                .foregroundStyle(.white)
                            Divider().frame(height: 20).overlay(.white.opacity(0.2))
                            TextField("", text: $phone,
                                      prompt: Text("手机号").foregroundStyle(.white.opacity(0.4)))
                                .keyboardType(.phonePad)
                                .foregroundStyle(.white)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 13)
                        .glassEffect(.regular, in: .rect(cornerRadius: 16))

                        Button {
                            Task { await sendCode() }
                        } label: {
                            HStack(spacing: 8) {
                                if busy { ProgressView().tint(.white) }
                                Text(buttonTitle(busyText: "发送中…",
                                                 normal: countdown > 0 ? "\(countdown)s 后重发" : "获取验证码"))
                            }
                        }
                        .buttonStyle(GlassPrimaryStyle())
                        .disabled(busy || phone.isEmpty || countdown > 0)
                    } else {
                        field(icon: "lock.fill", placeholder: "6 位验证码", text: $code, keyboard: .numberPad)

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

                        HStack(spacing: 16) {
                            Button("修改手机号") {
                                withAnimation(.snappy) { stage = .phone; code = ""; message = "" }
                            }
                            Button(countdown > 0 ? "\(countdown)s" : "重新发送") {
                                Task { await sendCode() }
                            }
                            .disabled(countdown > 0 || busy)
                        }
                        .buttonStyle(GlassSecondaryStyle())
                    }

                    if !message.isEmpty {
                        Text(message)
                            .font(.footnote)
                            .foregroundStyle(isError ? Color(red: 1, green: 0.55, blue: 0.55)
                                                     : .white.opacity(0.72))
                            .multilineTextAlignment(.center)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .glassCard(cornerRadius: 30)
                .padding(.horizontal, 4)

                Text("验证码由你的手机接收，客户端不存储密码。")
                    .font(.caption2)
                    .foregroundStyle(.white.opacity(0.45))
                    .multilineTextAlignment(.center)

                Spacer(minLength: 24)
            }
            .padding(.horizontal, 22)
        }
        .scrollIndicators(.hidden)
    }

    private func buttonTitle(busyText: String, normal: String) -> String { busy ? busyText : normal }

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

    private func startCountdown(_ seconds: Int) {
        countdown = seconds
        Task { @MainActor in
            while countdown > 0 {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                countdown -= 1
            }
        }
    }

    func sendCode() async {
        busy = true; defer { busy = false }
        do {
            let exp = try await AuthService.shared.sendPhoneCode(phone: phone, countryCode: countryCode)
            isError = false
            message = "验证码已发送，请查看手机短信"
            withAnimation(.snappy) { stage = .code }
            startCountdown(min(60, exp))
        } catch {
            isError = true
            message = error.localizedDescription
        }
    }

    func verify() async {
        busy = true; defer { busy = false }
        do {
            let result = try await AuthService.shared.verifyPhoneCode(phone: phone, countryCode: countryCode, code: code)
            // 服务端可能返回 pending_identity / workspace 等中间状态，先进主界面显示
            if let st = result.status, !st.isEmpty, st != "authenticated", st != "ok" {
                message = "登录成功（状态：\(st)）"
            }
            withAnimation(.smooth) { session.loggedIn = true }
        } catch {
            isError = true
            message = error.localizedDescription
        }
    }
}
