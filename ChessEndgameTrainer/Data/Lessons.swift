import Foundation

enum Course: String, CaseIterable, Identifiable, Codable, Sendable {
    case rook, queen, pawn, bishops
    var id: Self { self }
    var abbreviation: String {
        switch self {
        case .rook: "KRK"
        case .queen: "KQK"
        case .pawn: "KPK"
        case .bishops: "KBBK"
        }
    }
    var title: String {
        switch self {
        case .rook: "王車對王"
        case .queen: "王后對王"
        case .pawn: "王兵對王"
        case .bishops: "雙象對王"
        }
    }
    var focus: String {
        switch self {
        case .rook: "用車切斷路線，讓王封住逃格。"
        case .queen: "縮小黑王的範圍，同時避免逼和。"
        case .pawn: "用王控制關鍵格，護送兵到底線。"
        case .bishops: "讓兩隻象控制不同顏色的逃格。"
        }
    }
    var tips: [String] {
        switch self {
        case .rook: ["先用車封住一整條橫列或直行。", "王靠近前，讓車離黑王至少兩格。", "把黑王推到邊線後，用王封住相鄰逃格。"]
        case .queen: ["先用后縮小黑王的活動區域。", "黑王快到角落時，留一個合法逃格。", "用己王保護皇后或控制最後的逃格。"]
        case .pawn: ["王應走在兵前方，控制升變路線。", "比較兩王距離與誰先走，再決定推兵。", "升變前留意逼和，必要時試試不同棋子。"]
        case .bishops: ["分別用兩隻象控制深格、淺格。", "用己方的王封住靠近邊角的逃格。"]
        }
    }

    var lessons: [Lesson] { Lesson.catalog.filter { $0.course == self } }
}

struct Lesson: Identifiable, Hashable, Codable, Sendable {
    let id: String
    let course: Course?
    let title: String
    let difficulty: String
    let fen: String
    let instruction: String
    let verifiedLimit: Int?
    let player: Side

    var position: Position? { try? FEN.parse(fen) }
    var objective: String {
        if let verifiedLimit { return "\(verifiedLimit) 步內將死 · \(player.name)執棋" }
        return "將死對方國王 · \(player.name)執棋"
    }

    private static func make(_ course: Course, _ n: Int, _ title: String, _ difficulty: String,
                             _ fen: String, _ instruction: String, limit: Int? = nil) -> Self {
        Lesson(id: "\(course.rawValue)-\(n)", course: course, title: title, difficulty: difficulty,
               fen: fen, instruction: instruction, verifiedLimit: limit, player: .white)
    }

    static let catalog: [Self] = [
        make(.rook, 1, "封住最後一列", "入門", "k7/2K5/8/8/8/8/8/1R6 w - - 0 1",
             "白王已控制 b7 和 b8。試著從 a 線發動最後一次將軍。", limit: 1),
        make(.rook, 2, "車與王的交接", "基礎", "4k3/8/5K2/8/3R4/8/8/8 w - - 0 1",
             "白王已靠近黑王。讓車繼續控制 d 線，等黑王移動後再封住邊線。", limit: 2),
        make(.rook, 3, "接管第七列", "基礎", "2k5/4R3/8/2K5/8/8/8/8 w - - 0 1",
             "白車已切斷第七列。保持限制，讓白王走到能支援將死的位置。"),
        make(.rook, 4, "把空間一分為二", "進階", "8/3k4/8/3K4/8/4R3/8/8 w - - 0 1",
             "想想白車放在哪一列最能限制黑王，再用白王靠近。"),
        make(.rook, 5, "從側面收網", "進階", "8/4k3/1R6/8/3K4/8/8/8 w - - 0 1",
             "用車保持距離，讓白王站到黑王通往中央的路上。"),
        make(.queen, 1, "角落的最後一格", "入門", "k1K5/8/5Q2/8/8/8/8/8 w - - 0 1",
             "白王封住相鄰的格子。找一個能直接讓黑王無路可走的將軍。", limit: 1),
        make(.queen, 2, "黑王還有一格", "基礎", "3k4/Q7/8/2K5/8/8/8/8 w - - 0 1",
             "先留下黑王的合法走法，再用皇后完成包圍。", limit: 2),
        make(.queen, 3, "小心逼和", "基礎", "8/8/1k2K3/3Q4/8/8/8/8 w - - 0 1",
             "皇后能同時限制直線和斜線。每次移動後確認黑王還能走，或已在將軍中。"),
        make(.queen, 4, "斜線縮圈", "進階", "8/8/8/3k4/8/2K5/8/6Q1 w - - 0 1",
             "先用后畫出界線，別急著連續將軍。留空間讓己王跟上。"),
        make(.queen, 5, "反方向逼王", "進階", "8/8/8/3k4/8/8/7Q/2K5 w - - 0 1",
             "黑王在中央。用后的長距離控制重新分隔棋盤。"),
        make(.pawn, 1, "最後一步升變", "入門", "k7/6P1/2K5/8/8/8/8/8 w - - 0 1",
             "推兵到 g8，觀察升變後的攻擊方向與黑王逃格。"),
        make(.pawn, 2, "王先站上關鍵格", "基礎", "k7/8/2K5/3P4/8/8/8/8 w - - 0 1",
             "保持王對兵的支援，同時讓黑王遠離升變路線。"),
        make(.pawn, 3, "王兵並進", "進階", "8/8/1k2K3/3P4/8/8/8/8 w - - 0 1",
             "先衡量黑王能否接近兵。比較王步和兵步能控制哪些格。"),
        make(.bishops, 1, "雙象封角", "基礎", "k7/2K5/1B6/8/8/8/8/1B6 w - - 0 1",
             "觀察兩隻象各自的斜線。找出能將軍而且封住 a7 的一步。"),
        make(.bishops, 2, "斜線交錯", "基礎", "7k/5K2/6B1/8/8/8/8/4B3 w - - 0 1",
             "將兩條斜線用在不同逃格，並用己王控制黑王身旁的格。"),
    ]
}
