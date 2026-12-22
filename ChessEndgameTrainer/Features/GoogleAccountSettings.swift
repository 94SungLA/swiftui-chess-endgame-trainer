import GoogleSignInSwift
import SwiftUI

struct GoogleAccountSettings: View {
    @EnvironmentObject private var account: GoogleAccount
    @State private var presenter: UIViewController?

    var body: some View {
        Section {
            if let profile = account.profile {
                LabeledContent("Google 帳號", value: profile.name)
                    .accessibilityIdentifier("account.profile")
                Button("登出 Google", role: .destructive) { account.signOut() }
                    .accessibilityIdentifier("account.signOut")
            } else {
                Label("訪客模式", systemImage: "person.crop.circle")
                if account.isConfigured {
                    GoogleSignInButton(style: .wide) {
                        Task { await account.signIn(from: presenter) }
                    }
                    .disabled(account.busy)
                    .accessibilityIdentifier("account.signIn")
                }
            }
            if account.busy { ProgressView().accessibilityLabel("正在登入") }
            if let error = account.error { Text(error).font(.footnote).foregroundStyle(.secondary) }
        } header: {
            Text("帳號")
        } footer: {
            Text("Google 帳號與訪客各自保留此裝置上的練習紀錄。")
        }
        .background(SignInPresenter { presenter = $0 }.frame(width: 0, height: 0))
    }
}

private struct SignInPresenter: UIViewControllerRepresentable {
    let receive: (UIViewController) -> Void

    func makeUIViewController(context: Context) -> UIViewController {
        let controller = UIViewController()
        controller.view.isUserInteractionEnabled = false
        DispatchQueue.main.async { receive(controller) }
        return controller
    }

    func updateUIViewController(_ controller: UIViewController, context: Context) {}
}
