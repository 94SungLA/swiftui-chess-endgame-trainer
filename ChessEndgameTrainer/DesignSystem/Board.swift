import SwiftUI

struct BoardView: View {
    @Environment(\.locale) private var locale
    let position: Position
    var orientation: Side = .white
    var coordinates = true
    var selection: Square? = nil
    var targets: Set<Square> = []
    var lastMove: Move? = nil
    var hint: Move? = nil
    var onTap: ((Square) -> Void)? = nil
    var onDrag: ((Square, Square) -> Void)? = nil

    var body: some View {
        let checked = coordinates && Rules.inCheck(position.turn, in: position) ? position.king(position.turn) : nil
        if coordinates {
            VStack(spacing: 4) {
                HStack(spacing: 5) {
                    VStack(spacing: 0) {
                        ForEach(0..<8) { row in
                            Text(String(Square.display(row: row, column: 0, orientation: orientation).rank + 1))
                                .frame(maxHeight: .infinity)
                        }
                    }
                    .frame(width: 13)
                    .accessibilityHidden(true)
                    grid(checked: checked)
                }
                HStack(spacing: 0) {
                    ForEach(0..<8) { col in
                        Text(String(Square.display(row: 7, column: col, orientation: orientation).name.prefix(1)))
                            .frame(maxWidth: .infinity)
                    }
                }
                .padding(.leading, 18)
                .accessibilityHidden(true)
            }
            .font(.system(size: 10, weight: .semibold, design: .monospaced))
            .foregroundStyle(.secondary)
        } else {
            grid(checked: nil)
                .accessibilityHidden(true)
        }
    }

    private func grid(checked: Square?) -> some View {
        GeometryReader { proxy in
            let size = proxy.size.width / 8
            VStack(spacing: 0) {
                ForEach(0..<8) { row in
                    HStack(spacing: 0) {
                        ForEach(0..<8) { column in
                            let square = Square.display(row: row, column: column, orientation: orientation)
                            let visuals = cell(square, check: checked == square, size: size)
                            if let onTap {
                                Button { onTap(square) } label: { visuals }
                                    .buttonStyle(.plain)
                                    .accessibilityLabel(Text("\(square.name), \(pieceLabel(at: square))"))
                                    .accessibilityValue(Text(LocalizedStringKey(accessibility(square, check: checked == square))))
                                    .accessibilityAddTraits(selection == square ? .isSelected : [])
                                    .accessibilityIdentifier("square-\(square.name)")
                                    .simultaneousGesture(
                                        DragGesture(minimumDistance: 12, coordinateSpace: .named("board-grid"))
                                            .onEnded { value in
                                                if let target = displaySquare(at: value.location, unit: size) {
                                                    onDrag?(square, target)
                                                }
                                            },
                                        including: onDrag != nil && position[square]?.side == position.turn ? .all : .none
                                    )
                            } else { visuals }
                        }
                    }
                }
            }
            .coordinateSpace(name: "board-grid")

        }
        .aspectRatio(1, contentMode: .fit)
        .clipShape(.rect(cornerRadius: coordinates ? 7 : 4))
        .overlay { RoundedRectangle(cornerRadius: coordinates ? 7 : 4).strokeBorder(.black.opacity(0.18)).allowsHitTesting(false) }
    }

    private func displaySquare(at point: CGPoint, unit: CGFloat) -> Square? {
        guard unit > 0, point.x >= 0, point.y >= 0, point.x < unit * 8, point.y < unit * 8 else { return nil }
        return Square.display(row: Int(point.y / unit), column: Int(point.x / unit), orientation: orientation)
    }

    private func pieceLabel(at square: Square) -> String {
        guard let piece = position[square] else { return locale.appText("空格") }
        return [locale.appText(piece.side.name), locale.appText(piece.kind.name)]
            .joined(separator: locale.usesEnglish ? " " : "")
    }

    private func accessibility(_ square: Square, check: Bool) -> String {
        if check { return "被將軍" }
        if hint?.from == square { return "提示起點" }
        if hint?.to == square { return "提示終點" }
        if targets.contains(square) { return "合法目的格" }
        if selection == square { return "已選取" }
        if lastMove?.to == square { return "上一手終點" }
        return ""
    }

