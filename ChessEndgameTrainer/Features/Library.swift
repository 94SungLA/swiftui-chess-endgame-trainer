import SwiftUI
import IdentifiedCollections

struct HomeView: View {
    let attempts: [Attempt]
    @ObservedObject var drafts: DraftStore
    let showLibrary: () -> Void
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var textSize
    @Environment(\.colorScheme) private var scheme

    private var completed: Set<String> { Set(attempts.filter { $0.outcome == .success }.compactMap(\.lessonID)) }

    var body: some View {
        Page {
            VStack(alignment: .leading, spacing: 7) {
                Label("殘局研究室", systemImage: "checkerboard.rectangle")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Palette(dark: scheme == .dark).accent)
                Text("開始練習").font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
                Text("用幾分鐘練習把優勢變成將死。")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            if let setup = drafts.current?.setup ?? Course.rook.lessons.first.map({ PracticeSetup(lesson: $0) }),
               let preview = drafts.current?.positions.last ?? setup.lesson.position {
                Panel {
                    if textSize.isAccessibilitySize {
                        VStack(alignment: .leading, spacing: 12) {
                            resumeDetails(setup)
                            BoardView(position: preview, coordinates: false)
                                .frame(width: 108)
                                .frame(maxWidth: .infinity)
                        }
                    } else {
                        HStack(alignment: .top, spacing: 15) {
                            BoardView(position: preview, coordinates: false).frame(width: 100)
                            resumeDetails(setup)
                            Spacer(minLength: 0)
                        }
                    }
                    NavigationLink(value: setup) {
                        Label(LocalizedStringKey(drafts.current == nil ? "開始第一題" : "繼續練習"),
                              systemImage: "play.fill")
                    }
                    .buttonStyle(ActionStyle())
                    .accessibilityIdentifier("home.start")
                }
            }
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    SectionTitle(title: "學習路線")
                    Spacer()
                    Button("瀏覽題庫", action: showLibrary).font(.subheadline.weight(.semibold))
                        .frame(minHeight: 44)
                }
                ForEach([Course.rook, .queen]) { course in
                    NavigationLink(value: course) { CourseRow(course: course, completed: completed) }
                        .buttonStyle(.plain)
                }
            }
            VStack(alignment: .leading, spacing: 12) {
                SectionTitle(title: "最近練習")
                if attempts.isEmpty {
                    Text("完成第一個練習後，會在這裡看到紀錄。")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(Array(attempts.prefix(3))) { attempt in
                        NavigationLink { AttemptDetail(attempt: attempt) } label: { AttemptRow(attempt: attempt) }
                            .buttonStyle(.plain)
                    }
                }
            }
        }
        .navigationBarTitleDisplayMode(.inline)
    }
    private func resumeDetails(_ setup: PracticeSetup) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(LocalizedStringKey(drafts.current == nil ? "入門練習" : "未完成練習"))
                .font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            Text(LocalizedStringKey(setup.lesson.title)).font(.title3.bold())
            Text(setup.lesson.objective(in: locale)).font(.footnote).foregroundStyle(.secondary)
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

struct LibraryView: View {
    let attempts: [Attempt]
    private var completed: Set<String> { Set(attempts.filter { $0.outcome == .success }.compactMap(\.lessonID)) }

    var body: some View {
        Page {
            Text("訓練題庫").font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
            ForEach(Course.allCases) { course in
                NavigationLink(value: course) { CourseRow(course: course, completed: completed) }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("course.\(course.rawValue)")
            }
            NavigationLink { CustomPositionView() } label: {
                Label("自訂棋局與 FEN", systemImage: "slider.horizontal.3")
            }
            .buttonStyle(ActionStyle(primary: false))
            .accessibilityIdentifier("library.custom")
        }
        .navigationBarTitleDisplayMode(.inline)
    }
}

private struct CourseRow: View {
    let course: Course
    let completed: Set<String>

