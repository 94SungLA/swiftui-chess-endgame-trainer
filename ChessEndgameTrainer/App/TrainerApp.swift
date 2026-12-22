import SwiftUI
import SwiftData
import TipKit
import GoogleSignIn

@main
struct TrainerApp: App {
    @AppStorage("training.theme") private var theme: ThemeChoice = .system
    @AppStorage("training.language") private var language: AppLanguage = .system
    @StateObject private var account = GoogleAccount()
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
                AccountWorkspace(profileID: account.profile?.identifier, guestContainer: container,
                                 testFolder: Self.testFolder)
                    .id(account.profile?.identifier)
                    .environmentObject(account)
                    .environment(\.locale, language.locale)
                    .onOpenURL { _ = GIDSignIn.sharedInstance.handle($0) }
                    .task { await account.restore() }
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
                    description: Text(language.locale.appText(loadError ?? "無法開啟本機資料庫。") + "\n" + language.locale.appText("原始資料已保留。")))
                    .environment(\.locale, language.locale)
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

private struct AccountWorkspace: View {
    private let draftURL: URL
    @State private var store: Result<ModelContainer, Error>?
    private let guestContainer: ModelContainer
    private let profileID: String?

    init(profileID: String?, guestContainer: ModelContainer, testFolder: URL?) {
        self.profileID = profileID
        self.guestContainer = guestContainer
        if let profileID {
            let folder = (testFolder ?? URL.applicationSupportDirectory)
                .appending(path: "Google").appending(path: profileID)
            draftURL = folder.appending(path: "draft.json")
        } else {
            draftURL = testFolder?.appending(path: "draft.json")
                ?? URL.applicationSupportDirectory.appending(path: "endgame-session-v1.json")
        }
    }

    var body: some View {
        switch store {
        case .some(.success(let container)):
            RootView(draftURL: draftURL).modelContainer(container)
        case .some(.failure):
            ContentUnavailableView {
                Label("無法開啟帳號資料", systemImage: "externaldrive.badge.exclamationmark")
            } actions: {
                ReturnToGuestButton()
            }
        case nil:
            ProgressView().task { load() }
        }
    }

    private func load() {
        guard store == nil else { return }
        guard profileID != nil else {
            store = .success(guestContainer)
            return
        }
        store = Result {
            let folder = draftURL.deletingLastPathComponent()
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let config = ModelConfiguration(url: folder.appending(path: "attempts.store"), cloudKitDatabase: .none)
            return try ModelContainer(for: Attempt.self, configurations: config)
        }
    }
}

private struct ReturnToGuestButton: View {
    @EnvironmentObject private var account: GoogleAccount
    var body: some View {
        Button("登出 Google") { account.signOut() }
    }
}
