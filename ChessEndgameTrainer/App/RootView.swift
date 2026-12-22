import SwiftUI
import SwiftData

struct RootView: View {
    enum Tab: Hashable { case home, library, statistics, settings }
    @State private var tab = Tab.home
    @StateObject private var drafts: DraftStore
    @Environment(\.locale) private var locale
    @Environment(\.colorScheme) private var scheme
    @Environment(\.modelContext) private var context
    @AppStorage("training.orientation") private var orientation: Side = .white
    @Query(sort: \Attempt.finishedAt, order: .reverse) private var attempts: [Attempt]

    init(draftURL: URL) {
        _drafts = StateObject(wrappedValue: DraftStore(url: draftURL))
    }

    var body: some View {
        TabView(selection: $tab) {
            NavigationStack {
                HomeView(attempts: attempts, drafts: drafts) { tab = .library }
                    .navigationDestination(for: PracticeSetup.self, destination: start)
                    .navigationDestination(for: Course.self) { course in CourseView(course: course, attempts: attempts) }
                    .navigationDestination(for: Lesson.self) { lesson in LessonDetail(lesson: lesson) }
            }
            .tabItem { Label("訓練", systemImage: "house") }.tag(Tab.home)
            NavigationStack {
                LibraryView(attempts: attempts)
                    .navigationDestination(for: PracticeSetup.self, destination: start)
                    .navigationDestination(for: Course.self) { course in CourseView(course: course, attempts: attempts) }
                    .navigationDestination(for: Lesson.self) { lesson in LessonDetail(lesson: lesson) }
            }
            .tabItem { Label("題庫", systemImage: "square.grid.2x2") }.tag(Tab.library)
            NavigationStack {
                StatisticsView(attempts: attempts) { tab = .library }
            }
            .tabItem { Label("統計", systemImage: "chart.bar") }.tag(Tab.statistics)
            NavigationStack { SettingsView() }
                .tabItem { Label("設定", systemImage: "gearshape") }.tag(Tab.settings)
        }
        .environmentObject(drafts)
        .tint(Palette(dark: scheme == .dark).accent)
        .alert("未完成練習", isPresented: Binding(get: { drafts.error != nil }, set: { if !$0 { drafts.error = nil } })) {
            Button("好", role: .cancel) {}
        } message: { Text(locale.resultText(drafts.error ?? "")) }
    }

    private func start(_ setup: PracticeSetup) -> some View {
        PracticeDestination(setup: setup) { tab = .library }
    }
}

struct PracticeDestination: View {
    let setup: PracticeSetup
    let onFinishLibrary: () -> Void
    @Environment(\.locale) private var locale
    @EnvironmentObject private var drafts: DraftStore
    @Environment(\.modelContext) private var context
    @AppStorage("training.orientation") private var orientation: Side = .white
    @State private var confirmed = false

    var body: some View {
        if let position = setup.lesson.position {
            if drafts.current.map({ $0.setup != setup }) == true && !confirmed {
                Page {
                    SectionTitle(title: "有一局未完成的練習")
                    Text("開始「\(locale.appText(setup.lesson.title))」會替換上次的未完成棋局。已完成的成績仍會保留。")
                    Button("改練這一題") { confirmed = true }
                        .buttonStyle(ActionStyle())
                        .accessibilityIdentifier("training.replace")
                }
                .navigationTitle("更換練習")
                .navigationBarTitleDisplayMode(.inline)
            } else {
                let initial = drafts.current.flatMap { $0.setup == setup ? $0 : nil }
                    ?? DraftSession(setup: setup, position: position)
                PracticeView(model: PracticeModel(draft: initial, orientation: orientation,
                                                  repository: LocalAttempts(context: context), store: drafts),
                             onFinishLibrary: onFinishLibrary)
                    .onAppear { confirmed = true }
            }
        } else {
            ContentUnavailableView("無法讀取棋局", systemImage: "exclamationmark.triangle")
        }
    }
}