    private func cell(_ square: Square, check: Bool, size: CGFloat) -> some View {
        let occupied = position[square] != nil
        let marked = hint?.from == square || hint?.to == square
        return ZStack {
            square.isLight ? Palette.lightSquare : Palette.darkSquare
            if lastMove?.from == square || lastMove?.to == square {
                Color(hex: 0xC5A94B).opacity(0.44)
            }
            if let piece = position[square] {
                ChessGlyph(piece: piece).padding(size * 0.11)
            }
            if targets.contains(square) {
                if occupied { Circle().strokeBorder(Color(hex: 0x193F35).opacity(0.85), lineWidth: 3).padding(3) }
                else { Circle().fill(Color(hex: 0x193F35).opacity(0.77)).frame(width: size * 0.24, height: size * 0.24) }
            }
            if check || selection == square || marked {
                Rectangle()
                    .strokeBorder(check ? Color(hex: 0x9A251D) : marked ? Color(hex: 0xEBC75A) : Color(hex: 0x0A3A30), lineWidth: 3)
                if marked {
                    Image(systemName: hint?.from == square ? "circle.fill" : "arrow.down.right")
                        .font(.system(size: size * 0.23, weight: .heavy))
                        .foregroundStyle(Color(hex: 0x402B0D))
                        .padding(2)
                        .background(Color(hex: 0xF4DA7F), in: RoundedRectangle(cornerRadius: 3))
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                }
            }
        }
        .frame(width: size, height: size)
        .contentShape(Rectangle())
    }
}

struct ChessGlyph: View {
    let piece: Piece

    var body: some View {
        Canvas { context, size in
            var ctx = context
            ctx.scaleBy(x: size.width / 40, y: size.height / 40)
            let fill = piece.side == .white ? Color(hex: 0xFFFAED) : Color(hex: 0x202B34)
            let edge = piece.side == .white ? Color(hex: 0x25312F) : Color(hex: 0xE4ECDD)
            let outline = silhouette
            ctx.fill(outline, with: .color(fill))
            ctx.stroke(outline, with: .color(edge), style: StrokeStyle(lineWidth: 1.7, lineCap: .round, lineJoin: .round))
            let base = Path { p in
                p.move(to: .init(x: 10, y: 30))
                p.addLine(to: .init(x: 30, y: 30))
            }
            ctx.stroke(base, with: .color(edge), lineWidth: 1.25)
        }
        .accessibilityHidden(true)
    }

    private var silhouette: Path {
        switch piece.kind {
        case .rook:
            polygon([(7,35),(8,30),(13,26),(13,16),(8,12),(8,5),(14,5),(14,10),(17,10),(17,5),(23,5),(23,10),(26,10),(26,5),(32,5),(32,12),(27,16),(27,26),(32,30),(33,35)])
        case .king:
            polygon([(7,35),(9,29),(14,25),(9,15),(13,11),(18,13),(18,8),(14,8),(14,5),(18,5),(18,2),(22,2),(22,5),(26,5),(26,8),(22,8),(22,13),(27,11),(31,15),(26,25),(31,29),(33,35)])
        case .queen:
            polygon([(7,35),(9,29),(13,25),(6,10),(9,8),(15,15),(14,6),(17,5),(20,14),(23,5),(26,6),(25,15),(31,8),(34,10),(27,25),(31,29),(33,35)])
        case .knight:
            polygon([(7,35),(9,28),(15,24),(20,17),(13,20),(7,18),(9,13),(16,8),(17,4),(25,7),(30,12),(31,22),(28,27),(32,30),(33,35)])
        case .bishop:
            Path { p in
                p.move(to: .init(x: 7, y: 35))
                p.addLines([.init(x: 10, y: 29), .init(x: 16, y: 25), .init(x: 12, y: 20)])
                p.addQuadCurve(to: .init(x: 20, y: 4), control: .init(x: 11, y: 13))
                p.addLines([.init(x: 23, y: 7), .init(x: 19, y: 14), .init(x: 22, y: 15), .init(x: 26, y: 11)])
                p.addQuadCurve(to: .init(x: 24, y: 25), control: .init(x: 33, y: 20))
                p.addLines([.init(x: 30, y: 29), .init(x: 33, y: 35)])
                p.closeSubpath()
            }
        case .pawn:
            Path { p in
                p.move(to: .init(x: 8, y: 35))
                p.addLines([.init(x: 10, y: 29), .init(x: 15, y: 25), .init(x: 17, y: 17)])
                p.addCurve(to: .init(x: 23, y: 17), control1: .init(x: 5, y: 4), control2: .init(x: 35, y: 4))
                p.addLines([.init(x: 25, y: 25), .init(x: 30, y: 29), .init(x: 32, y: 35)])
                p.closeSubpath()
            }
        }
    }

    private func polygon(_ points: [(CGFloat, CGFloat)]) -> Path {
        Path { p in
            p.addLines(points.map { CGPoint(x: $0.0, y: $0.1) })
            p.closeSubpath()
        }
    }
}
