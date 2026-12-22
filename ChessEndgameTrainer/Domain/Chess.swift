import Foundation

enum Side: Int, Codable, CaseIterable, Sendable {
    case white, black
    var other: Side { self == .white ? .black : .white }
    var name: String { self == .white ? "白方" : "黑方" }
    var direction: Int { self == .white ? 1 : -1 }
}

enum Kind: String, Codable, CaseIterable, Sendable {
    case king = "K", queen = "Q", rook = "R", bishop = "B", knight = "N", pawn = "P"

    var name: String {
        switch self {
        case .king: "王"
        case .queen: "后"
        case .rook: "車"
        case .bishop: "象"
        case .knight: "馬"
        case .pawn: "兵"
        }
    }

    var value: Int {
        switch self {
        case .king: 0
        case .queen: 900
        case .rook: 500
        case .bishop: 325
        case .knight: 310
        case .pawn: 100
        }
    }

    static let promotions: [Self] = [.queen, .rook, .bishop, .knight]
}

struct Square: Hashable, Codable, Comparable, Sendable {
    let index: Int
    var file: Int { index % 8 }
    var rank: Int { index / 8 }
    var name: String { String(Array("abcdefgh")[file]) + String(rank + 1) }
    var isLight: Bool { (file + rank).isMultiple(of: 2) == false }

    init(_ index: Int) { self.index = index }
    init?(file: Int, rank: Int) {
        guard (0..<8).contains(file), (0..<8).contains(rank) else { return nil }
        self.init(rank * 8 + file)
    }

    init?(_ name: String) {
        let bytes = Array(name.utf8)
        guard bytes.count == 2 else { return nil }
        self.init(file: Int(bytes[0]) - 97, rank: Int(bytes[1]) - 49)
    }

    static func < (lhs: Square, rhs: Square) -> Bool { lhs.index < rhs.index }

    static func display(row: Int, column: Int, orientation: Side) -> Square {
        Square(orientation == .white ? (7 - row) * 8 + column : row * 8 + 7 - column)
    }

    func offset(_ x: Int, _ y: Int) -> Square? { Square(file: file + x, rank: rank + y) }
    func distance(to target: Square) -> Int { max(abs(file - target.file), abs(rank - target.rank)) }
}

struct Piece: Hashable, Codable, Sendable {
    let kind: Kind
    let side: Side
    var name: String { side.name + kind.name }
}

struct Move: Hashable, Codable, Sendable {
    let from: Square
    let to: Square
    var promotion: Kind?

    init(_ from: Square, _ to: Square, promotion: Kind? = nil) {
        self.from = from
        self.to = to
        self.promotion = promotion
    }

    init?(_ from: String, _ to: String, promotion: Kind? = nil) {
        guard let start = Square(from), let end = Square(to) else { return nil }
        self.init(start, end, promotion: promotion)
    }
}

struct Castling: OptionSet, Hashable, Codable, Sendable {
    let rawValue: Int
    static let whiteShort = Self(rawValue: 1)
    static let whiteLong = Self(rawValue: 2)
    static let blackShort = Self(rawValue: 4)
    static let blackLong = Self(rawValue: 8)
    static let notation: [(String, Self)] = [
        ("K", .whiteShort), ("Q", .whiteLong), ("k", .blackShort), ("q", .blackLong),
    ]

    static func right(_ side: Side, short: Bool) -> Self {
        switch (side, short) {
        case (.white, true): .whiteShort
        case (.white, false): .whiteLong
        case (.black, true): .blackShort
        case (.black, false): .blackLong
        }
    }
}

enum DrawReason: String, Codable, Sendable {
    case insufficient = "不足子力"
    case repetition = "三次重複局面"
    case fiftyMoves = "50 回合未吃子或移兵"
}

enum PositionResult: Equatable, Sendable {
    case ongoing, checkmate(Side), stalemate, draw(DrawReason)
}

struct Position: Hashable, Codable, Sendable {
    var board: [Piece?]
    var turn: Side
    var castling: Castling = []
    var enPassant: Square?
    var halfmove = 0
    var fullmove = 1

    subscript(_ square: Square) -> Piece? {
        get { board[square.index] }
        set { board[square.index] = newValue }
    }

    func king(_ side: Side) -> Square? {
        board.firstIndex(of: Piece(kind: .king, side: side)).map(Square.init)
    }

    func notation(for move: Move) -> String {
        guard let piece = self[move.from] else { return "" }
        if piece.kind == .king && abs(move.from.file - move.to.file) == 2 {
            return move.to.file == 6 ? "O-O" : "O-O-O"
        }
        let takes = self[move.to] != nil || (piece.kind == .pawn && move.from.file != move.to.file)
        return (piece.kind == .pawn ? "" : piece.kind.rawValue) + move.from.name
            + (takes ? "×" : "–") + move.to.name + (move.promotion.map { "=" + $0.rawValue } ?? "")
    }

    func applying(_ move: Move) -> Position? {
        guard Rules.result(self) == .ongoing, Rules.legalMoves(self).contains(move) else { return nil }
        return played(move)
    }

    // Internal fast path. The caller must have checked legality.
    func played(_ move: Move) -> Position {
        guard let piece = self[move.from] else { return self }
        var next = self
        let capture = self[move.to]
        next[move.from] = nil
        if piece.kind == .pawn && move.to == enPassant && capture == nil && move.from.file != move.to.file,
           let victim = move.to.offset(0, -piece.side.direction) {
            next[victim] = nil
        }
        next[move.to] = Piece(kind: move.promotion ?? piece.kind, side: piece.side)
        if piece.kind == .king {
            next.castling.subtract([.right(piece.side, short: true), .right(piece.side, short: false)])
            if abs(move.from.file - move.to.file) == 2 {
                let short = move.to.file == 6
                let rookStart = Square(move.from.rank * 8 + (short ? 7 : 0))
                let rookEnd = Square(move.from.rank * 8 + (short ? 5 : 3))
                next[rookEnd] = next[rookStart]
                next[rookStart] = nil
            }
        }
        if piece.kind == .rook { next.removeRookRight(at: move.from, side: piece.side) }
        if capture?.kind == .rook { next.removeRookRight(at: move.to, side: piece.side.other) }
        next.enPassant = piece.kind == .pawn && abs(move.from.rank - move.to.rank) == 2
            ? move.from.offset(0, piece.side.direction) : nil
        next.halfmove = piece.kind == .pawn || capture != nil ? 0 : min(99, halfmove) + 1
        next.fullmove = turn == .black && fullmove < Int.max ? fullmove + 1 : fullmove
        next.turn = turn.other
        return next
    }

    private mutating func removeRookRight(at square: Square, side: Side) {
        guard square.rank == (side == .white ? 0 : 7) else { return }
        if square.file == 0 || square.file == 7 {
            castling.remove(.right(side, short: square.file == 7))
        }
    }

    var identity: Identity {
        let actionable = enPassant.map { target in
            Rules.legalMoves(self).contains {
                $0.to == target && self[$0.from]?.kind == .pawn && $0.from.file != target.file
            }
        } ?? false
        return Identity(board: board, turn: turn, castling: castling, enPassant: actionable ? enPassant : nil)
    }

    struct Identity: Hashable, Sendable {
        let board: [Piece?]
        let turn: Side
        let castling: Castling
        let enPassant: Square?
    }
}
