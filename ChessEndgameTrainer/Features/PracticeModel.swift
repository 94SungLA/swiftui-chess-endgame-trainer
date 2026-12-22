import Foundation
import Combine

@MainActor
final class PracticeModel: ObservableObject {
    enum Phase { case player, thinking, finished }

    @Published private(set) var draft: DraftSession
    @Published private(set) var phase: Phase = .player
    @Published private(set) var selection: Square?
    @Published private(set) var destinations: [Move] = []
    @Published private(set) var hint: Analysis?
    @Published private(set) var hintBusy = false
    @Published private(set) var result: GameResult?
    @Published private(set) var pendingPromotion: [Move] = []
    @Published private(set) var orientation: Side
    @Published private(set) var reviewing: Int?
    @Published var saveError: String?

    private let engine: any EndgameEngine
    private let repository: any AttemptRepository
    private let store: DraftStore
    private var engineTask: Task<Void, Never>?
    private var hintTask: Task<Void, Never>?
    private var revision = 0
    private var askedRevision: Int?
    private var started: ContinuousClock.Instant?
    private var active = false

    init(draft: DraftSession, orientation: Side, engine: any EndgameEngine = Solver(),
         repository: any AttemptRepository, store: DraftStore) {
        self.draft = draft
        self.orientation = orientation
        self.engine = engine
        self.repository = repository
        self.store = store
    }

    var position: Position { draft.positions[draft.positions.count - 1] }
    var player: Side { draft.setup.lesson.player }
    var boardPosition: Position { reviewing.map { draft.positions[$0] } ?? position }
    var lastMove: Move? {
        let step = reviewing ?? draft.moves.count
        return step > 0 ? draft.moves[step - 1] : nil
    }
    var playerMoves: Int { draft.positions.dropLast().filter { $0.turn == player }.count }
    var elapsed: Double {
        guard let started else { return draft.seconds }
        let components = started.duration(to: .now).components
        return draft.seconds + Double(components.seconds) + Double(components.attoseconds) / 1e18
    }
    var remaining: Int? { draft.setup.timeLimit.map { max(0, Int(ceil(Double($0) - elapsed))) } }
    var hasSavedResult: Bool { phase == .finished && saveError == nil }
    func status(in locale: Locale) -> String {
        if let result { return locale.appText(result.outcome.name) }
        if !active { return locale.appText("練習暫停") }
        let side = locale.appText(position.turn.name)
        if phase == .thinking { return locale.appFormat("%@思考中", side) }
        let key = Rules.inCheck(position.turn, in: position) ? "%@遭到將軍" : "輪到%@"
        return locale.appFormat(key, side)
    }

    func resume() {
        guard phase != .finished, !active else { return }
        active = true
        started = .now
        if !evaluateEnd() {
            publishDraft()
            scheduleReply()
        }
    }

    func pause() {
        guard active else { return }
        tick()
        guard phase != .finished else { return }
        active = false
        freezeClock()
        invalidate()
        if phase != .finished { publishDraft() }
    }

    func tick() {
        if active, phase != .finished, remaining == 0 {
            finish(GameResult(outcome: .failed, detail: "挑戰時間已用完。"))
        }
    }

    func choose(_ square: Square) {
        guard active, phase == .player, reviewing == nil, pendingPromotion.isEmpty else { return }
        tick()
        guard phase == .player else { return }
        if position[square]?.side == player {
            selection = square
            destinations = Rules.legalMoves(position, from: square)
            return
        }
        let options = destinations.filter { $0.to == square }
        if options.count > 1 { pendingPromotion = options }
        else if let choice = options.first { apply(choice) }
    }

    func drag(from: Square, to: Square) {
        guard from != to, position[from]?.side == player, active, phase == .player, reviewing == nil else { return }
        selection = from
        destinations = Rules.legalMoves(position, from: from)
        choose(to)
    }

    func promote(_ kind: Kind) {
        if let move = pendingPromotion.first(where: { $0.promotion == kind }) { apply(move) }
        pendingPromotion = []
    }

    func cancelPromotion() { pendingPromotion = [] }

    func flip() { orientation = orientation.other }

    func review(_ ply: Int?) {
        guard ply.map(draft.positions.indices.contains) ?? true else { return }
        reviewing = ply
    }

    func requestHint() {
        guard active, phase == .player, reviewing == nil, hint == nil, !hintBusy, askedRevision != revision else { return }
        hintBusy = true
        let version = revision
        let id = draft.id
        let snapshot = draft.positions
        let user = player
        hintTask = Task { [weak self, engine] in
            guard let position = snapshot.last else { return }
            let value = await engine.recommend(position: position, history: snapshot, player: user)
            guard !Task.isCancelled, let self, self.revision == version, self.draft.id == id else { return }
            self.hintBusy = false
            self.hintTask = nil
            guard let value, Rules.legalMoves(self.position).contains(value.move) else { return }
            self.hint = value
            self.askedRevision = version
            self.draft.hints += 1
            self.publishDraft()
        }
    }

