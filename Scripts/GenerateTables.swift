import Foundation

/// Compact independent move generator for the three-piece table graph.
/// -1 is an irrevocable draw and negative promotion edges refer to a prior table.
struct Graph {
    let kind: Kind
    static let kingMoves = (0..<64).map { index in
        Rules.adjacent.compactMap { Square(index).offset($0.0, $0.1)?.index }
    }
    static let rays: [[[Int]]] = (0..<64).map { index in
        Rules.adjacent.map { x, y in
            var ray: [Int] = []
            var square = Square(index).offset(x, y)
            while let current = square {
                ray.append(current.index)
                square = current.offset(x, y)
            }
            return ray
        }
    }
    static let alignment: [[Int]] = (0..<64).map { from in
        (0..<64).map { to in
            guard from != to else { return 0 }
            let x = to % 8 - from % 8
            let y = to / 8 - from / 8
            if x == 0 || y == 0 { return 1 }
            return abs(x) == abs(y) ? 2 : 0
        }
    }

    func attacks(_ target: Int, piece: Int, blocker: Int) -> Bool {
        let x = target % 8 - piece % 8
        let y = target / 8 - piece / 8
        if kind == .pawn { return y == 1 && abs(x) == 1 }
        let line = Self.alignment[piece][target]
        guard line == 1 || (line == 2 && kind == .queen) else { return false }
        let steps = max(abs(x), abs(y))
        let stride = y.signum() * 8 + x.signum()
        return !(1..<steps).contains { piece + $0 * stride == blocker }
    }

    func children(_ index: Int, emit: (Int32) -> Void) -> (valid: Bool, mate: Bool) {
        let (king, defender, piece, defending) = TableIndex.decode(index)
        guard king != defender, king != piece, defender != piece,
              !Self.kingMoves[king].contains(defender),
              kind != .pawn || (8..<56).contains(piece) else { return (false, false) }
        let check = attacks(defender, piece: piece, blocker: king)
        if !defending {
            guard !check else { return (false, false) }
            for end in Self.kingMoves[king] where end != piece && end != defender && !Self.kingMoves[end].contains(defender) {
                emit(Int32(TableIndex.encode(king: end, defender: defender, piece: piece, defending: true)))
            }
            if kind == .pawn {
                let end = piece + 8
                if end != king && end != defender {
                    let target = Int32(TableIndex.encode(king: king, defender: defender, piece: end, defending: true))
                    if end >= 56 {
                        emit(-2 - target)
                        emit(-2 - Int32(TableIndex.count) - target)
                        emit(-1) // Minor promotion has insufficient mating material.
                    } else {
                        emit(target)
                        if piece < 16 && end + 8 != king && end + 8 != defender {
                            emit(Int32(TableIndex.encode(king: king, defender: defender, piece: end + 8, defending: true)))
                        }
                    }
                }
            } else {
                for ray in Self.rays[piece].prefix(kind == .rook ? 4 : 8) {
                    for end in ray {
                        if end == king || end == defender { break }
                        emit(Int32(TableIndex.encode(king: king, defender: defender, piece: end, defending: true)))
                    }
                }
            }
            return (true, false)
        }
        var count = 0
        for end in Self.kingMoves[defender] where end != king && !Self.kingMoves[king].contains(end) {
            if end == piece {
                emit(-1)
            } else {
                guard !attacks(end, piece: piece, blocker: king) else { continue }
                emit(Int32(TableIndex.encode(king: king, defender: end, piece: piece, defending: false)))
            }
            count += 1
        }
        return (true, check && count == 0)
    }
}

func build(_ kind: Kind, prior: [[UInt8]]) -> [UInt8] {
    let graph = Graph(kind: kind)
    let count = TableIndex.count
    let none = TableIndex.unavailable
    var distance = [UInt8](repeating: none, count: count)
    var remaining = [UInt8](repeating: 0, count: count)
    var starts = [Int32](repeating: 0, count: count + 1)
    var successors: [Int32] = []
    successors.reserveCapacity(5_000_000)
    var edges = [Int32](repeating: 0, count: count + 1)
    var buckets = [[Int32]](repeating: [], count: Int(none))
    var validCount = 0

    func outside(_ edge: Int32) -> UInt8 {
        let reference = Int(-2 - edge)
        return prior[reference / count][reference % count]
    }

    for node in 0..<count {
        var best = none
        let state = graph.children(node) { child in
            if child >= 0 {
                successors.append(child)
                edges[Int(child) + 1] += 1
            } else if child != -1 {
                let known = outside(child)
                if known < none - 1 { best = min(best, known + 1) }
            }
            remaining[node] += 1
        }
        starts[node + 1] = Int32(successors.count)
        if state.valid { validCount += 1 }
        if state.mate { best = 0 }
        if best != none { distance[node] = best; buckets[Int(best)].append(Int32(node)) }
    }
    for index in 1...count { edges[index] += edges[index - 1] }
    var write = edges
    var predecessors = [Int32](repeating: 0, count: successors.count)
    for node in 0..<count {
        for index in Int(starts[node])..<Int(starts[node+1]) {
            let target = Int(successors[index])
            predecessors[Int(write[target])] = Int32(node)
            write[target] += 1
        }
    }
    for level in buckets.indices {
        let layer = buckets[level]
        for entry in layer {
            let node = Int(entry)
            guard distance[node] == UInt8(level) else { continue }
            for index in Int(edges[node])..<Int(edges[node+1]) {
                let predecessor = Int(predecessors[index])
                if predecessor & 1 == 1 {
                    remaining[predecessor] -= 1
                    if remaining[predecessor] != 0 { continue }
                }
                let next = UInt8(level + 1)
                if next < distance[predecessor] {
                    distance[predecessor] = next
                    buckets[Int(next)].append(Int32(predecessor))
                }
            }
        }
    }

    var wins = 0
    var maxDistance: UInt8 = 0
    for node in 0..<count {
        var values: [UInt8] = []
        let state = graph.children(node) { edge in
            values.append(edge >= 0 ? distance[Int(edge)] : edge == -1 ? none : outside(edge))
        }
        let expected: UInt8
        if state.mate { expected = 0 }
        else if let child = node & 1 == 0 ? values.min() : values.max(), child < none - 1 { expected = child + 1 }
        else { expected = none }
        precondition(expected == distance[node], "Bellman inconsistency at \(kind) \(node)")
        if expected != none { wins += 1; maxDistance = max(maxDistance, expected) }
    }
    print("\(kind.rawValue): \(validCount) legal states, \(wins) forced wins, max \(maxDistance) ply; all \(count) entries Bellman-checked")
    return distance
}

@main
struct GenerateTables {
    static func main() throws {
        let folder = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
        var tables: [[UInt8]] = []
        for kind in TableIndex.kinds {
            let table = build(kind, prior: tables)
            try Data(table).write(to: folder.appendingPathComponent("dtm-v1-\(kind.rawValue).bin"), options: .atomic)
            tables.append(table)
        }
    }
}
