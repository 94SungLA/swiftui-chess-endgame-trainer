import Foundation
import SwiftData
import XCTest
@testable import ChessEndgameTrainer

@MainActor
final class SessionTests: XCTestCase {
    func testUndoWhileAIThinksAndIgnoreLateReply() async throws {
        let lesson = Course.rook.lessons[1]
        let start = try XCTUnwrap(lesson.position)
        let delayed = DelayedEngine()
        let repo = MemoryAttempts()
        let store = makeStore()
        let model = PracticeModel(draft: DraftSession(setup: PracticeSetup(lesson: lesson), position: start),
                                  orientation: .white, engine: delayed, repository: repo, store: store)
        model.resume()
        let first = try XCTUnwrap(Solver().analyze(start, history: [start], player: .white)?.move)
        model.choose(first.from)
        model.choose(first.to)
        XCTAssertEqual(model.phase, .thinking)
        XCTAssertEqual(model.playerMoves, 1)
        try await Task.sleep(for: .milliseconds(60))
        model.undo()
        XCTAssertEqual(model.position, start)
        try await Task.sleep(for: .milliseconds(250))
        XCTAssertEqual(model.draft.moves.count, 0)
        XCTAssertEqual(model.phase, .player)
        XCTAssertTrue(repo.records.isEmpty)
    }

    func testUndoAfterAIAndResumeDraft() async throws {
        let lesson = Course.rook.lessons[1]
        let start = try XCTUnwrap(lesson.position)
        let repo = MemoryAttempts()
        let url = testURL()
        let store = DraftStore(url: url)
        let model = PracticeModel(draft: DraftSession(setup: PracticeSetup(lesson: lesson), position: start),
                                  orientation: .white, engine: NoMoveEngine(), repository: repo, store: store)
        model.resume()
        let first = try XCTUnwrap(Solver().analyze(start, history: [start], player: .white)?.move)
        model.choose(first.from)
        model.choose(first.to)
        for _ in 0..<20 where model.phase == .thinking { try await Task.sleep(for: .milliseconds(15)) }
        XCTAssertEqual(model.draft.moves.count, 2)
        XCTAssertTrue(Rules.legalMoves(model.draft.positions[1]).contains(model.draft.moves[1]))
        model.pause()
        let reloaded = DraftStore(url: url)
        XCTAssertEqual(reloaded.current?.positions.last, model.position)
        XCTAssertEqual(reloaded.current?.moves.count, 2)
        model.resume()
        model.review(0)
        XCTAssertEqual(model.boardPosition, start)
        XCTAssertNotEqual(model.position, start)
        model.undo()
        XCTAssertEqual(model.position, start)
        XCTAssertEqual(model.playerMoves, 0)
    }

    func testHintDedupTerminalAndSwiftDataRecords() async throws {
        let config = ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
        let data = try ModelContainer(for: Attempt.self, configurations: config)
        let repository = LocalAttempts(context: data.mainContext)
        let lesson = Course.rook.lessons[0]
        let position = try XCTUnwrap(lesson.position)
        let store = makeStore()
        let model = PracticeModel(draft: DraftSession(setup: PracticeSetup(lesson: lesson), position: position),
                                  orientation: .white, repository: repository, store: store)
        model.resume()
        model.requestHint()
        model.requestHint()
        for _ in 0..<25 where model.hintBusy { try await Task.sleep(for: .milliseconds(15)) }
        XCTAssertEqual(model.draft.hints, 1)
        model.requestHint()
        XCTAssertEqual(model.draft.hints, 1)
        model.applyHint()
        XCTAssertEqual(model.result?.outcome, .success)
        XCTAssertEqual(model.playerMoves, 1)
        XCTAssertNil(store.current)
        model.retrySave()
        model.undo()
        model.choose(Square("a1")!)
        XCTAssertEqual(model.draft.moves.count, 1)
        XCTAssertEqual(try data.mainContext.fetchCount(FetchDescriptor<Attempt>()), 1)
        try repository.clear()
        XCTAssertEqual(try data.mainContext.fetchCount(FetchDescriptor<Attempt>()), 0)
    }

    func testDrawAndMoveLimitAtOnePlayerTurn() throws {
        let rook = Course.rook.lessons[0]
        let position = try XCTUnwrap(rook.position)
        let repo = MemoryAttempts()
        let model = PracticeModel(draft: DraftSession(setup: PracticeSetup(lesson: rook, mode: .moves), position: position),
                                  orientation: .white, repository: repo, store: makeStore())
        model.resume()
        model.choose(Square("b1")!)
        model.choose(Square("c1")!)
        XCTAssertEqual(model.result?.outcome, .failed)
        XCTAssertEqual(model.playerMoves, 1)
        XCTAssertEqual(repo.records.count, 1)
        let drawFen = "k7/1R6/8/8/8/8/8/7K b - - 0 1"
        let custom = Lesson(id: "draw", course: nil, title: "Fixture", difficulty: "", fen: drawFen,
                            instruction: "", verifiedLimit: nil, player: .black)
        model.restart(setup: PracticeSetup(lesson: custom))
        model.choose(Square("a8")!)
        model.choose(Square("b7")!)
        XCTAssertEqual(model.result?.outcome, .draw)
        XCTAssertEqual(repo.records.count, 2)
    }

    func testTimedBackgroundPauseAndRestart() async throws {
        let lesson = Course.rook.lessons[0]
        let position = try XCTUnwrap(lesson.position)
        let model = PracticeModel(draft: DraftSession(setup: PracticeSetup(lesson: lesson, mode: .timed, seconds: 1),
                                                       position: position),
                                  orientation: .white, repository: MemoryAttempts(), store: makeStore())
        model.resume()
        try await Task.sleep(for: .milliseconds(110))
        model.pause()
        let paused = model.elapsed
        try await Task.sleep(for: .milliseconds(1050))
        model.tick()
        XCTAssertEqual(paused, model.elapsed)
        XCTAssertNil(model.result)
        model.resume()
        try await Task.sleep(for: .milliseconds(1000))
        model.tick()
        XCTAssertEqual(model.result?.outcome, .failed)
        model.restart()
        XCTAssertEqual(model.remaining, 1)
        XCTAssertNil(model.result)
    }

    private func makeStore() -> DraftStore { DraftStore(url: testURL()) }
    private func testURL() -> URL {
        let dir = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        addTeardownBlock { try? FileManager.default.removeItem(at: dir) }
        return dir.appending(path: "draft.json")
    }
}

@MainActor
private final class MemoryAttempts: AttemptRepository {
    var records = [UUID: GameResult]()
    func record(_ draft: DraftSession, result: GameResult, playerMoves: Int) { records[draft.id] = result }
    func clear() { records = [:] }
}

private struct DelayedEngine: EndgameEngine {
    func recommend(position: Position, history: [Position], player: Side) async -> Analysis? {
        await withCheckedContinuation { continuation in
            DispatchQueue.global().asyncAfter(deadline: .now() + 0.2) {
                continuation.resume(returning: Solver().analyze(position, history: history, player: player))
            }
        }
    }
}

private struct NoMoveEngine: EndgameEngine {
    func recommend(position: Position, history: [Position], player: Side) async -> Analysis? { nil }
}
