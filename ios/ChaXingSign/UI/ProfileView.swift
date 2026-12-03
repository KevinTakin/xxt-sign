import SwiftUI

struct ProfileView: View {
    @EnvironmentObject private var state: AppState
    @State private var showLogin = false
    @State private var showMap = false
    @State private var deleting: CxAccount?
    @State private var showLogout = false
    @State private var presetText = LocalStore.presetLocation?.address ?? ""

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                Text("我的")
                    .font(.system(size: 26, weight: .bold))
                    .foregroundColor(.appText)

                appCard

                SectionHeader(title: "学习通账号", hint: "\(state.accounts.count) 个")
                accountsCard

                SectionHeader(title: "设置")
                settingsCard

                Button {
                    showLogout = true
                } label: {
                    Text("退出登录")

                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(.appFail)
                        .frame(maxWidth: .infinity)
                        .frame(height: 46)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(Color.appFail.opacity(0.08))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(Color.appFail.opacity(0.22), lineWidth: 1)
                        )
                }
                .buttonStyle(PressableButtonStyle())
                .padding(.top, 8)

                Text("海棠校园签到通 \(LocalStore.versionText)")
                    .font(.system(size: 10))
                    .foregroundColor(.appDim)
                    .frame(maxWidth: .infinity)

                Spacer(minLength: 12)
            }
            .padding(.horizontal, 20)
            .padding(.top, 14)
        }
        .sheet(isPresented: $showLogin) {
            CxLoginView()
                .environmentObject(state)
        }
        .sheet(isPresented: $showMap) {
            MapPickerView(initial: LocalStore.presetLocation) { location in
                LocalStore.presetLocation = location
                presetText = location.address
                state.showToast("签到位置已保存")
            }
        }
        .alert("删除学习通账号", isPresented: Binding(
            get: { deleting != nil },
            set: { if !$0 { deleting = nil } }
        )) {
            Button("删除", role: .destructive) {
                if let account = deleting {
                    state.removeAccount(account.uid)
                    state.showToast("已删除该学习通账号")
                }
                deleting = nil
            }
            Button("取消", role: .cancel) { deleting = nil }
        } message: {
            Text("删除后需要重新登录该账号，已保存的签到记录不会丢失。")
        }
        .confirmationDialog("退出登录", isPresented: $showLogout, titleVisibility: .visible) {
            Button("退出", role: .destructive) { state.logout() }
            Button("取消", role: .cancel) {}
        } message: {
            Text("退出后需要重新登录 App 账号。学习通绑定和本机记录会保留。")
        }
    }

    private var appCard: some View {
        HStack(spacing: 12) {
            Text(String(state.appUser.prefix(1)).uppercased())
                .font(.system(size: 18, weight: .bold))
                .foregroundColor(.white)
                .frame(width: 46, height: 46)
                .background(
                    LinearGradient(
                        colors: [.appAccent, .appAccent2],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

            VStack(alignment: .leading, spacing: 3) {
                Text(state.appUser.isEmpty ? "未登录" : state.appUser)
                    .font(.system(size: 14, weight: .bold))
                    .foregroundColor(.appText)
                Text("App 账号已登录")
                    .font(.system(size: 11))
                    .foregroundColor(.appSub)
            }
            Spacer()
            Text("已同步")
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(.appOK)
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(Capsule().fill(Color.appOK.opacity(0.12)))
                .overlay(Capsule().stroke(Color.appOK.opacity(0.2), lineWidth: 1))
        }
        .cardStyle()
    }

    private var accountsCard: some View {
        VStack(spacing: 0) {
            if state.accounts.isEmpty {
                EmptyHintView(text: "还没有绑定学习通账号")
            } else {
                ForEach(state.accounts) { account in
                    accountRow(account)
                    if account.uid != state.accounts.last?.uid {
                        Rectangle()
                            .fill(Color.white.opacity(0.05))
                            .frame(height: 1)
                    }
                }
            }

            Button {
                showLogin = true
            } label: {
                Text("添加学习通账号")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.appAccent2)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
                    .background(
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .fill(Color.white.opacity(0.05))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 13, style: .continuous)
                            .stroke(Color.white.opacity(0.08), lineWidth: 1)
                    )
            }
            .buttonStyle(PressableButtonStyle())
            .padding(.top, 10)
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color.white.opacity(0.035))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Color.white.opacity(0.07), lineWidth: 1)
        )
    }

    private func accountRow(_ account: CxAccount) -> some View {
        let isCurrent = account.uid == LocalStore.currentUid
        return HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 5) {
                    Text(account.name.isEmpty ? "学习通用户" : account.name)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(.appText)
                        .lineLimit(1)
                    if isCurrent {
                        Text("当前")
                            .font(.system(size: 9, weight: .bold))
                            .foregroundColor(.appOK)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(Color.appOK.opacity(0.12)))
                    }
                }
                Text(accountSubtitle(account))
                    .font(.system(size: 10))
                    .foregroundColor(.appDim)
                    .lineLimit(1)
            }

            Spacer()

            if !isCurrent {
                Button {
                    state.switchAccount(account.uid)
                    state.showToast("已切换到 \(account.label)")
                } label: {
                    Text("切换")
                        .font(.system(size: 10.5))
                        .foregroundColor(.appAccent2)
                }
                .buttonStyle(.plain)
            }

            Button {
                deleting = account
            } label: {
                Text("删除")
                    .font(.system(size: 10.5))
                    .foregroundColor(.appFail)
            }
            .buttonStyle(.plain)
        }
        .padding(.vertical, 10)
    }

    private func accountSubtitle(_ account: CxAccount) -> String {
        var parts: [String] = []
        if !account.phone.isEmpty { parts.append("账号 \(account.phone)") }
        parts.append("uid \(account.uid)")
        return parts.joined(separator: " · ")
    }

    private var settingsCard: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("刷新时自动签到")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(.appText)
                    Text("不后台轮询，仅在手动刷新时提交普通签到")
                        .font(.system(size: 10.5))
                        .foregroundColor(.appDim)
                }
                Spacer()
                Toggle("", isOn: Binding(
                    get: { state.autoSign },
                    set: { value in
                        state.autoSign = value
                        LocalStore.autoSign = value
                        state.showToast(value ? "已开启刷新时自动签到" : "已关闭刷新时自动签到")
                    }
                ))
                .labelsHidden()
                .tint(.appAccent)
            }
            .padding(.vertical, 12)

            Rectangle()
                .fill(Color.white.opacity(0.05))
                .frame(height: 1)

            Button {
                showMap = true
            } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("签到位置")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundColor(.appText)
                        Text(presetText.isEmpty ? "未设置 · 位置签到时使用本机真实定位" : presetText)
                            .font(.system(size: 10.5))
                            .foregroundColor(.appDim)
                            .lineLimit(1)
                    }
                    Spacer()
                    Text("选点")
                        .font(.system(size: 10.5))
                        .foregroundColor(.appAccent2)
                }
                .padding(.vertical, 12)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
        .background(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color.white.opacity(0.035))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Color.white.opacity(0.07), lineWidth: 1)
        )
    }
}
