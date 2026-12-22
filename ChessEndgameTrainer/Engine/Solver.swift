import Foundation

struct Analysis: Sendable {
    let move: Move
    let basicMatePlies: Int?
    let explanation: String
    let fallback: Bool

    var title: String {
        if let basicMatePlies {
            return "基本局面最短將死 · \(basicMatePlies) 半步"
        }
        return "建議走法"
    }
}

protocol EndgameEngine: Sendable {
    func recommend(position: Position, history: [Position], player: Side) async -> Analysis?
}

struct Tablebase: Sendable {
    private let data: [Kind: Data]

    init(bundle: Bundle = .main) {
        var loaded: [Kind: Data] = [:]
        for kind in TableIndex.kinds {
            if let file = bundle.url(forResource: "dtm-v1-" + kind.rawValue, withExtension: "bin"),
               let bytes = try? Data(contentsOf: file, options: .mappedIfSafe), bytes.count == TableIndex.count {
                loaded[kind] = bytes
            }
        }
        data = loaded
    }

    func distance(_ position: Position, stronger: Side) -> Int? {
        guard let address = TableIndex.address(for: position), address.stronger == stronger,
              let byte = data[address.kind]?[address.index], byte != TableIndex.unavailable else { return nil }
        return Int(byte)
    }
}

struct Solver: EndgameEngine {
    let table = Tablebase()
    var budget: Duration = .milliseconds(220)

    func recommend(position: Position, history: [Position], player: Side) async -> Analysis? {
        let work = Task.detached(priority: .userInitiated) {
            analyze(position, history: history, player: player)
        }
        return await withTaskCancellationHandler {
            await work.value
        } onCancel: {
            work.cancel()
        }
    }

    func analyze(_ position: Position, history: [Position], player: Side) -> Analysis? {
        let repetitions = Dictionary(grouping: history, by: \.identity).mapValues(\.count)
        let moves = Rules.legalMoves(position).sorted(by: Self.ordered)
        let currentCount = repetitions[position.identity, default: 0]
        guard Rules.result(position, occurrences: currentCount, moves: moves) == .ongoing,
              let first = moves.first, !Task.isCancelled else { return nil }
        let attacking = position.turn == player
        if TableIndex.address(for: position) != nil {
            let candidates = moves.map { move in
                let next = position.played(move)
                let count = repetitions[next.identity, default: 0] + 1
                let base = table.distance(next, stronger: player)
                return (move, base, count >= 3 || (next.halfmove >= 100 && base != 0))
            }
            let eligible = candidates.compactMap { move, distance, draws in
                distance.flatMap { draws ? nil : (move, $0) }
            }
            let chosen = attacking ? eligible.min { $0.1 < $1.1 }?.0
                : candidates.first { $0.1 == nil || $0.2 }?.0 ?? eligible.max { $0.1 < $1.1 }?.0
            if let move = chosen {
                let theoretical = table.distance(position, stronger: player)
                // An empty history apart from the root cannot repeat on a DTM-decreasing line.
                let claim = history.count <= 1 && (theoretical.map { $0 + position.halfmove <= 100 } ?? false)
                    ? theoretical : nil
                return makeAnalysis(move, position: position, player: player, plies: claim)
            }
        }

        var search = Search(deadline: ContinuousClock.now.advanced(by: budget), player: player)
        let choices = moves.sorted { search.preference(position, $0) > search.preference(position, $1) }
        var best = choices.first ?? first
        var evaluated = false
        for depth in 1...5 {
            guard let result = search.best(choices, in: position, depth: depth) else { break }
            best = result
            evaluated = true
        }
        guard !Task.isCancelled else { return nil }
        return makeAnalysis(best, position: position, player: player, plies: nil, fallback: !evaluated || search.stopped)
    }

