import SwiftUI

extension Color {
    init(hex: String) {
        var value = hex.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.hasPrefix("#") { value.removeFirst() }
        var number: UInt64 = 0
        Scanner(string: value).scanHexInt64(&number)
        let red = Double((number >> 16) & 0xFF) / 255.0
        let green = Double((number >> 8) & 0xFF) / 255.0
        let blue = Double(number & 0xFF) / 255.0
        self.init(red: red, green: green, blue: blue)
    }

    static let appBG = Color(hex: "07080C")
    static let appSurface = Color(hex: "12141B")
    static let appAccent = Color(hex: "6E6BFF")
    static let appAccent2 = Color(hex: "9D7BFF")
    static let appOK = Color(hex: "3DDC97")
    static let appFail = Color(hex: "FF6B81")
    static let appText = Color(hex: "EEF0F6")
    static let appSub = Color(hex: "9AA2B4")
    static let appDim = Color(hex: "6B7288")
    static let appLine = Color.white.opacity(0.08)
}

enum Fmt {
    static let start: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "M月d日 HH:mm"
        return formatter
    }()

    static let time: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "HH:mm"
        return formatter
    }()

    static let day: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "yyyyMMdd"
        return formatter
    }()

    static let dayLabel: DateFormatter = {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "M月d日"
        return formatter
    }()

    static func dayText(_ timestamp: Int64) -> String {
        guard timestamp > 0 else { return "时间未知" }
        let date = Date(timeIntervalSince1970: Double(timestamp) / 1000)
        let key = day.string(from: date)
        let today = day.string(from: Date())
        let yesterday = day.string(from: Date(timeIntervalSinceNow: -86400))
        if key == today { return "今天" }
        if key == yesterday { return "昨天" }
        return dayLabel.string(from: date)
    }
}

struct AuroraBackground: View {
    @State private var animate = false

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                Color.appBG
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [Color.appAccent.opacity(0.34), Color.clear],
                            center: .center,
                            startRadius: 0,
                            endRadius: 260
                        )
                    )
                    .frame(width: 540, height: 540)
                    .blur(radius: 46)
                    .offset(x: animate ? -120 : -170, y: animate ? -280 : -330)
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [Color.appAccent2.opacity(0.22), Color.clear],
                            center: .center,
                            startRadius: 0,
                            endRadius: 240
                        )
                    )
                    .frame(width: 500, height: 500)
                    .blur(radius: 52)
                    .offset(x: animate ? 160 : 110, y: animate ? -230 : -180)
                Circle()
                    .fill(
                        RadialGradient(
                            colors: [Color.appOK.opacity(0.10), Color.clear],
                            center: .center,
                            startRadius: 0,
                            endRadius: 220
                        )
                    )
                    .frame(width: 460, height: 460)
                    .blur(radius: 60)
                    .offset(x: animate ? 70 : 20, y: animate ? -120 : -80)
            }
            .frame(width: geometry.size.width, height: geometry.size.height)
            .clipped()
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .onAppear {
            withAnimation(.easeInOut(duration: 9).repeatForever(autoreverses: true)) {
                animate = true
            }
        }
    }
}

struct CardBackground: ViewModifier {
    var glow: Bool = false

    func body(content: Content) -> some View {
        content
            .padding(16)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(glow ? 0.075 : 0.05),
                                Color.white.opacity(0.018),
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .stroke(
                        glow ? Color.appAccent.opacity(0.45) : Color.white.opacity(0.08),
                        lineWidth: 1
                    )
            )
            .shadow(color: glow ? Color.appAccent.opacity(0.18) : Color.clear, radius: 24, x: 0, y: 14)
    }
}

extension View {
    func cardStyle(glow: Bool = false) -> some View {
        modifier(CardBackground(glow: glow))
    }
}

struct PressableButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.975 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct SectionHeader: View {
    let title: String
    var hint: String = ""

    var body: some View {
        HStack {
            Text(title)
                .font(.system(size: 14, weight: .bold))
                .foregroundColor(.appText)
            Spacer()
            if !hint.isEmpty {
                Text(hint)
                    .font(.system(size: 10.5))
                    .foregroundColor(.appDim)
            }
        }
    }
}

struct StatCard: View {
    let value: String
    let label: String
    var color: Color = .appText

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(value)
                .font(.system(size: 22, weight: .bold))
                .foregroundColor(color)
            Text(label)
                .font(.system(size: 10.5))
                .foregroundColor(.appDim)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 13)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.white.opacity(0.04))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.white.opacity(0.05), lineWidth: 1)
        )
    }
}

