import SwiftUI
import TipKit

struct FirstMoveTip: Tip {
    var title: Text { Text("先選棋子，再選落點") }
    var message: Text? { Text("圓點是可走的格。需要方向時，可點棋盤下方的「提示」。") }
    var image: Image? { Image(systemName: "hand.tap") }
}

private struct PracticeTipsKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    var practiceTipsAvailable: Bool {
        get { self[PracticeTipsKey.self] }
        set { self[PracticeTipsKey.self] = newValue }
    }
}
