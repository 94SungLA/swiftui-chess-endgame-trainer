import XCTest
@testable import ChessEndgameTrainer

final class RulesTests: XCTestCase {
    func testFENRoundTripAndCoordinates() throws {
        let fen = "r3k2r/8/8/4Pp2/8/8/8/R3K2R w KQkq f6 0 12"
        let position = try FEN.parse(fen)
        XCTAssertEqual(FEN.encode(position), fen)
        XCTAssertEqual(position[Square("e5")!], Piece(kind: .pawn, side: .white))
        XCTAssertEqual(Square("a1")?.index, 0)
        XCTAssertEqual(Square("h8")?.index, 63)
        XCTAssertNil(Square("i0"))
        XCTAssertEqual(Square.display(row: 0, column: 0, orientation: .white).name, "a8")
        XCTAssertEqual(Square.display(row: 0, column: 0, orientation: .black).name, "h1")
        XCTAssertEqual(Square.display(row: 7, column: 7, orientation: .black).name, "a8")
    }

    func testFixtureResultsAndTerminalNoOp() throws {
        let original = try FEN.parse("k7/2K5/8/8/8/8/8/1R6 w - - 0 1")
        let mate = try XCTUnwrap(original.applying(Move("b1", "a1")!))
        XCTAssertEqual(Rules.result(mate), .checkmate(.white))
        XCTAssertEqual(Rules.result(try FEN.parse("k7/2K5/8/8/8/8/8/R7 b - - 100 51"), occurrences: 3), .checkmate(.white))
        let stalemate = try FEN.parse("k7/8/1QK5/8/8/8/8/8 b - - 0 1")
        XCTAssertEqual(Rules.result(stalemate), .stalemate)
        XCTAssertNil(stalemate.applying(Move("a8", "b8")!))
        let capture = try FEN.parse("k7/1R6/8/8/8/8/8/7K b - - 99 51")
        let draw = try XCTUnwrap(capture.applying(Move("a8", "b7")!))
        XCTAssertEqual(draw.halfmove, 0)
        XCTAssertEqual(draw.fullmove, 52)
        XCTAssertEqual(Rules.result(draw), .draw(.insufficient))
        XCTAssertEqual(Rules.result(try FEN.parse("7k/8/8/8/8/8/8/KR6 w - - 100 51")), .draw(.fiftyMoves))
        XCTAssertEqual(Rules.result(try FEN.parse("7k/8/8/8/8/8/8/K7 w - - 0 1")), .draw(.insufficient))
    }

    func testInvalidFEN() {
        for fen in ["8/8/8/8/8/8/1k6/K7 w - - 0 1",
                    "8/8/8/8/8/8/8/K7 w - - 0 1",
                    "k7/8/8/8/8/8/8/R6K w - - 0 1",
                    "7k/8/8/8/8/8/8/4K3 w K - 0 1",
                    "7k/8/8/8/8/8/8/K7 b - e3 0 1",
                    "7k/8/8/8/8/8/8/K6P w - - 0 1",
                    "7k/8/8/8/8/8/8/K7 w - - -1 1"] {
            XCTAssertThrowsError(try FEN.parse(fen), fen)
        }
    }

    func testBlockingAndCheckEscape() throws {
        let rook = try FEN.parse("7k/8/8/8/8/1K6/8/1R6 w - - 0 1")
        XCTAssertNil(rook.applying(Move("b1", "b5")!))
        let queen = try FEN.parse("7k/8/8/8/3K4/8/8/Q7 w - - 0 1")
        XCTAssertNil(queen.applying(Move("a1", "e5")!))
        let pinned = try FEN.parse("k3r3/8/8/8/8/8/4R3/4K3 w - - 0 1")
        XCTAssertNil(pinned.applying(Move("e2", "d2")!))
        let check = try FEN.parse("k7/2K5/8/8/8/8/8/R7 b - - 0 1")
        XCTAssertTrue(Rules.inCheck(.black, in: check))
        XCTAssertFalse(Rules.legalMoves(check).contains(Move("a8", "b7")!))
        let near = try FEN.parse("8/8/8/8/8/4k3/8/R3K3 w - - 0 1")
        XCTAssertNil(near.applying(Move("e1", "e2")!))
        let enemyKing = try FEN.parse("7k/8/8/8/8/8/8/K6R b - - 0 1")
        var illegalTurn = enemyKing
        illegalTurn.turn = .white
        XCTAssertFalse(Rules.legalMoves(illegalTurn).contains(Move("h1", "h8")!))
    }

