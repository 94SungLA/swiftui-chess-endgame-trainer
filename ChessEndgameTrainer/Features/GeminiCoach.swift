import Foundation
import Security
import SwiftUI

enum GeminiKey {
    private static var identifier: [String: Any] {
        var service = "tw.edu.swiftui.chessendgametrainer.gemini"
        #if DEBUG
        if let run = ProcessInfo.processInfo.environment["ENDGAME_GEMINI_TEST_NAMESPACE"],
           let id = UUID(uuidString: run) {
            service += ".uitest." + id.uuidString
        }
        #endif
        return [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: "api-key"
        ]
    }

    static func read() -> String? {
        var value: CFTypeRef?
        var query = identifier
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        guard SecItemCopyMatching(query as CFDictionary, &value) == errSecSuccess,
              let data = value as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func save(_ key: String) throws {
        let data = Data(key.utf8)
        let status = SecItemUpdate(identifier as CFDictionary, [kSecValueData: data] as CFDictionary)
        if status == errSecItemNotFound {
            var item = identifier
            item[kSecValueData as String] = data
            item[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
            guard SecItemAdd(item as CFDictionary, nil) == errSecSuccess else { throw CocoaError(.fileWriteUnknown) }
        } else if status != errSecSuccess {
            throw CocoaError(.fileWriteUnknown)
        }
    }

    static func remove() throws {
        let status = SecItemDelete(identifier as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else { throw CocoaError(.fileWriteUnknown) }
    }
}

struct GeminiCoach {
    enum Failure: Error {
        case unauthorized, rateLimited, noText, unavailable
        var message: LocalizedStringKey {
            switch self {
            case .unauthorized: "Gemini 拒絕了 API 金鑰。請在設定中檢查。"
            case .rateLimited: "已達 Gemini 用量限制，請稍後再試。"
            case .noText: "Gemini 沒有傳回文字講解。"
            case .unavailable: "無法連線到 Gemini，請稍後再試。"
            }
        }
    }

    private struct Part: Codable {
        let text: String?
        let thought: Bool?
        init(text: String) { self.text = text; self.thought = nil }
    }

    private struct Content: Codable { let parts: [Part] }
    private struct Request: Encodable {
        struct Config: Encodable { let maxOutputTokens = 700 }
        let contents: [Content]
        let generationConfig = Config()
    }

    private struct Response: Decodable {
        struct Candidate: Decodable { let content: Content? }
        let candidates: [Candidate]?
    }

    func explain(position: Position, move: Move, key: String, english: Bool) async throws -> String {
        let endpoint = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/gemini-3.5-flash-lite:generateContent")!
        let next = position.applying(move)
        let replies = next.map { Rules.legalMoves($0).count } ?? 0
        let isCheck = next.map { Rules.inCheck($0.turn, in: $0) } ?? false
        let prompt = """
        You are a chess endgame tutor. Explain only the move verified by the chess engine. Use at most 80 words,
        in \(english ? "English" : "Traditional Chinese (Taiwan)"). Describe what the move does, using the given facts.
        Do not invent variations or suggest a different move. Return plain text.
        FEN: \(FEN.encode(position))
        Verified move: \(position.notation(for: move))
        Gives check: \(isCheck). Legal replies after the move: \(replies).
        """
        var request = URLRequest(url: endpoint, timeoutInterval: 25)
        request.httpMethod = "POST"
        request.setValue(key, forHTTPHeaderField: "x-goog-api-key")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(Request(contents: [Content(parts: [Part(text: prompt)])]))
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw Failure.unavailable }
        switch http.statusCode {
        case 200: break
        case 400, 401, 403: throw Failure.unauthorized
        case 429: throw Failure.rateLimited
        default: throw Failure.unavailable
        }
        let payload = try JSONDecoder().decode(Response.self, from: data)
        let text = payload.candidates?.first?.content?.parts
            .filter { $0.thought != true }.compactMap(\.text).joined(separator: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard let text, !text.isEmpty else { throw Failure.noText }
        return text
    }
}

struct GeminiHintExplanation: View {
    @ObservedObject var model: PracticeModel
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    @State private var explanation: String?
    @State private var failure: LocalizedStringKey?
    @State private var retry = 0

    var body: some View {
        NavigationStack {
            Page {
                if GeminiKey.read() == nil {
                    Text("請先在設定中儲存 Gemini API 金鑰。")
                        .accessibilityIdentifier("gemini.error")
                } else if let explanation {
                    Text(explanation).accessibilityIdentifier("gemini.response")
                } else if let failure {
                    Text(failure).accessibilityIdentifier("gemini.error")
                    Button("重試") {
                        self.failure = nil
                        if model.hint == nil { model.requestHint() }
                        retry += 1
                    }
                    .buttonStyle(ActionStyle(primary: false))
                } else if model.hintBusy || model.hint != nil {
                    ProgressView("Gemini 正在講解")
                } else {
                    Text("目前沒有可講解的建議走法。")
                }
                Text("只在你要求時傳送棋局與建議走法給 Google。")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            .navigationTitle("Gemini 棋局教練")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                        .accessibilityIdentifier("gemini.done")
                }
            }
        }
        .task(id: RequestID(move: model.hint?.move, retry: retry)) {
            guard let key = GeminiKey.read(), let move = model.hint?.move else { return }
            do {
                explanation = try await GeminiCoach().explain(position: model.position, move: move,
                                                               key: key, english: locale.usesEnglish)
            } catch {
                guard !Task.isCancelled else { return }
                failure = (error as? GeminiCoach.Failure ?? .unavailable).message
            }
        }
    }

    private struct RequestID: Equatable {
        let move: Move?
        let retry: Int
    }
}

struct GeminiSettings: View {
    @State private var key = {
        #if DEBUG
        if ProcessInfo.processInfo.environment["ENDGAME_GEMINI_PREFILL_TEST_FIELD"] == "1" {
            let url = URL.applicationSupportDirectory.appending(path: "gemini-ui-test.key")
            return (try? String(contentsOf: url, encoding: .utf8)) ?? ""
        }
        #endif
        return ""
    }()
    @State private var hasKey = GeminiKey.read() != nil
    @State private var showError = false

    var body: some View {
        Section {
            SecureField("Gemini API 金鑰", text: $key)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .accessibilityIdentifier("gemini.key")
            Button("儲存金鑰") {
                do {
                    try GeminiKey.save(key.trimmingCharacters(in: .whitespacesAndNewlines))
                    key = ""
                    hasKey = true
                } catch { showError = true }
            }
            .disabled(key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            .accessibilityIdentifier("gemini.saveKey")
            if hasKey {
                Label("本機金鑰已設定", systemImage: "checkmark.circle")
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("gemini.keyStored")
                Button("移除金鑰", role: .destructive) {
                    do {
                        try GeminiKey.remove()
                        key = ""
                        hasKey = GeminiKey.read() != nil
                    } catch { showError = true }
                }
                .accessibilityIdentifier("gemini.removeKey")
            }
        } header: {
            Text("Gemini 棋局教練")
        } footer: {
            Text("在練習棋盤下方開啟 Gemini 講解。金鑰儲存在此裝置的鑰匙圈。")
        }
        .alert("無法更新鑰匙圈", isPresented: $showError) {
            Button("好", role: .cancel) {}
        }
    }
}
