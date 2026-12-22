import Foundation

/// Three-piece positions use the stronger side as White. For a black pawn,
/// rank reflection preserves its direction after the color swap.
enum TableIndex {
    static let count = 64 * 64 * 64 * 2
    static let unavailable: UInt8 = 255
    static let kinds: [Kind] = [.rook, .queen, .pawn]

    struct Address {
        let kind: Kind
        let index: Int
        let stronger: Side
    }

    static func encode(king: Int, defender: Int, piece: Int, defending: Bool) -> Int {
        ((king * 64 + defender) * 64 + piece) * 2 + (defending ? 1 : 0)
    }

    static func decode(_ index: Int) -> (king: Int, defender: Int, piece: Int, defending: Bool) {
        (index >> 13, (index >> 7) & 63, (index >> 1) & 63, index & 1 == 1)
    }

    static func address(for position: Position) -> Address? {
        guard position.castling.isEmpty else { return nil }
        let extra = position.board.enumerated().compactMap { index, piece in
            piece.flatMap { $0.kind == .king ? nil : (index, $0) }
        }
        guard extra.count == 1, let (square, piece) = extra.first, kinds.contains(piece.kind),
              let king = position.king(piece.side), let defender = position.king(piece.side.other) else { return nil }
        let mirror = piece.side == .black ? 56 : 0
        return Address(kind: piece.kind, index: encode(king: king.index ^ mirror, defender: defender.index ^ mirror,
                                                      piece: square ^ mirror, defending: position.turn != piece.side),
                       stronger: piece.side)
    }
}