    func testCastlingAndLostRights() throws {
        let p = try FEN.parse("r3k2r/8/8/8/8/8/8/R3K2R w KQkq - 0 1")
        let next = try XCTUnwrap(p.applying(Move("e1", "g1")!))
        XCTAssertEqual(next[Square("f1")!]?.kind, .rook)
        XCTAssertEqual(next.castling, [.blackShort, .blackLong])
        XCTAssertTrue(Rules.legalMoves(p).contains(Move("e1", "c1")!))
        let attacked = try FEN.parse("k4r2/8/8/8/8/8/8/4K2R w K - 0 1")
        XCTAssertFalse(Rules.legalMoves(attacked).contains(Move("e1", "g1")!))
        let capture = try XCTUnwrap(p.applying(Move("a1", "a8")!))
        XCTAssertFalse(capture.castling.contains(.blackLong))
        XCTAssertFalse(capture.castling.contains(.whiteLong))
    }

    func testEnPassantIdentityAndPinnedPawn() throws {
        let legal = try FEN.parse("k7/8/8/4Pp2/8/8/8/4K3 w - f6 0 1")
        let taken = try XCTUnwrap(legal.applying(Move("e5", "f6")!))
        XCTAssertNil(taken[Square("f5")!])
        XCTAssertEqual(taken.halfmove, 0)
        var noTarget = legal
        noTarget.enPassant = nil
        XCTAssertNotEqual(noTarget.identity, legal.identity)
        let pinned = try FEN.parse("k3r3/8/8/4Pp2/8/8/8/4K3 w - f6 0 1")
        XCTAssertNil(pinned.applying(Move("e5", "f6")!))
        var pinnedNoTarget = pinned
        pinnedNoTarget.enPassant = nil
        XCTAssertEqual(pinned.identity, pinnedNoTarget.identity)
    }

    func testPromotionOptionsAndRepetition() throws {
        let p = try XCTUnwrap(Course.pawn.lessons.first?.position)
        let promotions = Rules.legalMoves(p, from: Square("g7")).compactMap(\.promotion)
        XCTAssertEqual(Set(promotions), Set(Kind.promotions))
        for kind in Kind.promotions {
            let successor = try XCTUnwrap(p.applying(Move("g7", "g8", promotion: kind)!))
            XCTAssertEqual(successor[Square("g8")!]?.kind, kind)
            XCTAssertEqual(successor.halfmove, 0)
        }
        let first = try FEN.parse("7k/8/8/8/8/8/8/KR6 w - - 0 1")
        var current = first
        var history = [first.identity]
        let sequence = [Move("b1","b2")!, Move("h8","h7")!, Move("b2","b1")!, Move("h7","h8")!]
        for move in sequence + sequence {
            current = try XCTUnwrap(current.applying(move))
            history.append(current.identity)
        }
        XCTAssertEqual(first.identity, current.identity)
        XCTAssertEqual(Rules.result(current, occurrences: history.filter { $0 == current.identity }.count), .draw(.repetition))
    }

    func testOpeningPerft() throws {
        let start = try FEN.parse("rnbqkbnr/pppppppp/8/8/8/8/PPPPPPPP/RNBQKBNR w KQkq - 0 1")
        func perft(_ state: Position, _ depth: Int) -> Int {
            if depth == 0 { return 1 }
            return Rules.legalMoves(state).reduce(0) { $0 + perft(state.played($1), depth - 1) }
        }
        XCTAssertEqual(perft(start, 1), 20)
        XCTAssertEqual(perft(start, 2), 400)
        XCTAssertEqual(perft(start, 3), 8902)
    }
}
