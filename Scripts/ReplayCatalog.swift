import Foundation

@main
struct Replay {
    static func main() throws {
        var data: [Kind: Data] = [:]
        for kind in TableIndex.kinds {
            data[kind] = try Data(contentsOf: URL(fileURLWithPath: "ChessEndgameTrainer/Resources/dtm-v1-\(kind.rawValue).bin"))
        }
        func distance(_ p: Position) -> Int? {
            guard let address = TableIndex.address(for: p), let depth = data[address.kind]?[address.index], depth < 255 else { return nil }
            return Int(depth)
        }
        for lesson in Lesson.catalog {
            guard var position = lesson.position else { fatalError(lesson.id) }
            let expected = distance(position) ?? 1
            var moves: [Move] = []
            var history = [position]
            while Rules.result(position, occurrences: history.filter({ $0.identity == position.identity }).count) == .ongoing {
                guard moves.count < 100 else { fatalError(lesson.id) }
                let legal = Rules.legalMoves(position)
                let option = legal.compactMap { move in distance(position.played(move)).map { (move, $0) } }
                let chosen = position.turn == .white ? option.min { $0.1 < $1.1 } : option.max { $0.1 < $1.1 }
                let move = chosen?.0 ?? legal.first { Rules.result(position.played($0)) == .checkmate(.white) }
                guard let move else { fatalError(lesson.id) }
                moves.append(move)
                position = position.played(move)
                history.append(position)
            }
            precondition(Rules.result(position) == .checkmate(.white), lesson.id)
            precondition(expected == moves.count, lesson.id)
            print("\(lesson.id): mate verified, \(moves.count) ply")
        }
    }
}
