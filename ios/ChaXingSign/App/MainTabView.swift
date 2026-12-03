import SwiftUI

enum MainTab: String, CaseIterable, Identifiable {
    case home
    case sign
    case records
    case profile

    var id: String { rawValue }

    var title: String {
        switch self {
        case .home: return "首页"
        case .sign: return "签到"
        case .records: return "记录"
        case .profile: return "我的"
        }
    }

    var icon: String {
        switch self {
        case .home: return "house.fill"
        case .sign: return "checkmark.seal.fill"
        case .records: return "list.bullet.rectangle"
        case .profile: return "person.crop.circle"
        }
    }
}

struct MainTabView: View {
    @EnvironmentObject private var state: AppState
    @State private var selected: MainTab = .home
    @State private var scanning = false
    @State private var gestureItem: ActivityItem?
    @State private var signing = false

    var body: some View {
        ZStack {
            AuroraBackground()
            content
                .frame(maxWidth: 560)
                .frame(maxWidth: .infinity)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            tabBar
        }
        .overlay(alignment: .top) {
            if let toast = state.toast {
                ToastView(text: toast, error: state.toastIsError)
                    .padding(.top, 52)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .overlay {
            if signing {
                ZStack {
                    Color.black.opacity(0.28).ignoresSafeArea()
                    ProgressView("正在签到…")
                        .tint(.white)
                        .foregroundColor(.appText)
                        .padding(22)
                        .background(
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(Color.appSurface)
                        )
                }
            }
        }
        .fullScreenCover(isPresented: $scanning) {
            QRScannerView { code in
                scanning = false
                handleScan(code)
            }
            .environmentObject(state)
        }
        .sheet(item: $gestureItem) { item in
            GestureSignView(item: item)
                .environmentObject(state)
        }
    }

    @ViewBuilder
    private var content: some View {
        switch selected {
        case .home:
            HomeView(onSign: handleSign)
        case .sign:
            SignListView(onSign: handleSign, onScan: { scanning = true })
        case .records:
            RecordsView()
        case .profile:
            ProfileView()
        }
    }

    private var tabBar: some View {
        HStack(spacing: 4) {
            ForEach(MainTab.allCases) { tab in
                Button {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        selected = tab
                    }
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: tab.icon)
                            .font(.system(size: 19, weight: .semibold))
                        Text(tab.title)
                            .font(.system(size: 9.5, weight: .medium))
                    }
                    .foregroundColor(selected == tab ? .appAccent2 : .appDim)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: 560)
        .frame(maxWidth: .infinity)
        .padding(.top, 8)
        .padding(.horizontal, 10)
        .padding(.bottom, 4)
        .background(
            Color.appBG.opacity(0.96)
                .overlay(alignment: .top) {
                    Rectangle()
                        .fill(Color.white.opacity(0.05))
                        .frame(height: 1)
                }
        )
    }

    private func handleSign(_ item: ActivityItem) {
        switch item.activity.otherId {
        case "2":
            scanning = true
        case "3":
            gestureItem = item
        case "4":
            signing = true
            Task {
                guard let location = await state.resolveLocation() else {
                    signing = false
                    state.showToast("没拿到定位，请打开 GPS 或先设置签到位置", error: true)
                    return
                }
                await state.signLocation(item, location: location)
                signing = false
            }
        default:
            Task { await state.signNormal(item) }
        }
    }

    private func handleScan(_ code: String) {
        let parsed = QRCodeParser.parse(code)
        guard !parsed.id.isEmpty else {
            state.showToast("二维码里没有识别出活动 ID", error: true)
            return
        }
        Task {
            await state.signQRCodes(activeId: parsed.id, enc: parsed.enc)
        }
    }
}
