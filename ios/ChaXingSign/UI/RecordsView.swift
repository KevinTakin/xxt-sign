import SwiftUI

struct RecordsView: View {
    @EnvironmentObject private var state: AppState

    private var groups: [(String, [SignRecord])] {
        var order: [String] = []
        var map: [String: [SignRecord]] = [:]
        for record in state.records {
            let key = Fmt.dayText(record.at)
            if map[key] == nil { order.append(key) }
            map[key, default: []].append(record)
        }
        return order.map { ($0, map[$0] ?? []) }
    }

    private var cloudText: String {
        if state.token.isEmpty { return "仅本地" }
        if state.cloudFailed { return "云端连接失败" }
        return "云端 \(state.cloudCount) 条"
    }

    var body: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("记录")
                        .font(.system(size: 26, weight: .bold))
                        .foregroundColor(.appText)
                    Spacer()
                    Button {
                        Task { await state.loadCloudRecords() }
                    } label: {
                        Text(cloudText)
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundColor(state.cloudFailed ? .appFail : .appAccent2)
                            .padding(.horizontal, 12)
                            .frame(height: 30)
                            .background(
                                Capsule().fill(
                                    (state.cloudFailed ? Color.appFail : Color.appAccent).opacity(0.14)
                                )
                            )
                            .overlay(
                                Capsule().stroke(
                                    (state.cloudFailed ? Color.appFail : Color.appAccent).opacity(0.24),
                                    lineWidth: 1
                                )
                            )
                    }
                    .buttonStyle(.plain)
                }

                Text("本机 + 云端记录 · 下拉或点右上角同步")
                    .font(.system(size: 11.5))
                    .foregroundColor(.appSub)

                if state.records.isEmpty {
                    EmptyHintView(text: "还没有签到记录\n签到成功后会自动出现在这里")
                } else {
                    ForEach(groups.indices, id: \.self) { index in
                        let group = groups[index]
                        HStack {
                            Text("\(group.0) · \(group.1.count) 条")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(.appSub)
                            Spacer()
                        }
                        .padding(.top, 6)

                        ForEach(group.1) { record in
                            recordRow(record)
                        }
                    }
                }

                Spacer(minLength: 20)
            }
            .padding(.horizontal, 20)
            .padding(.top, 14)
        }
        .task {
            await state.loadCloudRecords()
        }
    }

    private func recordRow(_ record: SignRecord) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Circle()
                .fill(record.ok ? Color.appOK : Color.appFail)
                .frame(width: 8, height: 8)
                .shadow(color: (record.ok ? Color.appOK : Color.appFail).opacity(0.6), radius: 6)
                .padding(.top, 5)

            VStack(alignment: .leading, spacing: 3) {
                Text("\(record.course) · \(record.type)")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(.appText)
                    .lineLimit(1)

                Text(subText(record))
                    .font(.system(size: 10.5))
                    .foregroundColor(.appSub)
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            Text(record.ok ? "成功" : "失败")
                .font(.system(size: 10.5, weight: .bold))
                .foregroundColor(record.ok ? .appOK : .appFail)
                .padding(.top, 2)
        }
        .padding(.horizontal, 13)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.white.opacity(0.025))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.white.opacity(0.05), lineWidth: 1)
        )
    }

    private func subText(_ record: SignRecord) -> String {
        var parts: [String] = []
        if !record.accountName.isEmpty { parts.append(record.accountName) }
        if record.at > 0 {
            parts.append(Fmt.time.string(from: Date(timeIntervalSince1970: Double(record.at) / 1000)))
        }
        if !record.ok && !record.message.isEmpty {
            parts.append(String(record.message.prefix(40)))
        }
        return parts.joined(separator: " · ")
    }
}
