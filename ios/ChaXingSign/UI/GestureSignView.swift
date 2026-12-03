import SwiftUI

struct GestureSignView: View {
    @EnvironmentObject private var state: AppState
    @Environment(\.dismiss) private var dismiss
    let item: ActivityItem
    @State private var sequence: [Int] = []
    @State private var message = ""
    @State private var checking = false
    @State private var succeeded = false

    var body: some View {
        VStack(spacing: 14) {
            HStack {
                Button("关闭") { dismiss() }
                    .font(.system(size: 13))
                    .foregroundColor(.appSub)
                Spacer()
                Text("手势签到")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundColor(.appText)
                Spacer()
                Color.clear.frame(width: 34, height: 1)
            }

            VStack(spacing: 3) {
                Text(item.course.name)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.appText)
                Text(item.needLocation ? "手势 + 位置签到" : "手势签到")
                    .font(.system(size: 11))
                    .foregroundColor(.appSub)
            }

            GesturePad(sequence: $sequence)
                .aspectRatio(1, contentMode: .fit)
                .frame(maxWidth: 330)

            Text(sequence.isEmpty ? "—" : sequence.map { String($0) }.joined(separator: " → "))
                .font(.system(size: 16, weight: .bold))
                .foregroundColor(.appAccent2)

            Text(message.isEmpty ? (item.needLocation ? "一次校验即提交，会同时提交位置" : "一次校验即提交，失败次数过多会锁定") : message)
                .font(.system(size: 11))
                .foregroundColor(succeeded ? .appOK : .appSub)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 8)

            HStack(spacing: 10) {
                Button {
                    sequence = []
                    message = ""
                } label: {
                    Text("重画")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(.appSub)
                        .frame(maxWidth: .infinity)
                        .frame(height: 46)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(Color.white.opacity(0.06))
                        )
                }
                .buttonStyle(PressableButtonStyle())

                Button {
                    submit()
                } label: {
                    HStack {
                        if checking { ProgressView().tint(.white).scaleEffect(0.8) }
                        Text(checking ? "校验中…" : "提交签到")
                            .font(.system(size: 13, weight: .bold))
                    }
                    .foregroundColor(.white)
                    .frame(maxWidth: .infinity)
                    .frame(height: 46)
                    .background(
                        LinearGradient(
                            colors: [.appAccent, .appAccent2],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(PressableButtonStyle())
                .disabled(checking || sequence.count < 4 || succeeded)
                .opacity(checking || sequence.count < 4 || succeeded ? 0.55 : 1)
            }
        }
        .padding(20)
        .background(AuroraBackground())
    }

    private func submit() {
        guard !checking, sequence.count >= 4 else { return }
        checking = true
        message = "正在校验手势…"
        let code = sequence.map { String($0) }.joined()
        let cookie = item.pendingAccounts.first?.cookie ?? LocalStore.currentAccount?.cookie ?? ""

        Task {
            let check = await ChaoXingAPI.checkGesture(
                cookie: cookie,
                activeId: item.activity.id,
                signCode: code
            )
            guard check.ok else {
                checking = false
                message = check.message.isEmpty ? "手势与老师设置的不一致，请重画" : check.message
                return
            }
            message = "校验通过，正在提交…"
            let ok = await state.signGesture(item, signCode: code)
            checking = false
            if ok {
                succeeded = true
                message = "签到成功"
                Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 800_000_000)
                    dismiss()
                }
            } else {
                message = state.toast ?? "签到失败，请查看记录"
            }
        }
    }
}

struct GesturePad: View {
    @Binding var sequence: [Int]
    @State private var currentPoint: CGPoint?

    var body: some View {
        GeometryReader { geometry in
            let side = min(geometry.size.width, geometry.size.height)
            let points = grid(side: side)

            ZStack {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(Color.white.opacity(0.025))

                Path { path in
                    for (index, number) in sequence.enumerated() {
                        guard number >= 1 && number <= 9 else { continue }
                        let point = points[number - 1]
                        if index == 0 {
                            path.move(to: point)
                        } else {
                            path.addLine(to: point)
                        }
                    }
                    if let currentPoint, !sequence.isEmpty {
                        path.addLine(to: currentPoint)
                    }
                }
                .stroke(Color.appAccent.opacity(0.75), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))

                ForEach(1...9, id: \.self) { number in
                    Circle()
                        .fill(sequence.contains(number) ? Color.appAccent : Color.white.opacity(0.07))
                        .frame(width: sequence.contains(number) ? 26 : 20, height: sequence.contains(number) ? 26 : 20)
                        .overlay(
                            Circle().stroke(Color.white.opacity(0.12), lineWidth: 1)
                        )
                        .position(points[number - 1])
                }
            }
            .frame(width: side, height: side)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        currentPoint = value.location
                        if let number = hit(value.location, points: points), sequence.last != number {
                            sequence.append(number)
                        }
                    }
                    .onEnded { _ in
                        currentPoint = nil
                    }
            )
        }
    }

    private func grid(side: CGFloat) -> [CGPoint] {
        let inset = side * 0.17
        let step = (side - inset * 2) / 2
        return (0..<9).map { index in
            CGPoint(
                x: inset + CGFloat(index % 3) * step,
                y: inset + CGFloat(index / 3) * step
            )
        }
    }

    private func hit(_ point: CGPoint, points: [CGPoint]) -> Int? {
        for (index, center) in points.enumerated() {
            let dx = point.x - center.x
            let dy = point.y - center.y
            if sqrt(dx * dx + dy * dy) < 30 { return index + 1 }
        }
        return nil
    }
}
