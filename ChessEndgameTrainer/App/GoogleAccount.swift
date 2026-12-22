import GoogleSignIn
import SwiftUI
import UIKit

@MainActor
final class GoogleAccount: ObservableObject {
    struct Profile: Equatable {
        let identifier: String
        let name: String
    }

    @Published private(set) var profile: Profile?
    @Published private(set) var busy = false
    @Published var error: LocalizedStringKey?
    private var restored = false

    var isConfigured: Bool {
        (Bundle.main.object(forInfoDictionaryKey: "GIDClientID") as? String)?
            .hasSuffix(".apps.googleusercontent.com") == true
    }

    func restore() async {
        guard !restored else { return }
        restored = true
        guard isConfigured, GIDSignIn.sharedInstance.hasPreviousSignIn() else { return }
        busy = true
        defer { busy = false }
        do {
            try use(await GIDSignIn.sharedInstance.restorePreviousSignIn())
        } catch {
            self.error = "無法恢復 Google 登入，請重新登入。"
        }
    }

    func signIn(from presenter: UIViewController?) async {
        guard !busy else { return }
        guard isConfigured, let presenter else {
            error = "無法開啟 Google 登入。"
            return
        }
        busy = true
        defer { busy = false }
        do {
            let result = try await GIDSignIn.sharedInstance.signIn(withPresenting: presenter)
            try use(result.user)
        } catch let signInError as NSError {
            if signInError.domain != kGIDSignInErrorDomain
                || signInError.code != GIDSignInError.canceled.rawValue {
                error = "Google 登入失敗，請確認連線後重試。"
            }
        }
    }

    func signOut() {
        GIDSignIn.sharedInstance.signOut()
        profile = nil
        error = nil
    }

    private func use(_ user: GIDGoogleUser) throws {
        guard let id = user.userID, !id.isEmpty, id.allSatisfy({ $0.isASCII && $0.isNumber }) else {
            GIDSignIn.sharedInstance.signOut()
            throw CocoaError(.fileReadCorruptFile)
        }
        profile = Profile(identifier: id, name: user.profile?.name ?? "Google")
    }
}
