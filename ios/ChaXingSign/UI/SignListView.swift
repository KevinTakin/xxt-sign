import SwiftUI

enum SignFilter: String, CaseIterable, Identifiable {
    case all
    case pending
    case done

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: return "全部"
        case .pending: return "待签到"
        case .done: return "已完成"
        }
    }
}

struct SignListView: View {
    @EnvironmentObject private var state: AppState
    let onSign: (ActivityItem) -> Void
    let onScan: () -> Void
    @State private var filter: SignFilter = .all

    private var filtered: [ActivityItem] {
        switch filter {
        case .all:
            return state.items
        case .pending:
            return state.items.filter { $0.pending }
        case .done:
            return state.items.filter { $0.state == .done }
        }
    }

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 13) {
                    header
                    summary
                    chips
                    list
                    Spacer(minLength: 70)
                }
                .padding(.horizontal, 20)
                .padding(.top, 14)
            }

            Button(action: onScan) {
                Image(systemName: "qrcode.viewfinder")
                    .font(.system(size: 24, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(width: 56, height: 56)
                    .background(
                        LinearGradient(
                            colors: [.appAccent, .appAccent2],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 19, style: .continuous))
                    .shadow(color: Color.appAccent.opacity(0.4), radius: 22, x: 0, y: 12)
            }
            .buttonStyle(PressableButtonStyle())
            .padding(.trailing, 22)
            .padding(.bottom, 18)
        }
    }

    private var header: some View {
        HStack {
            Text("签到")
                .font(.system(size: 26, weight: .bold))
                .foregroundColor(.appText)
            Spacer()
            Button {
                Task { await state.refresh() }
            } label: {
                HStack(spacing: 5) {
                    if state.loading {
                        ProgressView().tint(.appAccent2).scaleEffect(0.7)
                    }
                    Text(state.loading ? "同步中" : "刷新")
                        .font(.system(size: 11, weight: .semibold))
                }
                .foregroundColor(.appAccent2)
                .padding(.horizontal, 12)
                .frame(height: 30)
                .background(Capsule().fill(Color.appAccent.opacity(0.14)))
                .overlay(Capsule().stroke(Color.appAccent.opacity(0.22), lineWidth: 1))
            }
            .buttonStyle(.plain)
            .disabled(state.loading)
        }
    }

    private var summary: some View {
        Text(state.message.isEmpty ? "手动刷新后查询签到活动" : state.message)
            .font(.system(size: 11.5))
            .foregroundColor(.appSub)
    }

    private var chips: some View {
        HStack(spacing: 8) {
            ForEach(SignFilter.allCases) { value in
                Button {
                    withAnimation(.easeInOut(duration: 0.15)) { filter = value }
                } label: {
                    Text(value.title)
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundColor(filter == value ? .white : .appSub)
                        .padding(.horizontal, 12)
                        .frame(height: 29)
                        .background(
                            Capsule().fill(
                                filter == value
                                    ? Color.appAccent.opacity(0.24)
                                    : Color.white.opacity(0.035)
                            )
                        )
                        .overlay(
                            Capsule().stroke(
                                filter == value
                                    ? Color.appAccent.opacity(0.45)
                                    : Color.white.opacity(0.07),
                                lineWidth: 1
                            )
                        )
                }
                .buttonStyle(.plain)
            }
            Spacer()
        }
    }

    @ViewBuilder
    private var list: some View {
        if !state.loggedIn {
            EmptyHintView(text: "请先登录 App 账号")
        } else if state.accounts.isEmpty {
            EmptyHintView(text: "还没有绑定学习通账号，到「我的」添加")
        } else if filtered.isEmpty {
            EmptyHintView(text: state.loading ? "正在同步签到状态…" : "没有符合条件的签到活动")
        } else {
            ForEach(filtered) { item in
                ActivityCardView(item: item) {
                    onSign(item)
                }
            }
        }
    }
}
