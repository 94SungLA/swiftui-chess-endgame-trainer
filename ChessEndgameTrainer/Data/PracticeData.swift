import Foundation
import Combine
import SwiftData

enum PracticeMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case practice = "自由練習"
    case moves = "限步"
    case timed = "限時"
    case both = "限步＋限時"
    var id: Self { self }
}

struct PracticeSetup: Hashable, Codable, Sendable {
    let lesson: Lesson
    var mode: PracticeMode = .practice
    var seconds: Int? = nil

    var moveLimit: Int? {
        mode == .moves || mode == .both ? lesson.verifiedLimit : nil
    }
    var timeLimit: Int? { mode == .timed || mode == .both ? seconds : nil }
    var targetMoves: Int? { moveLimit ?? lesson.verifiedLimit }
}

enum Outcome: String, Codable, Sendable {
    case success, draw, failed
    var name: String {
        switch self {
        case .success: "將死成功"
        case .draw: "和局"
        case .failed: "目標未達成"
        }
    }
    var symbol: String {
        switch self {
        case .success: "checkmark.seal"
        case .draw: "equal.circle"
        case .failed: "flag"
        }
    }
}

struct GameResult: Codable, Equatable, Sendable {
    let outcome: Outcome
    let detail: String
}

struct DraftSession: Codable, Sendable {
    let version: Int
    var id: UUID
    let setup: PracticeSetup
    var positions: [Position]
    var moves: [Move]
    var hints: Int
    var seconds: Double
    var startedAt: Date

    init(setup: PracticeSetup, position: Position) {
        self.version = 1
        self.id = UUID()
        self.setup = setup
        self.positions = [position]
        self.moves = []
        self.hints = 0
        self.seconds = 0
        self.startedAt = .now
    }
}

@Model
final class Attempt {
    @Attribute(.unique) var id: UUID
    var lessonID: String?
    var title: String
    var course: String?
    var mode: String
    var initialFEN: String
    var outcomeCode: String
    var detail: String
    var playerMoves: Int
    var hintCount: Int
    var elapsedSeconds: Int
    var startedAt: Date
    var finishedAt: Date
    var moveData: Data

    var outcome: Outcome { Outcome(rawValue: outcomeCode) ?? .failed }
    var moves: [Move] { (try? JSONDecoder().decode([Move].self, from: moveData)) ?? [] }

    init(draft: DraftSession, result: GameResult, playerMoves: Int) throws {
        id = draft.id
        lessonID = draft.setup.lesson.course == nil ? nil : draft.setup.lesson.id
        title = draft.setup.lesson.title
        course = draft.setup.lesson.course?.rawValue
        mode = draft.setup.mode.rawValue
        initialFEN = draft.setup.lesson.fen
        outcomeCode = result.outcome.rawValue
        detail = result.detail
        self.playerMoves = playerMoves
        hintCount = draft.hints
        elapsedSeconds = Int(draft.seconds)
        startedAt = draft.startedAt
        finishedAt = .now
        moveData = try JSONEncoder().encode(draft.moves)
    }
}

@MainActor
protocol AttemptRepository {
    func record(_ draft: DraftSession, result: GameResult, playerMoves: Int) throws
    func clear() throws
}

@MainActor
struct LocalAttempts: AttemptRepository {
    let context: ModelContext

    func record(_ draft: DraftSession, result: GameResult, playerMoves: Int) throws {
        let id = draft.id
        var query = FetchDescriptor<Attempt>(predicate: #Predicate<Attempt> { $0.id == id })
        query.fetchLimit = 1
        guard try context.fetch(query).isEmpty else { return }
        let attempt = try Attempt(draft: draft, result: result, playerMoves: playerMoves)
        context.insert(attempt)
        do { try context.save() }
        catch { context.rollback(); throw error }
    }

    func clear() throws {
        do {
            try context.delete(model: Attempt.self)
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }
}

@MainActor
final class DraftStore: ObservableObject {
    @Published private(set) var current: DraftSession?
    @Published var error: String?
    private let url: URL

    init(url: URL = URL.applicationSupportDirectory.appending(path: "endgame-session-v1.json")) {
        self.url = url
        do {
            let data = try Data(contentsOf: url)
            let draft = try JSONDecoder().decode(DraftSession.self, from: data)
            guard draft.version == 1, let first = draft.setup.lesson.position,
                  draft.positions.first == first, draft.positions.count == draft.moves.count + 1,
                  draft.seconds.isFinite, draft.seconds >= 0, draft.hints >= 0 else {
                throw CocoaError(.fileReadCorruptFile)
            }
            var position = first
            for (move, next) in zip(draft.moves, draft.positions.dropFirst()) {
                guard position.applying(move) == next else { throw CocoaError(.fileReadCorruptFile) }
                position = next
            }
            current = draft
        } catch let e as CocoaError where e.code == .fileReadNoSuchFile {
            // No practice has been started.
        } catch {
            self.error = "無法讀取上次練習。原始檔案已保留。\n" + error.localizedDescription
        }
    }

    @discardableResult
    func save(_ draft: DraftSession) -> Bool {
        do {
            if current == nil, FileManager.default.fileExists(atPath: url.path) {
                let backup = url.deletingLastPathComponent().appending(path: "endgame-recovery-\(UUID().uuidString).json")
                try FileManager.default.copyItem(at: url, to: backup)
            }
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try JSONEncoder().encode(draft).write(to: url, options: .atomic)
            current = draft
            return true
        } catch {
            self.error = "無法儲存未完成練習。\n" + error.localizedDescription
            return false
        }
    }

    func remove(id: UUID) {
        guard current?.id == id else { return }
        do {
            try FileManager.default.removeItem(at: url)
            current = nil
        } catch {
            self.error = "無法清除已完成的草稿。\n" + error.localizedDescription
        }
    }
}
