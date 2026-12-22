import Foundation

enum FEN {
    enum Issue: String, LocalizedError {
        case fields = "FEN 必須包含棋盤、行棋方、易位、過路兵、半回合與回合數。"
        case board = "棋盤須有八列，每列八格，且使用合法棋子字元。"
        case kings = "白、黑各需一名國王，兩王不得相鄰。"
        case pawns = "兵不能置於第一或第八橫列。"
        case turn = "行棋方只能是 w 或 b。"
        case clocks = "半回合須為非負整數，回合數須為正整數。"
        case castling = "易位標記無效，或對應的王與車不在起始格。"
        case enPassant = "過路兵目標與上一手雙格兵步不一致。"
        case inactiveCheck = "非行棋方正被將軍，這不是合法局面。"

        var errorDescription: String? { rawValue }
    }

    static func parse(_ notation: String) throws -> Position {
        let fields = notation.split(whereSeparator: \.isWhitespace)
        guard fields.count == 6 else { throw Issue.fields }
        let ranks = fields[0].split(separator: "/", omittingEmptySubsequences: false)
        guard ranks.count == 8 else { throw Issue.board }
        var cells: [Piece?] = []
        for rank in ranks.reversed() {
            let start = cells.count
            var priorDigit = false
            for character in rank {
                if ("1"..."8").contains(character), let digit = Int(String(character)) {
                    guard !priorDigit else { throw Issue.board }
                    cells.append(contentsOf: Array(repeating: nil, count: digit))
                    priorDigit = true
                } else {
                    guard let kind = Kind(rawValue: character.uppercased()), "KQRBNPkqrbnp".contains(character) else { throw Issue.board }
                    cells.append(Piece(kind: kind, side: character.isUppercase ? .white : .black))
                    priorDigit = false
                }
                guard cells.count - start <= 8 else { throw Issue.board }
            }
            guard cells.count - start == 8 else { throw Issue.board }
        }
        guard fields[1] == "w" || fields[1] == "b" else { throw Issue.turn }
        guard let halfmove = Int(fields[4]), halfmove >= 0,
              let fullmove = Int(fields[5]), fullmove > 0 else { throw Issue.clocks }
        var position = Position(board: cells, turn: fields[1] == "w" ? .white : .black, halfmove: halfmove, fullmove: fullmove)
        try verifyKingsAndPawns(position)
        if fields[2] != "-" {
            for character in fields[2] {
                guard let (_, right) = Castling.notation.first(where: { $0.0 == String(character) }),
                      !position.castling.contains(right) else { throw Issue.castling }
                let side: Side = character.isUppercase ? .white : .black
                let base = side == .white ? 0 : 56
                let rookFile = character.lowercased() == "k" ? 7 : 0
                guard position[Square(base + 4)] == Piece(kind: .king, side: side),
                      position[Square(base + rookFile)] == Piece(kind: .rook, side: side) else { throw Issue.castling }
                position.castling.insert(right)
            }
        }
        if fields[3] != "-" {
            let d = position.turn.direction
            guard let target = Square(String(fields[3])), target.rank == (d == 1 ? 5 : 2),
                  position[target] == nil, halfmove == 0,
                  let pawn = target.offset(0, -d), let origin = target.offset(0, d), position[origin] == nil,
                  position[pawn] == Piece(kind: .pawn, side: position.turn.other) else { throw Issue.enPassant }
            position.enPassant = target
        }
        guard !Rules.inCheck(position.turn.other, in: position) else { throw Issue.inactiveCheck }
        return position
    }

    private static func verifyKingsAndPawns(_ position: Position) throws {
        for side in Side.allCases {
            guard position.board.filter({ $0 == Piece(kind: .king, side: side) }).count == 1 else { throw Issue.kings }
        }
        guard let white = position.king(.white), let black = position.king(.black), white.distance(to: black) > 1 else { throw Issue.kings }
        guard (0..<8).allSatisfy({ position.board[$0]?.kind != .pawn && position.board[$0 + 56]?.kind != .pawn }) else { throw Issue.pawns }
    }

    static func encode(_ position: Position) -> String {
        let board = (0..<8).reversed().map { rank in
            var notation = ""
            var empty = 0
            for file in 0..<8 {
                if let piece = position.board[rank * 8 + file] {
                    if empty > 0 { notation += String(empty); empty = 0 }
                    notation += piece.side == .white ? piece.kind.rawValue : piece.kind.rawValue.lowercased()
                } else { empty += 1 }
            }
            return notation + (empty > 0 ? String(empty) : "")
        }.joined(separator: "/")
        let rights = Castling.notation.filter { position.castling.contains($0.1) }.map(\.0).joined()
        return "\(board) \(position.turn == .white ? "w" : "b") \(rights.isEmpty ? "-" : rights) \(position.enPassant?.name ?? "-") \(position.halfmove) \(position.fullmove)"
    }
}