struct CountdownRing: View {
    let endAt: Int64
    @State private var now = Date()
    private let timer = Timer.publish(every: 30, on: .main, in: .common).autoconnect()

    var body: some View {
        let remain = max(0, Double(endAt) / 1000 - now.timeIntervalSince1970)
        let minutes = Int(ceil(remain / 60))
        let progress = min(1, remain / 1800)

        ZStack {
            Circle()
                .stroke(Color.white.opacity(0.08), lineWidth: 4)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(
                    AngularGradient(
                        colors: [.appAccent, .appAccent2],
                        center: .center
                    ),
                    style: StrokeStyle(lineWidth: 4, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
            Text("\(minutes)'")
                .font(.system(size: 10, weight: .bold))
                .foregroundColor(.appAccent2)
        }
        .frame(width: 46, height: 46)
        .onReceive(timer) { now = $0 }
    }
}

struct ActivityCardView: View {
    let item: ActivityItem
    let onSign: () -> Void

    private var subtitle: String {
        var parts = [item.typeName]
        if item.activity.startAt > 0 {
            parts.append(Fmt.start.string(from: Date(timeIntervalSince1970: Double(item.activity.startAt) / 1000)))
        }
        if !item.activity.left.isEmpty { parts.append(item.activity.left) }
        return parts.joined(separator: " · ")
    }

    private var accountLine: String {
        var parts: [String] = []
        let pending = item.states.filter { $0.state == .pending }.map { $0.account.label }
        let done = item.states.filter { $0.state == .done }.map { $0.account.label }
        if !pending.isEmpty { parts.append("待签：" + pending.joined(separator: "、")) }
        if !done.isEmpty { parts.append("已完成：" + done.joined(separator: "、")) }
        return parts.joined(separator: "    ")
    }

    private var actionLabel: String {
        switch item.activity.otherId {
        case "2": return item.needLocation ? "扫码签到（含位置）" : "扫码签到"
        case "3": return item.needLocation ? "画手势签到（含位置）" : "画手势签到"
        case "4": return "位置签到"
        default: return "立即签到"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.course.name)
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(item.state == .done ? .appSub : .appText)
                        .lineLimit(1)
                    Text(subtitle)
                        .font(.system(size: 11))
                        .foregroundColor(.appSub)
                        .lineLimit(1)
                }
                Spacer(minLength: 6)
                if item.pending && item.activity.endAt > 0 {
                    CountdownRing(endAt: item.activity.endAt)
                } else {
                    badge
                }
            }

            if !accountLine.isEmpty {
                Text(accountLine)
                    .font(.system(size: 10.5))
                    .foregroundColor(.appSub)
                    .lineLimit(2)
            }

            if item.pending {
                Button(action: onSign) {
                    Text(actionLabel)
                        .font(.system(size: 13, weight: .bold))
                        .foregroundColor(.white)
                        .frame(maxWidth: .infinity)
                        .frame(height: 42)
                        .background(
                            LinearGradient(
                                colors: [.appAccent, .appAccent2],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
                }
                .buttonStyle(PressableButtonStyle())
                .padding(.top, 2)
            }
        }
        .cardStyle(glow: item.pending)
        .opacity(item.state == .done ? 0.55 : 1)
    }

    private var badge: some View {
        Text(item.state == .done ? "已完成" : "已过期")
            .font(.system(size: 10, weight: .semibold))
            .foregroundColor(item.state == .done ? .appOK : .appFail)
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(
                Capsule().fill(
                    (item.state == .done ? Color.appOK : Color.appFail).opacity(0.12)
                )
            )
            .overlay(
                Capsule().stroke(
                    (item.state == .done ? Color.appOK : Color.appFail).opacity(0.2),
                    lineWidth: 1
                )
            )
    }
}

struct ToastView: View {
    let text: String
    let error: Bool

    var body: some View {
        Text(text)
            .font(.system(size: 12.5, weight: .medium))
            .foregroundColor(.appText)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 16)
            .padding(.vertical, 11)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.appSurface.opacity(0.96))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(error ? Color.appFail.opacity(0.4) : Color.appAccent.opacity(0.35), lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.4), radius: 20, x: 0, y: 10)
            .padding(.horizontal, 30)
    }
}

struct EmptyHintView: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 12))
            .foregroundColor(.appDim)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 14)
    }
}