    private func makeAnalysis(_ move: Move, position: Position, player: Side,
                              plies: Int?, fallback: Bool = false) -> Analysis {
        let next = position.played(move)
        let checked = Rules.inCheck(next.turn, in: next)
        let text: String
        if checked && Rules.legalMoves(next).isEmpty {
            text = "這步將軍，同時封住對方所有逃格。"
        } else if move.promotion != nil {
            text = "把兵推到底線升變，增加可用的攻擊範圍。"
        } else if position.turn == player && Rules.legalMoves(next).count < Self.escapeCount(against: position) {
            text = "這步減少對方可用的走法，縮小防守空間。"
        } else if position[move.from]?.kind == .king, let enemy = position.king(position.turn.other),
                  move.to.distance(to: enemy) < move.from.distance(to: enemy) {
            text = "讓己王靠近對方，支援重子並控制相鄰逃格。"
        } else if checked {
            text = "這步會將軍，對方下一步必須解將。"
        } else {
            text = "先比較走完後的逃格，並留意子力是否受己王保護。"
        }
        return Analysis(move: move, basicMatePlies: plies, explanation: text, fallback: fallback)
    }

    private static func escapeCount(against position: Position) -> Int {
        var opposing = position
        opposing.turn = position.turn.other
        opposing.enPassant = nil
        return Rules.legalMoves(opposing).count
    }

    private static func ordered(_ lhs: Move, _ rhs: Move) -> Bool {
        (lhs.from.index, lhs.to.index, lhs.promotion?.rawValue ?? "") <
            (rhs.from.index, rhs.to.index, rhs.promotion?.rawValue ?? "")
    }
}

private struct Search {
    let deadline: ContinuousClock.Instant
    let player: Side
    var stopped = false
    var nodes = 0

    func preference(_ position: Position, _ move: Move) -> Int {
        let capture = position[move.to]?.kind.value ?? 0
        let next = position.played(move)
        let check = Rules.inCheck(next.turn, in: next)
        return capture + (move.promotion?.value ?? 0) + (check ? 35 : 0)
    }

    mutating func best(_ moves: [Move], in position: Position, depth: Int) -> Move? {
        let maximizing = position.turn == player
        var score = maximizing ? -100_000 : 100_000
        var choice: Move?
        for move in moves {
            let result = minimax(position.played(move), depth: depth - 1, ply: 1,
                                 lower: maximizing ? score : -100_000, upper: maximizing ? 100_000 : score)
            if stopped { return nil }
            if choice == nil || (maximizing ? result > score : result < score) {
                score = result
                choice = move
            }
        }
        return choice
    }

    private mutating func minimax(_ position: Position, depth: Int, ply: Int, lower: Int, upper: Int) -> Int {
        nodes += 1
        if nodes.isMultiple(of: 32) && (Task.isCancelled || ContinuousClock.now >= deadline) {
            stopped = true
        }
        if stopped { return 0 }
        let moves = Rules.legalMoves(position)
        switch Rules.result(position, moves: moves) {
        case .checkmate(let winner): return winner == player ? 90_000 - ply : -90_000 + ply
        case .draw, .stalemate: return 0
        case .ongoing: break
        }
        if depth == 0 { return evaluate(position) }
        var alpha = lower
        var beta = upper
        let maximizing = position.turn == player
        var score = maximizing ? -100_000 : 100_000
        let ordered = moves.sorted { preference(position, $0) > preference(position, $1) }
        for move in ordered {
            let value = minimax(position.played(move), depth: depth - 1, ply: ply + 1, lower: alpha, upper: beta)
            if maximizing { score = max(score, value); alpha = max(alpha, score) }
            else { score = min(score, value); beta = min(beta, score) }
            if stopped || alpha >= beta { break }
        }
        return score
    }

    private func evaluate(_ position: Position) -> Int {
        let material = position.board.compactMap { $0 }.reduce(0) {
            $0 + ($1.side == player ? $1.kind.value : -$1.kind.value)
        }
        guard let defender = position.king(player.other), let king = position.king(player) else { return material }
        let centerDistance = abs(2 * defender.file - 7) + abs(2 * defender.rank - 7)
        var defense = position
        defense.turn = player.other
        let mobility = Rules.legalMoves(defense, from: defender).count
        return material + centerDistance * 8 - king.distance(to: defender) * 13 - mobility * 8
    }
}
