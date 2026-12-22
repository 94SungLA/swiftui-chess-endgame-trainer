import SwiftUI
import SwiftData
import Charts

struct StatisticsView: View {
    let attempts: [Attempt]
    let showLibrary: () -> Void
    @State private var course: Course?

    private var records: [Attempt] { attempts.filter { course == nil || $0.course == course?.rawValue } }
    private var wins: [Attempt] { records.filter { $0.outcome == .success } }
    private var rate: String {
        records.isEmpty ? "—" : (Double(wins.count) / Double(records.count)).formatted(.percent.precision(.fractionLength(0)))
    }

    private struct DayCount: Identifiable {
        let id: Date
        let count: Int
    }

    private var days: [DayCount] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: .now)
        return (-6...0).compactMap { offset in
            calendar.date(byAdding: .day, value: offset, to: today).map { date in
                DayCount(id: date, count: records.filter { calendar.isDate($0.finishedAt, inSameDayAs: date) }.count)
            }
        }
    }

    var body: some View {
        Page {
            HStack {
                Text("練習統計").font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
            }
            Picker("篩選課程", selection: $course) {
                Text("所有課程").tag(nil as Course?)
                ForEach(Course.allCases) { Text($0.title).tag(Optional($0)) }
            }
            .accessibilityIdentifier("stats.filter")
            Panel {
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: 13) { overview }
                    VStack(alignment: .leading, spacing: 9) { overview }
                }
                Text(wins.isEmpty ? "成功局平均步數 —" :
                        "成功局平均步數 " + (Double(wins.reduce(0) { $0 + $1.playerMoves }) / Double(wins.count))
                            .formatted(.number.precision(.fractionLength(1))))
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            Panel {
                SectionTitle(title: "近 7 日練習")
                let maxCount = max(1, days.map(\.count).max() ?? 1)
                Chart(days) { day in
                    BarMark(x: .value("日期", day.id, unit: .day), y: .value("次數", day.count))
                        .foregroundStyle(Color.accentColor)
                        .cornerRadius(3)
                        .accessibilityLabel(day.id.formatted(.dateTime.month().day()))
                        .accessibilityValue("\(day.count) 次")
                }
                .chartYScale(domain: 0...maxCount)
                .chartYAxis { AxisMarks(values: .automatic(desiredCount: 3)) }
                .chartXAxis {
                    AxisMarks(values: .stride(by: .day)) {
                        AxisValueLabel(format: .dateTime.day())
                    }
                }
                .frame(height: 138)
                .accessibilityIdentifier("stats.chart")
            }
            if records.isEmpty {
                Text("目前沒有符合的練習紀錄。").foregroundStyle(.secondary)
                Button("到題庫開始練習", action: showLibrary).buttonStyle(ActionStyle(primary: false))
            } else {
                Panel {
                    SectionTitle(title: "課程進度")
                    ForEach(course.map { [$0] } ?? Course.allCases) { item in
                        let ids = Set(wins.filter { $0.course == item.rawValue }.compactMap(\.lessonID))
                        HStack {
                            Text(item.title).font(.subheadline)
                            Spacer()
                            Text("\(ids.count) / \(item.lessons.count) 題").font(.caption.monospacedDigit())
                        }
                    }
                    if let course {
                        Divider()
                        ForEach(course.lessons) { lesson in
                            let all = records.filter { $0.lessonID == lesson.id }
                            let victory = all.filter { $0.outcome == .success }
                            VStack(alignment: .leading, spacing: 4) {
                                Text(lesson.title).font(.subheadline.weight(.medium))
                                Text(all.isEmpty ? "尚未練習" : "成功率 " + (Double(victory.count) / Double(all.count))
                                    .formatted(.percent.precision(.fractionLength(0))) + " · \(victory.count) / \(all.count) 次 · 最佳 " +
                                     (victory.map(\.playerMoves).min().map { "\($0) 步" } ?? "—"))
                                    .font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                SectionTitle(title: "歷史紀錄")
                ForEach(records) { attempt in
                    NavigationLink { AttemptDetail(attempt: attempt) } label: { AttemptRow(attempt: attempt) }
                        .buttonStyle(.plain)
                }
            }
        }
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder private var overview: some View {
        metric(rate, "成功率")
        metric("\(records.count)", "已完成")
        metric(wins.map(\.playerMoves).min().map(String.init) ?? "—", "最佳步數")
    }

    private func metric(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(value).font(.title.monospacedDigit().bold())
            Text(label).font(.caption).foregroundStyle(.secondary)
        }
        .fixedSize(horizontal: true, vertical: false)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

struct AttemptRow: View {
    let attempt: Attempt
    var body: some View {
        Panel {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: attempt.outcome.symbol).foregroundStyle(Color.accentColor)
                VStack(alignment: .leading, spacing: 5) {
                    Text(attempt.title).font(.headline)
                    Text("\(attempt.outcome.name) · \(attempt.playerMoves) 步 · \(attempt.hintCount) 提示")
                        .font(.caption).foregroundStyle(.secondary)
                    Text(attempt.finishedAt, format: .dateTime.month().day().hour().minute())
                        .font(.caption2).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("attempt.row")
    }
}

struct AttemptDetail: View {
    let attempt: Attempt
    @State private var reviewing: Int?
    private var positions: [Position] {
        guard let start = try? FEN.parse(attempt.initialFEN) else { return [] }
        var history = [start]
        var position = start
        for move in attempt.moves {
            guard let next = position.applying(move) else { break }
            history.append(next)
            position = next
        }
        return history
    }

    var body: some View {
        Page {
            Text(attempt.title).font(.largeTitle.bold())
            Panel {
                Label(attempt.outcome.name, systemImage: attempt.outcome.symbol).font(.title3.bold())
                Text(attempt.detail).foregroundStyle(.secondary)
                Text("\(attempt.mode) · \(attempt.playerMoves) 步 · \(attempt.hintCount) 提示 · " + elapsedText(attempt.elapsedSeconds))
            }
            let history = positions
            if let final = history.last {
                let ply = reviewing ?? (history.count - 1)
                BoardView(position: history.indices.contains(ply) ? history[ply] : final)
                    .frame(maxWidth: 440).frame(maxWidth: .infinity)
                MoveTimeline(positions: history, moves: Array(attempt.moves.prefix(history.count - 1)),
                             reviewing: reviewing) { reviewing = $0 }
            }
        }
        .navigationTitle("紀錄詳情")
        .navigationBarTitleDisplayMode(.inline)
    }
}