    var body: some View {
        Panel {
            HStack(spacing: 13) {
                if let position = course.lessons.first?.position {
                    BoardView(position: position, coordinates: false).frame(width: 59)
                }
                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 7) {
                        Text(LocalizedStringKey(course.title)).font(.headline)
                        Text(course.abbreviation).font(.caption.monospaced().weight(.semibold)).foregroundStyle(.secondary)
                    }
                    Text(LocalizedStringKey(course.focus)).font(.footnote).foregroundStyle(.secondary)
                    Text("\(course.lessons.filter { completed.contains($0.id) }.count) / \(course.lessons.count) 題完成")
                        .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}

struct CourseView: View {
    let course: Course
    let attempts: [Attempt]
    @Environment(\.locale) private var locale
    private var lessons: IdentifiedArrayOf<Lesson> {
        IdentifiedArray(uniqueElements: course.lessons)
    }

    var body: some View {
        Page {
            VStack(alignment: .leading, spacing: 8) {
                Text(course.abbreviation).font(.subheadline.monospaced().weight(.semibold)).foregroundStyle(.secondary)
                Text(LocalizedStringKey(course.title)).font(.largeTitle.bold())
            }
            Panel {
                Text("收束要領").font(.headline)
                ForEach(course.tips, id: \.self) { tip in
                    Label(LocalizedStringKey(tip), systemImage: "circle.fill").font(.subheadline)
                }
            }
            VStack(spacing: 12) {
                ForEach(lessons) { lesson in
                    NavigationLink(value: lesson) {
                        Panel {
                            HStack(spacing: 13) {
                                if let position = lesson.position {
                                    BoardView(position: position, coordinates: false).frame(width: 62)
                                }
                                VStack(alignment: .leading, spacing: 5) {
                                    Text(LocalizedStringKey(lesson.title)).font(.headline)
                                    Text(lesson.verifiedLimit.map {
                                        locale.appFormat("%@ · %lld 步目標", locale.appText(lesson.difficulty), $0)
                                    } ?? locale.appFormat("%@ · 實戰收束", locale.appText(lesson.difficulty)))
                                        .font(.caption).foregroundStyle(.secondary)
                                }
                                Spacer(minLength: 0)
                                if attempts.contains(where: { $0.lessonID == lesson.id && $0.outcome == .success }) {
                                    Image(systemName: "checkmark.circle").accessibilityLabel("已完成")
                                } else {
                                    Image(systemName: "chevron.right").font(.caption.bold()).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("lesson.\(lesson.id)")
                }
            }
        }
        .navigationTitle(LocalizedStringKey(course.title))
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct LessonDetail: View {
    let lesson: Lesson
    @Environment(\.locale) private var locale
    @State private var mode = PracticeMode.practice
    @State private var seconds = 60

    var body: some View {
        Page {
            VStack(alignment: .leading, spacing: 7) {
                Text(LocalizedStringKey(lesson.title)).font(.largeTitle.bold())
                Text(lesson.objective(in: locale)).foregroundStyle(.secondary)
            }
            if let position = lesson.position {
                BoardView(position: position).frame(maxWidth: 320).frame(maxWidth: .infinity)
            }
            Panel {
                Text("本題要領").font(.headline)
                Text(LocalizedStringKey(lesson.instruction)).foregroundStyle(.secondary)
            }
            Panel {
                Picker("練習模式", selection: $mode) {
                    Text("自由練習").tag(PracticeMode.practice)
                    if lesson.verifiedLimit != nil { Text("限步").tag(PracticeMode.moves) }
                    Text("限時").tag(PracticeMode.timed)
                    if lesson.verifiedLimit != nil { Text("限步＋限時").tag(PracticeMode.both) }
                }
                .accessibilityIdentifier("lesson.mode")
                if mode == .timed || mode == .both {
                    Picker("倒數時間", selection: $seconds) {
                        ForEach([30, 60, 120], id: \.self) { time in Text("\(time) 秒").tag(time) }
                    }
                    Text("切到其他 App 時會停表。選自由練習可關閉倒數。")
                        .font(.footnote).foregroundStyle(.secondary)
                }
                if mode == .moves || mode == .both, let limit = lesson.verifiedLimit {
                    Text("需在自己的 \(limit) 步內將死。")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            NavigationLink(value: PracticeSetup(lesson: lesson, mode: mode, seconds: mode == .timed || mode == .both ? seconds : nil)) {
                Label("開始練習", systemImage: "play.fill")
            }
            .buttonStyle(ActionStyle())
            .accessibilityIdentifier("lesson.start")
        }
        .navigationTitle("題目")
        .navigationBarTitleDisplayMode(.inline)
    }
}
