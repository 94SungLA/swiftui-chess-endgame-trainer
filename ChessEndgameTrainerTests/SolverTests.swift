import XCTest
@testable import ChessEndgameTrainer

final class SolverTests: XCTestCase {
    func testCatalogAndChallengeProofs() throws {
        XCTAssertEqual(Set(Lesson.catalog.map(\.fen)).count, Lesson.catalog.count)
        XCTAssertEqual(Set(Lesson.catalog.map(\.id)).count, Lesson.catalog.count)
        XCTAssertGreaterThanOrEqual(Course.rook.lessons.count, 5)
        XCTAssertGreaterThanOrEqual(Course.queen.lessons.count, 5)
        let solver = Solver()
        for lesson in Lesson.catalog {
            let p = try XCTUnwrap(lesson.position, lesson.id)
            XCTAssertEqual(Rules.result(p), .ongoing)
            XCTAssertEqual(p.turn, lesson.player)
            let answer = try XCTUnwrap(solver.analyze(p, history: [p], player: lesson.player), lesson.id)
            XCTAssertTrue(Rules.legalMoves(p).contains(answer.move))
            if let limit = lesson.verifiedLimit {
                XCTAssertEqual(answer.basicMatePlies, limit * 2 - 1)
                XCTAssertTrue(canForceMate(p, player: lesson.player, plies: limit * 2 - 1))
                XCTAssertFalse(canForceMate(p, player: lesson.player, plies: max(0, limit * 2 - 3)))
            }
            if lesson.course == .bishops {
                XCTAssertNil(answer.basicMatePlies)
                XCTAssertEqual(Rules.result(p.played(answer.move)), .checkmate(.white), lesson.id)
            }
        }
    }

    func testThreePieceGraphAgainstGeneralRuleEngine() throws {
        let table = Tablebase()
        var comparable = 0
        for kind in TableIndex.kinds {
            for i in stride(from: 114, to: TableIndex.count, by: 1103) {
                let (king, defender, heavy, defending) = TableIndex.decode(i)
                let squares = [king, defender, heavy]
                guard Set(squares).count == 3, Square(king).distance(to: Square(defender)) > 1,
                      kind != .pawn || (8..<56).contains(heavy) else { continue }
                var p = Position(board: Array(repeating: nil, count: 64), turn: defending ? .black : .white)
                p[Square(king)] = Piece(kind: .king, side: .white)
                p[Square(defender)] = Piece(kind: .king, side: .black)
                p[Square(heavy)] = Piece(kind: kind, side: .white)
                guard !Rules.inCheck(p.turn.other, in: p) else { continue }
                let next = Rules.legalMoves(p).map { table.distance(p.played($0), stronger: .white) }
                let expected: Int?
                if next.isEmpty {
                    expected = Rules.result(p) == .checkmate(.white) ? 0 : nil
                } else if defending {
                    expected = next.contains(nil) ? nil : next.compactMap { $0 }.max().map { $0 + 1 }
                } else {
                    expected = next.compactMap { $0 }.min().map { $0 + 1 }
                }
                XCTAssertEqual(table.distance(p, stronger: .white), expected, FEN.encode(p))
                comparable += 1
            }
        }
        XCTAssertGreaterThan(comparable, 800)
    }

    func testBlackCanonicalizationAndConservativeClaims() throws {
        let p = try FEN.parse("1r6/8/8/8/8/8/2k5/K7 b - - 0 1")
        let solver = Solver()
        let exact = try XCTUnwrap(solver.analyze(p, history: [p], player: .black))
        XCTAssertEqual(exact.basicMatePlies, 1)
        XCTAssertEqual(Rules.result(p.played(exact.move)), .checkmate(.black))
        XCTAssertNil(solver.analyze(p, history: [p,p], player: .black)?.basicMatePlies)
        XCTAssertNil(solver.analyze(p, history: [p,p,p], player: .black))
        XCTAssertNil(solver.analyze(p.played(exact.move), history: [], player: .black))
    }

    func testFallbackAndAILatency() throws {
        let p = try XCTUnwrap(Course.rook.lessons[1].position)
        let aiPosition = p.played(try XCTUnwrap(Solver().analyze(p, history: [p], player: .white)).move)
        let begin = ContinuousClock.now
        let solver = Solver()
        let first = try XCTUnwrap(solver.analyze(aiPosition, history: [p, aiPosition], player: .white))
        let cold = begin.duration(to: .now)
        XCTAssertTrue(Rules.legalMoves(aiPosition).contains(first.move))
        var timings: [Double] = []
        for _ in 0..<15 {
            let start = ContinuousClock.now
            XCTAssertNotNil(solver.analyze(aiPosition, history: [p, aiPosition], player: .white))
            let delta = start.duration(to: .now).components
            timings.append(Double(delta.seconds) * 1000 + Double(delta.attoseconds) / 1e15)
        }
        print("AI_METRICS cold=\(cold), meanMs=\(timings.reduce(0,+) / Double(timings.count)), maxMs=\(timings.max() ?? 0)")
        XCTAssertLessThan(cold, .seconds(1))
        let bishops = try XCTUnwrap(Course.bishops.lessons[0].position)
        let fallback = try XCTUnwrap(Solver(budget: .zero).analyze(bishops, history: [], player: .white))
        XCTAssertTrue(Rules.legalMoves(bishops).contains(fallback.move))
        XCTAssertTrue(fallback.fallback)
        XCTAssertNil(fallback.basicMatePlies)
    }

    private func canForceMate(_ p: Position, player: Side, plies: Int) -> Bool {
        let moves = Rules.legalMoves(p)
        switch Rules.result(p, moves: moves) {
        case .checkmate(let winner): return winner == player
        case .ongoing: break
        default: return false
        }
        guard plies > 0 else { return false }
        if p.turn == player { return moves.contains { canForceMate(p.played($0), player: player, plies: plies-1) } }
        return moves.allSatisfy { canForceMate(p.played($0), player: player, plies: plies-1) }
    }
}
