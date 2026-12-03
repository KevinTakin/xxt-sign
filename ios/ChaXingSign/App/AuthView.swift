import SwiftUI

struct AuthView: View {
    @EnvironmentObject private var state: AppState
    @State private var username = ""
    @State private var password = ""
    @State private var registerMode = false
    @State private var busy = false
    @State private var error = ""

    var body: some View {
        ZStack {
            AuroraBackground()
            ScrollView {
                VStack(spacing: 22) {
                    Spacer(minLength: 46)

                    RoundedRectangle(cornerRadius: 24, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [.appAccent, .appAccent2],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 82, height: 82)
                        .overlay(
                            Text("签")
                                .font(.system(size: 34, weight: .heavy))
                                .foregroundColor(.white)
                        )
                        .shadow(color: Color.appAccent.opacity(0.45), radius: 26, x: 0, y: 14)

                    VStack(spacing: 7) {
                        Text("海棠校园签到通")
                            .font(.system(size: 27, weight: .bold))
                            .foregroundColor(.appText)
                        Text(registerMode ? "创建 App 账号后开始托管签到" : "登录 App 账号，托管你的学习通签到")
                            .font(.system(size: 12))
                            .foregroundColor(.appSub)
                    }

                    VStack(spacing: 12) {
                        field(title: "账号", text: $username, secure: false)
                        field(title: "密码", text: $password, secure: true)

                        if !error.isEmpty {
                            Text(error)
                                .font(.system(size: 11.5))
                                .foregroundColor(.appFail)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }

                        Button {
                            submit()
                        } label: {
                            HStack {
                                if busy { ProgressView().tint(.white) }
                                Text(busy ? (registerMode ? "注册中…" : "登录中…") : (registerMode ? "注 册" : "登 录"))
                                    .font(.system(size: 14, weight: .bold))
                            }
                            .foregroundColor(.white)
                            .frame(maxWidth: .infinity)
                            .frame(height: 48)
                            .background(
                                LinearGradient(
                                    colors: [.appAccent, .appAccent2],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
                            .shadow(color: Color.appAccent.opacity(0.28), radius: 18, x: 0, y: 10)
                        }
                        .buttonStyle(PressableButtonStyle())
                        .disabled(busy)
                        .opacity(busy ? 0.7 : 1)

                        Button {
                            registerMode.toggle()
                            error = ""
                        } label: {
                            Text(registerMode ? "已有账号？去登录" : "还没有账号？立即注册")
                                .font(.system(size: 12))
                                .foregroundColor(.appAccent2)
                        }
                        .padding(.top, 2)
                    }
                    .padding(18)
                    .cardStyle()

                    Text("账号仅用于同步签到记录，不接触学习通密码")
                        .font(.system(size: 10))
                        .foregroundColor(.appDim)
                        .multilineTextAlignment(.center)
                        .padding(.top, 4)

                    Text(LocalStore.versionText)
                        .font(.system(size: 10))
                        .foregroundColor(.appDim.opacity(0.7))

                    Spacer(minLength: 30)
                }
                .padding(.horizontal, 24)
            }
        }
    }

    private func field(title: String, text: Binding<String>, secure: Bool) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundColor(.appDim)
            Group {
                if secure {
                    SecureField("", text: text, prompt: Text(secure ? "至少 6 位" : "").foregroundColor(.appDim))
                } else {
                    TextField("", text: text, prompt: Text("至少 3 位").foregroundColor(.appDim))
                }
            }
            .font(.system(size: 14))
            .foregroundColor(.appText)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .padding(.horizontal, 13)
            .frame(height: 46)
            .background(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .fill(Color.white.opacity(0.05))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 13, style: .continuous)
                    .stroke(Color.white.opacity(0.08), lineWidth: 1)
            )
        }
    }

    private func submit() {
        let user = username.trimmingCharacters(in: .whitespacesAndNewlines)
        guard user.count >= 3 else {
            error = "账号至少 3 位"
            return
        }
        guard password.count >= 6 else {
            error = "密码至少 6 位"
            return
        }
        busy = true
        error = ""
        Task {
            let message = await state.login(
                username: user,
                password: password,
                register: registerMode
            )
            busy = false
            if let message { error = message }
        }
    }
}
