import SwiftUI

struct CustomPositionView: View {
    @Environment(\.locale) private var locale
    @State private var input = Course.rook.lessons[0].fen
    @State private var position = Course.rook.lessons[0].position!
    @State private var player = Side.white
    @State private var paintSide = Side.white
    @State private var piece = Kind.king
    @State private var erase = false
    @State private var issue: String?
    @State private var setup: PracticeSetup?
    @FocusState private var fieldFocused: Bool

    var body: some View {
        Page {
            Text("自訂棋局").font(.largeTitle.bold())
            Text("可練習王車、王后、王兵、異色雙象對王，也可檢查雙王和局。")
                .foregroundStyle(.secondary)
            Panel {
                Text("輸入 FEN").font(.headline)
                TextField("棋局 FEN", text: $input, axis: .vertical)
                    .font(.subheadline.monospaced())
                    .lineLimit(2...5)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .textFieldStyle(.roundedBorder)
                    .focused($fieldFocused)
                    .accessibilityIdentifier("custom.fen")
                Button("驗證並匯入", action: importPosition)
                    .buttonStyle(ActionStyle(primary: false))
                    .accessibilityIdentifier("custom.import")
                Button("套用王車範例") {
                    input = Course.rook.lessons[0].fen
                    importPosition()
                }
                .frame(minHeight: 44)
                ShareLink(item: FEN.encode(position)) { Label("匯出棋盤 FEN", systemImage: "square.and.arrow.up") }
                    .frame(minHeight: 44)
            }
            if let issue { Text(locale.resultText(issue)).foregroundStyle(.red).accessibilityIdentifier("custom.error") }
            BoardView(position: position, onTap: paint).frame(maxWidth: 380).frame(maxWidth: .infinity)
            Panel {
                Picker("行棋方", selection: Binding(
                    get: { position.turn },
                    set: { side in position.turn = side; syncBoard() }
                )) {
                    ForEach(Side.allCases, id: \.self) { Text(LocalizedStringKey($0.name)).tag($0) }
                }
                Picker("玩家控制", selection: $player) {
                    ForEach(Side.allCases, id: \.self) { Text(LocalizedStringKey($0.name)).tag($0) }
                }
                Picker("放置棋子顏色", selection: $paintSide) {
                    ForEach(Side.allCases, id: \.self) { Text(LocalizedStringKey($0.name)).tag($0) }
                }
                Picker("棋子", selection: $piece) {
                    ForEach(Kind.allCases, id: \.self) { Text(LocalizedStringKey($0.name)).tag($0) }
                }
                Toggle("移除所點格的棋子", isOn: $erase)
            }
            Button("驗證並開始", action: start).buttonStyle(ActionStyle())
                .accessibilityIdentifier("custom.start")
        }
        .navigationTitle("自訂")
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(item: $setup) { item in
            PracticeDestination(setup: item) {}
        }
    }

    private func paint(_ square: Square) {
        position[square] = erase ? nil : Piece(kind: piece, side: paintSide)
        syncBoard()
    }

    private func syncBoard() {
        position.castling = []
        position.enPassant = nil
        position.halfmove = 0
        position.fullmove = 1
        input = FEN.encode(position)
        issue = nil
    }

    private func importPosition() {
        fieldFocused = false
        do {
            let candidate = try FEN.parse(input)
            try validate(candidate, player: nil)
            position = candidate
            if let stronger = candidate.board.compactMap({ $0 }).first(where: { $0.kind != .king })?.side {
                player = stronger
            }
            input = FEN.encode(candidate)
            issue = nil
        } catch { issue = error.localizedDescription }
    }

    private func start() {
        fieldFocused = false
        do {
            let candidate = try FEN.parse(input)
            try validate(candidate, player: player)
            let lesson = Lesson(id: UUID().uuidString, course: nil, title: "自訂棋局", difficulty: "自訂",
                                fen: FEN.encode(candidate), instruction: "用己方的王支援子力，留意將軍與逼和。",
                                verifiedLimit: nil, player: player)
            issue = nil
            setup = PracticeSetup(lesson: lesson)
        } catch { issue = error.localizedDescription }
    }

    private func validate(_ candidate: Position, player: Side?) throws {
        let extras = candidate.board.enumerated().compactMap { i, cell -> (Square, Piece)? in
            guard let cell, cell.kind != .king else { return nil }
            return (Square(i), cell)
        }
        if let player, extras.contains(where: { $0.1.side != player }) { throw CustomIssue.player }
        guard candidate.castling.isEmpty, candidate.enPassant == nil else { throw CustomIssue.material }
        if extras.isEmpty { return }
        if extras.count == 1, TableIndex.kinds.contains(extras[0].1.kind) { return }
        if extras.count == 2, extras.allSatisfy({ $0.1.kind == .bishop }),
           extras[0].1.side == extras[1].1.side, extras[0].0.isLight != extras[1].0.isLight { return }
        throw CustomIssue.material
    }
}

private enum CustomIssue: String, LocalizedError {
    case material = "目前僅訓練王車、王后、王兵、異色雙象對王，以及雙王。請調整子力並移除易位或過路兵標記。"
    case player = "請選擇持有額外子力的一方作為玩家。"
    var errorDescription: String? { rawValue }
}
