import SwiftUI

struct HomeView: View {
    @EnvironmentObject private var state: AppState
    let onSign: (ActivityItem) -> Void

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                header

                HStack(spacing: 9) {
                    StatCard(
                        value: "\(state.items.filter { $0.pending }.count)",
                        label: "待签到",
                        color: .appAccent2
                    )
                    StatCard(
                        value: "\(state.items.filter { $0.state == .done }.count)",
                        label: "已完成",
                        color: .appOK
                    )
                    StatCard(
                        value: "\(state.courses.count)",
                        label: "课程"
                    )
                }

                SectionHeader(title: "待签到", hint: "手动刷新后更新")

                let pending = state.items.filter { $0.pending }
                if pending.isEmpty {
                    EmptyHintView(text: "暂无待签到，到「签到」页点刷新查询")
                } else {
                    ForEach(Array(pending.prefix(3))) { item in
                        ActivityCardView(item: item) {
                            onSign(item)
                        }
                    }
                }

                SectionHeader(title: "最近课程", hint: "\(state.courses.count) 门")

                if state.courses.isEmpty {
                    EmptyHintView(text: "还没有课程，到「签到」页点刷新同步")
                } else {
                    ForEach(Array(state.courses.prefix(6))) { course in
                        courseRow(course)
                    }
                }

                Spacer(minLength: 12)
            }
            .padding(.horizontal, 20)
            .padding(.top, 14)
        }
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                Text(greeting)
                    .font(.system(size: 26, weight: .bold))
                    .foregroundColor(.appText)
                Text(dateText)
                    .font(.system(size: 12))
                    .foregroundColor(.appSub)
            }
            Spacer()
            Text(String(state.appUser.prefix(1)).uppercased())
                .font(.system(size: 18, weight: .bold))
                .foregroundColor(.white)
                .frame(width: 44, height: 44)
                .background(
                    LinearGradient(
                        colors: [.appAccent, .appAccent2],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )
                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                .shadow(color: Color.appAccent.opacity(0.35), radius: 16, x: 0, y: 8)
        }
    }

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: Date())
        switch hour {
        case 5...10: return "早上好"
        case 11...13: return "中午好"
        case 14...18: return "下午好"
        default: return "晚上好"
        }
    }

    private var dateText: String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "M月d日 EEEE"
        return formatter.string(from: Date())
    }

    private func courseRow(_ course: CxCourse) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 3) {
                Text(course.name)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.appText)
                    .lineLimit(1)
                Text(course.teacher.isEmpty ? "点击签到页查看" : course.teacher)
                    .font(.system(size: 11))
                    .foregroundColor(.appSub)
            }
            Spacer()
            Text("查看")
                .font(.system(size: 11))
                .foregroundColor(.appAccent2)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .fill(Color.white.opacity(0.025))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .stroke(Color.white.opacity(0.05), lineWidth: 1)
        )
    }
}
