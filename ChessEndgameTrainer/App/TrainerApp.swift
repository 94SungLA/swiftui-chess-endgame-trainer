import SwiftUI
import SwiftData
import TipKit

@main
struct TrainerApp: App {
    @AppStorage("training.theme") private var theme: ThemeChoice = .system
    @State private var loadError: String?
    @State private var tipsAvailable = false
    private let container: ModelContainer?

    init() {
        do {
            let config: ModelConfiguration
            if let folder = Self.testFolder {
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                config = ModelConfiguration(url: folder.appending(path: "attempts.store"), cloudKitDatabase: .none)
            } else {
                config = ModelConfiguration(cloudKitDatabase: .none)
            }
            container = try ModelContainer(for: Attempt.self, configurations: config)
        } catch {
            container = nil
            _loadError = State(initialValue: error.localizedDescription)
        }
    }

    private static var testFolder: URL? {
        #if DEBUG
        return ProcessInfo.processInfo.environment["ENDGAME_UI_RUN"].flatMap { UUID(uuidString: $0) }
            .map { URL.applicationSupportDirectory.appending(path: "UITests/\($0.uuidString)") }
        #else
        return nil
        #endif
    }

    var body: some Scene {
        WindowGroup {
            if let container {
                RootView(draftURL: Self.testFolder?.appending(path: "draft.json")
                             ?? URL.applicationSupportDirectory.appending(path: "endgame-session-v1.json"))
                    .modelContainer(container)
                    .preferredColorScheme(theme.scheme)
                    .environment(\.practiceTipsAvailable, tipsAvailable)
                    .task {
                        guard !tipsAvailable else { return }
                        do {
                            let location: Tips.ConfigurationOption.DatastoreLocation
                            if let folder = Self.testFolder {
                                location = .url(folder.appending(path: "tips.store"))
                            } else {
                                location = .applicationDefault
                            }
                            try Tips.configure([.datastoreLocation(location)])
                            tipsAvailable = true
                        } catch {
                            // TipKit is optional; chess training remains usable without its store.
                        }
                    }
            } else {
                ContentUnavailableView("無法開啟練習紀錄", systemImage: "externaldrive.badge.exclamationmark",
                    description: Text((loadError ?? "無法開啟本機資料庫。") + "\n原始資料已保留。"))
            }
        }
    }
}

enum ThemeChoice: String, CaseIterable, Identifiable {
    case system = "跟隨系統"
    case dark = "深色"
    case light = "淺色"
    var id: Self { self }
    var scheme: ColorScheme? {
        switch self {
        case .system: nil
        case .dark: .dark
        case .light: .light
        }
    }
}
