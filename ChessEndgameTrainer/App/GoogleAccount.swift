import GoogleSignIn
import OSLog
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
    private let logger = Logger(subsystem: "tw.edu.swiftui.chessendgametrainer", category: "GoogleSignIn")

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
        error = nil
        defer { busy = false }
        do {
            let result = try await GIDSignIn.sharedInstance.signIn(withPresenting: presenter)
            try use(result.user)
        } catch let signInError as NSError {
            if signInError.domain == kGIDSignInErrorDomain
                && signInError.code == GIDSignInError.canceled.rawValue { return }

            let cause = signInError.userInfo[NSUnderlyingErrorKey] as? NSError
            logger.error("Google sign-in failed; domain=\(signInError.domain, privacy: .public), code=\(signInError.code, privacy: .public), cause=\(cause?.domain ?? "none", privacy: .public), causeCode=\(cause?.code ?? 0, privacy: .public)")
            if signInError.domain == kGIDSignInErrorDomain
                && signInError.code == GIDSignInError.keychain.rawValue {
                error = "無法儲存 Google 登入憑證，請檢查 App 簽名與鑰匙圈。"
            } else {
                let code = signInError.code
                error = "Google 登入失敗（代碼 \(code)）。請重試。"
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
