import SwiftUI
import TipKit

struct PracticeView: View {
    @StateObject var model: PracticeModel
    let onFinishLibrary: () -> Void
    @Environment(\.locale) private var locale
    @Environment(\.dismiss) private var dismiss
    @Environment(\.practiceTipsAvailable) private var tipsAvailable
    private let firstMoveTip = FirstMoveTip()
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var textSize
    @AppStorage("training.haptics") private var haptics = true
    @State private var confirmation: Confirmation?
    @State private var showOutcome = true
    @State private var showGemini = false

    private enum Confirmation: String, Identifiable {
        case leave, restart
        var id: Self { self }
        var title: LocalizedStringKey { self == .leave ? "暫停這局練習？" : "重新開始這局？" }
    }

    var body: some View {
        ScrollViewReader { proxy in
            Page {
                if let result = model.result, showOutcome {
                    resultPanel(result).id("outcome")
                }
                header
                BoardView(position: model.boardPosition, orientation: model.orientation,
                          selection: model.reviewing == nil ? model.selection : nil,
                          targets: model.reviewing == nil ? Set(model.destinations.map(\.to)) : [],
                          lastMove: model.lastMove, hint: model.reviewing == nil ? model.hint?.move : nil,
                          onTap: { square in
                              withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.16)) { model.choose(square) }
                          }, onDrag: { model.drag(from: $0, to: $1) })
                    .frame(maxWidth: 480)
                    .frame(maxWidth: .infinity)
                    .layoutPriority(1)
                controls
                Button {
                    showGemini = true
                    if GeminiKey.read() != nil { model.requestHint() }
                } label: {
                    Label("用 Gemini 講解", systemImage: "sparkles")
                }
                .buttonStyle(ActionStyle(primary: false))
                .disabled(model.phase != .player || model.reviewing != nil)
                .accessibilityIdentifier("gemini.explain")
                if tipsAvailable, model.phase == .player, model.draft.moves.isEmpty {
                    TipView(firstMoveTip)
                        .accessibilityIdentifier("training.firstMoveTip")
                }
                if let hint = model.hint, model.reviewing == nil { hintPanel(hint) }
                if model.draft.moves.isEmpty {
                    Panel {
                        Label("本題要領", systemImage: "book").font(.headline)
                        Text(LocalizedStringKey(model.draft.setup.lesson.instruction))
                            .font(.subheadline).foregroundStyle(.secondary)
                    }
                } else {
                    MoveTimeline(positions: model.draft.positions, moves: model.draft.moves,
                                 reviewing: model.reviewing, onReview: model.review)
                }
            }
            .onChange(of: model.result) { _, result in
                guard result != nil else { return }
                showOutcome = true
                withAnimation(reduceMotion ? nil : .easeOut(duration: 0.18)) { proxy.scrollTo("outcome", anchor: .top) }
            }
        }
        .sheet(isPresented: $showGemini) {
            GeminiHintExplanation(model: model)
        }
        .navigationTitle("練習")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden()
        .toolbar(.hidden, for: .tabBar)
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Button {
                    if model.result != nil { dismiss() }
                    else { confirmation = .leave }
                } label: {
                    Label("離開", systemImage: "chevron.left")
                }
                .accessibilityIdentifier("training.leave")
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    if model.result != nil { model.restart() }
                    else { confirmation = .restart }
                } label: {
                    Label("重來", systemImage: "arrow.counterclockwise").labelStyle(.iconOnly)
                        .frame(minWidth: 44, minHeight: 44)
                }
                .accessibilityIdentifier("training.restart")
            }
        }
        .onAppear { if scenePhase == .active { model.resume() } }
        .onDisappear { model.pause() }
        .onChange(of: scenePhase) { _, next in
            if next == .active { model.resume() } else { model.pause() }
        }
        .task {
            while !Task.isCancelled {
                do { try await Task.sleep(for: .milliseconds(180)) } catch { break }
                model.tick()
            }
        }
        .onChange(of: model.draft.moves.count) { _, count in
            if tipsAvailable && count > 0 { firstMoveTip.invalidate(reason: .actionPerformed) }
        }
        .sensoryFeedback(.selection, trigger: model.draft.moves.count) { _, _ in haptics }
        .confirmationDialog(confirmation?.title ?? "", isPresented: Binding(
            get: { confirmation != nil }, set: { if !$0 { confirmation = nil } }
        ), titleVisibility: .visible, presenting: confirmation) { action in
            if action == .leave {
                Button("儲存並離開") { model.pause(); dismiss() }
            } else {
                Button("重新開始", role: .destructive) { model.restart() }
            }
            Button("取消", role: .cancel) {}
        } message: { action in
            Text(LocalizedStringKey(action == .leave ? "下次可從首頁繼續目前的棋局。" : "這局未完成的棋步和計時會重設。"))
        }
        .confirmationDialog("選擇升變棋子", isPresented: Binding(
            get: { !model.pendingPromotion.isEmpty }, set: { if !$0 { model.cancelPromotion() } }
        ), titleVisibility: .visible) {
            ForEach(Kind.promotions, id: \.self) { kind in
                Button("升變為\(locale.appText(kind.name))") { model.promote(kind) }
            }
            Button("取消", role: .cancel) { model.cancelPromotion() }
        }
    }

    private var header: some View {
        let setup = model.draft.setup
        return VStack(alignment: .leading, spacing: 9) {
            Text(LocalizedStringKey(setup.lesson.title)).font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
            Text(setup.lesson.objective(in: locale)).font(.subheadline).foregroundStyle(.secondary)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) { status; Spacer(minLength: 8); counters }
                VStack(alignment: .leading, spacing: 8) { status; counters }
            }
        }
    }

    private var status: some View {
        HStack(spacing: 7) {
            if model.phase == .thinking && model.reviewing == nil { ProgressView().controlSize(.mini) }
            else { Image(systemName: model.reviewing != nil ? "clock.arrow.circlepath" : "circle.fill").font(.caption) }
            Text(model.reviewing.map { locale.appFormat("回看 · %lld 半步", $0) } ?? model.status(in: locale))
                .font(.subheadline.weight(.semibold))
                .accessibilityIdentifier("training.status")
        }
        .foregroundStyle(Palette(dark: scheme == .dark).accent)
    }

    private var counters: some View {
        HStack(spacing: 11) {
            Text("\(model.playerMoves) 步").accessibilityIdentifier("training.playerMoves")
            Text("\(model.draft.hints) 提示")
            if model.draft.setup.timeLimit != nil {
                TimelineView(.periodic(from: .now, by: 0.25)) { _ in
                    Text(elapsedText(model.remaining ?? 0))
                        .accessibilityLabel("剩餘時間")
                        .accessibilityValue(elapsedText(model.remaining ?? 0))
                        .accessibilityIdentifier("training.time")
                }
            }
        }
        .font(.caption.monospacedDigit())
        .foregroundStyle(.secondary)
    }

    private var controls: some View {
        VStack(spacing: 8) {
            if model.reviewing != nil {
                Button("回到目前局面") { model.review(nil) }.buttonStyle(ActionStyle(primary: false))
            }
            if textSize.isAccessibilitySize {
                VStack(spacing: 8) { interactionButtons }
            } else {
                HStack(spacing: 8) { interactionButtons }
            }
        }
    }

    @ViewBuilder private var interactionButtons: some View {
        Button { model.requestHint() } label: {
            Label(LocalizedStringKey(model.hintBusy ? "分析中" : "提示"), systemImage: "lightbulb")
        }
        .buttonStyle(ActionStyle())
        .disabled(model.phase != .player || model.reviewing != nil || model.hintBusy || model.hint != nil)
        .accessibilityIdentifier("training.hint")
        Button { model.undo() } label: { Label("悔棋", systemImage: "arrow.uturn.backward") }
            .buttonStyle(ActionStyle(primary: false))
            .disabled(model.playerMoves == 0 || model.phase == .finished)
            .accessibilityIdentifier("training.undo")
        Button { model.flip() } label: { Label("翻轉", systemImage: "arrow.triangle.2.circlepath") }
            .buttonStyle(ActionStyle(primary: false))
            .accessibilityIdentifier("training.flip")
    }

    private func hintPanel(_ hint: Analysis) -> some View {
        Panel {
            Label(hint.basicMatePlies.map { locale.appFormat("基本局面最短將死 · %lld 半步", $0) } ?? locale.appText("建議走法"), systemImage: "lightbulb").font(.headline)
                .accessibilityIdentifier("training.hintText")
            Text(model.position.notation(for: hint.move)).font(.body.monospaced().bold())
            Text(LocalizedStringKey(hint.explanation)).font(.subheadline)
            if hint.basicMatePlies != nil {
                Text("基本局面距離不計和棋歷史。").font(.caption).foregroundStyle(.secondary)
            }
            Button("採用這步") { model.applyHint() }
                .buttonStyle(ActionStyle(primary: false))
                .accessibilityIdentifier("training.applyHint")
        }
    }

    private func resultPanel(_ result: GameResult) -> some View {
        Panel {
            Image(systemName: result.outcome.symbol)
                .font(.system(size: 31, weight: .medium))
                .foregroundStyle(Palette(dark: scheme == .dark).accent)
                .accessibilityHidden(true)
            Text(LocalizedStringKey(result.outcome.name)).font(.largeTitle.bold()).accessibilityIdentifier("training.result")
            Text(locale.resultText(result.detail)).foregroundStyle(.secondary)
            if textSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: 10) { resultMetrics }
            } else {
                HStack(alignment: .top, spacing: 15) { resultMetrics }
            }
            if let error = model.saveError {
                Text(locale.resultText(error)).foregroundStyle(.red)
                Button("重試儲存") { model.retrySave() }
            } else {
                Label("已儲存到練習紀錄", systemImage: "checkmark.circle")
                    .font(.caption).foregroundStyle(.secondary)
                    .accessibilityIdentifier("training.saved")
            }
            Button(LocalizedStringKey(nextLesson == nil ? "回題庫" : "下一題")) {
                if let nextLesson { model.restart(setup: PracticeSetup(lesson: nextLesson)) }
                else { onFinishLibrary(); dismiss() }
            }
            .buttonStyle(ActionStyle())
            .disabled(!model.hasSavedResult)
            Button("再試一次") { model.restart() }
                .buttonStyle(ActionStyle(primary: false))
                .disabled(!model.hasSavedResult)
            Button("查看最終棋盤與棋譜") { showOutcome = false }
                .font(.subheadline)
                .frame(minHeight: 44)
        }
    }

    @ViewBuilder private var resultMetrics: some View {
        metric("\(model.playerMoves)", "玩家步數")
        metric("\(model.draft.hints)", "提示")
        metric(elapsedText(Int(model.elapsed)), "耗時")
    }

    private func metric(_ value: String, _ caption: LocalizedStringKey) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value).font(.title2.monospacedDigit().bold())
            Text(caption).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var nextLesson: Lesson? {
        guard let lessons = model.draft.setup.lesson.course?.lessons,
              let index = lessons.firstIndex(where: { $0.id == model.draft.setup.lesson.id }),
              lessons.indices.contains(index + 1) else { return nil }
        return lessons[index + 1]
    }
}

struct MoveTimeline: View {
    let positions: [Position]
    let moves: [Move]
    let reviewing: Int?
    let onReview: (Int?) -> Void

    var body: some View {
        Panel {
            VStack(alignment: .leading, spacing: 4) {
                Text("棋譜").font(.headline)
                Text("長代數記法，點選棋步回看。").font(.caption).foregroundStyle(.secondary)
            }
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    stepButton(Text("起始"), ply: 0)
                    ForEach(moves.indices, id: \.self) { index in
                        stepButton(Text(verbatim: "\(index / 2 + 1)\(positions[index].turn == .white ? "." : "…") \(positions[index].notation(for: moves[index]))"),
                                   ply: index + 1)
                    }
                }
            }
            .scrollIndicators(.hidden)
            if reviewing != nil {
                Button("回到最新棋步") { onReview(nil) }.frame(minHeight: 44)
            }
        }
    }

    private func stepButton(_ name: Text, ply: Int) -> some View {
        Button { onReview(ply) } label: { name }
            .font(.subheadline.monospaced())
            .buttonStyle(.bordered)
            .tint(reviewing == ply ? .accentColor : .secondary)
            .frame(minHeight: 44)
            .accessibilityIdentifier("history.ply.\(ply)")
    }
}
