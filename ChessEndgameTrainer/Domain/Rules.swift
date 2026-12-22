import Foundation

enum Rules {
    static let diagonal = [(1, 1), (1, -1), (-1, 1), (-1, -1)]
    static let straight = [(1, 0), (-1, 0), (0, 1), (0, -1)]
    static let adjacent = straight + diagonal
    static let jumps = [(1, 2), (2, 1), (-1, 2), (-2, 1), (1, -2), (2, -1), (-1, -2), (-2, -1)]

    static func isAttacked(_ target: Square, by side: Side, in position: Position) -> Bool {
        for x in [-1, 1] {
            if let start = target.offset(x, -side.direction), position[start] == Piece(kind: .pawn, side: side) {
                return true
            }
        }
        for (x, y) in jumps {
            if let start = target.offset(x, y), position[start] == Piece(kind: .knight, side: side) {
                return true
            }
        }
        for (x, y) in adjacent {
            var square = target.offset(x, y)
            var first = true
            while let current = square {
                if let piece = position[current] {
                    if piece.side == side &&
                        (piece.kind == .queen || (first && piece.kind == .king)
                        || (x != 0 && y != 0 ? piece.kind == .bishop : piece.kind == .rook)) {
                        return true
                    }
                    break
                }
                first = false
                square = current.offset(x, y)
            }
        }
        return false
    }

    static func inCheck(_ side: Side, in position: Position) -> Bool {
        position.king(side).map { isAttacked($0, by: side.other, in: position) } ?? true
    }

    static func legalMoves(_ position: Position, from source: Square? = nil) -> [Move] {
        let squares = source.map { [$0] } ?? (0..<64).map(Square.init)
        return squares.flatMap { square -> [Move] in
            guard let piece = position[square], piece.side == position.turn else { return [] }
            return pseudoMoves(position, from: square, piece: piece).filter {
                !inCheck(piece.side, in: position.played($0))
            }
        }
    }

    private static func pseudoMoves(_ position: Position, from start: Square, piece: Piece) -> [Move] {
        func canLand(_ target: Square) -> Bool {
            guard let other = position[target] else { return true }
            return other.side != piece.side && other.kind != .king
        }
        switch piece.kind {
        case .pawn:
            var moves: [Move] = []
            func append(_ target: Square) {
                if target.rank == 0 || target.rank == 7 {
                    moves += Kind.promotions.map { Move(start, target, promotion: $0) }
                } else { moves.append(Move(start, target)) }
            }
            let direction = piece.side.direction
            if let one = start.offset(0, direction), position[one] == nil {
                append(one)
                if start.rank == (piece.side == .white ? 1 : 6),
                   let two = one.offset(0, direction), position[two] == nil { append(two) }
            }
            for file in [-1, 1] {
                if let target = start.offset(file, direction),
                   (position[target] != nil && canLand(target)) || (target == position.enPassant
                    && start.offset(file, 0).map { position[$0] == Piece(kind: .pawn, side: piece.side.other) } == true) {
                    append(target)
                }
            }
            return moves
        case .king, .knight:
            let offsets = piece.kind == .king ? adjacent : jumps
            var moves = offsets.compactMap { start.offset($0.0, $0.1) }.filter(canLand).map { Move(start, $0) }
            guard piece.kind == .king, start.file == 4, start.rank == (piece.side == .white ? 0 : 7),
                  !inCheck(piece.side, in: position) else { return moves }
            for short in [true, false] where position.castling.contains(.right(piece.side, short: short)) {
                let base = start.rank * 8
                let emptyFiles = short ? [5, 6] : [1, 2, 3]
                guard emptyFiles.allSatisfy({ position[Square(base + $0)] == nil }),
                      position[Square(base + (short ? 7 : 0))] == Piece(kind: .rook, side: piece.side) else { continue }
                let transit = Square(base + (short ? 5 : 3))
                guard !inCheck(piece.side, in: position.played(Move(start, transit))) else { continue }
                moves.append(Move(start, Square(base + (short ? 6 : 2))))
            }
            return moves
        case .rook, .bishop, .queen:
            let directions = piece.kind == .rook ? straight : piece.kind == .bishop ? diagonal : adjacent
            var moves: [Move] = []
            for (x, y) in directions {
                var target = start.offset(x, y)
                while let current = target {
                    if canLand(current) { moves.append(Move(start, current)) }
                    if position[current] != nil { break }
                    target = current.offset(x, y)
                }
            }
            return moves
        }
    }

    static func result(_ position: Position, occurrences: Int = 1, moves: [Move]? = nil) -> PositionResult {
        if (moves ?? legalMoves(position)).isEmpty {
            return inCheck(position.turn, in: position) ? .checkmate(position.turn.other) : .stalemate
        }
        let material = position.board.enumerated().compactMap { index, piece in
            piece.flatMap { $0.kind == .king ? nil : (Square(index), $0.kind) }
        }
        if material.isEmpty
            || (material.count == 1 && [.bishop, .knight].contains(material[0].1))
            || (material.allSatisfy { $0.1 == .bishop } && Set(material.map { $0.0.isLight }).count == 1) {
            return .draw(.insufficient)
        }
        if occurrences >= 3 { return .draw(.repetition) }
        if position.halfmove >= 100 { return .draw(.fiftyMoves) }
        return .ongoing
    }
}