    func applyHint() {
        guard active, phase == .player, reviewing == nil, let hint else { return }
        tick()
        if phase == .player { apply(hint.move) }
    }

    func undo() {
        guard phase != .finished,
              let step = draft.positions.dropLast().lastIndex(where: { $0.turn == player }) else { return }
        invalidate()
        resetSelection()
        reviewing = nil
        draft.moves.removeSubrange(step...)
        draft.positions.removeSubrange((step + 1)...)
        publishDraft()
        if active { scheduleReply() }
    }

    func restart(setup: PracticeSetup? = nil) {
        let configuration = setup ?? draft.setup
        guard let first = configuration.lesson.position else { return }
        invalidate()
        resetSelection()
        reviewing = nil
        result = nil
        saveError = nil
        draft = DraftSession(setup: configuration, position: first)
        phase = .player
        active = false
        started = nil
        resume()
    }

    func retrySave() {
        guard let result else { return }
        do {
            try repository.record(draft, result: result, playerMoves: playerMoves)
            store.remove(id: draft.id)
            saveError = nil
        } catch {
            saveError = "成績儲存失敗。\n" + error.localizedDescription
        }
    }

    private func invalidate() {
        revision += 1
        engineTask?.cancel()
        engineTask = nil
        hintTask?.cancel()
        hintTask = nil
        hintBusy = false
    }

    private func resetSelection() {
        selection = nil
        destinations = []
        pendingPromotion = []
        hint = nil
    }

    private func publishDraft() {
        var snapshot = draft
        snapshot.seconds = elapsed
        store.save(snapshot)
    }

    private func freezeClock() {
        draft.seconds = elapsed
        started = nil
    }

    private func apply(_ move: Move) {
        guard phase != .finished, let next = position.applying(move) else { return }
        invalidate()
        resetSelection()
        draft.moves.append(move)
        draft.positions.append(next)
        if !evaluateEnd() {
            publishDraft()
            scheduleReply()
        }
    }

    private func evaluateEnd() -> Bool {
        let repetitions = draft.positions.filter { $0.identity == position.identity }.count
        switch Rules.result(position, occurrences: repetitions) {
        case .checkmate(let winner):
            let limit = draft.setup.targetMoves
            if winner != player {
                finish(GameResult(outcome: .failed, detail: "對手先完成將死。"))
            } else if let limit, playerMoves > limit {
                finish(GameResult(outcome: .failed, detail: "已將死對方，但超過題目的 \(limit) 步目標。"))
            } else {
                finish(GameResult(outcome: .success, detail: "\(winner.name)封住所有逃格，完成將死。"))
            }
        case .stalemate:
            finish(GameResult(outcome: .draw, detail: "行棋方沒有合法走法，也未被將軍，因此逼和。"))
        case .draw(let reason):
            finish(GameResult(outcome: .draw, detail: reason.rawValue))
        case .ongoing:
            if let limit = draft.setup.moveLimit, playerMoves >= limit {
                finish(GameResult(outcome: .failed, detail: "已用完 \(limit) 個玩家步數，尚未將死。"))
            } else if remaining == 0 {
                finish(GameResult(outcome: .failed, detail: "挑戰時間已用完。"))
            }
        }
        return phase == .finished
    }

    private func finish(_ result: GameResult) {
        guard phase != .finished else { return }
        freezeClock()
        invalidate()
        resetSelection()
        self.result = result
        phase = .finished
        active = false
        // Preserve the final position if writing the attempt fails or the process is interrupted.
        publishDraft()
        retrySave()
    }

    private func scheduleReply() {
        guard active, phase != .finished else { return }
        if position.turn == player {
            phase = .player
            return
        }
        guard engineTask == nil else { return }
        phase = .thinking
        let token = revision
        let id = draft.id
        let snapshot = draft.positions
        let user = player
        engineTask = Task { [weak self, engine] in
            guard let current = snapshot.last else { return }
            let response = await engine.recommend(position: current, history: snapshot, player: user)
            guard !Task.isCancelled, let self, self.active, self.revision == token,
                  self.draft.id == id, self.phase == .thinking else { return }
            self.tick()
            guard self.phase == .thinking else { return }
            self.engineTask = nil
            let legal = Rules.legalMoves(current)
            let chosen = response.map(\.move).flatMap { legal.contains($0) ? $0 : nil } ?? legal.first
            if let chosen { self.apply(chosen) }
        }
    }
}
