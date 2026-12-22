import SwiftUI
import SwiftData

struct SettingsView: View {
    @AppStorage("training.theme") private var theme: ThemeChoice = .system
    @AppStorage("training.orientation") private var orientation: Side = .white
    @AppStorage("training.haptics") private var haptics = true
    @Environment(\.modelContext) private var context
    @Environment(\.colorScheme) private var scheme
    @State private var confirm = false
    @State private var error: String?

    var body: some View {
        Form {
            Section("顯示與觸覺") {
                Picker("外觀", selection: $theme) {
                    ForEach(ThemeChoice.allCases) { Text($0.rawValue).tag($0) }
                }
                .accessibilityIdentifier("settings.theme")
                Picker("預設棋盤視角", selection: $orientation) {
                    ForEach(Side.allCases, id: \.self) { Text($0.name).tag($0) }
                }
                Toggle("落子觸覺回饋", isOn: $haptics)
            }
            Section("訓練規則") {
                Text("三次重複或 50 回合未吃子、未移兵時，訓練會自動判和。將死優先判定。")
                    .foregroundStyle(.secondary)
                Text("基本局面最短將死以半步顯示。只有可核對的求解表才會提供距離。")
                    .foregroundStyle(.secondary)
            }
            Section("關於") {
                LabeledContent("殘局研究室", value: "1.0")
                Text("離線運作。本機保存成績、設定和未完成棋局。棋子由程式繪製，無第三方引擎。")
                    .foregroundStyle(.secondary)
            }
            Section("本機資料") {
                Button("清除練習紀錄", role: .destructive) { confirm = true }
                    .accessibilityIdentifier("settings.clear")
            }
        }
        .scrollContentBackground(.hidden)
        .background(Palette(dark: scheme == .dark).canvas.ignoresSafeArea())
        .navigationTitle("設定")
        .alert("清除所有已完成的練習紀錄？", isPresented: $confirm) {
            Button("清除紀錄", role: .destructive) {
                do { try LocalAttempts(context: context).clear() }
                catch { self.error = error.localizedDescription }
            }
            Button("取消", role: .cancel) {}
                .accessibilityIdentifier("settings.cancelClear")
        } message: { Text("這會清除歷史紀錄與統計，並保留未完成棋局。") }
        .alert("無法清除紀錄", isPresented: Binding(get: { error != nil }, set: { if !$0 { error = nil } })) {
            Button("好", role: .cancel) {}
        } message: { Text(error ?? "") }
    }
}
