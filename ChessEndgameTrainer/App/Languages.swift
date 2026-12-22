import SwiftUI

enum AppLanguage: String, CaseIterable, Identifiable {
    case system, traditionalChinese = "zh-Hant", english = "en"
    var id: Self { self }
    var label: LocalizedStringKey {
        switch self {
        case .system: "跟隨系統"
        case .traditionalChinese: "繁體中文"
        case .english: "English"
        }
    }

    var locale: Locale {
        switch self {
        case .system:
            Locale(identifier: Locale.preferredLanguages.first?.hasPrefix("en") == true ? "en" : "zh-Hant")
        default: Locale(identifier: rawValue)
        }
    }
}

extension Locale {
    var usesEnglish: Bool { language.languageCode?.identifier == "en" }

    func appText(_ key: String) -> String {
        let identifier = usesEnglish ? "en" : "zh-Hant"
        guard let url = Bundle.main.url(forResource: identifier, withExtension: "lproj"),
              let bundle = Bundle(url: url) else { return key }
        return bundle.localizedString(forKey: key, value: key, table: nil)
    }
}

extension Locale {
    func appFormat(_ key: String, _ arguments: CVarArg...) -> String {
        String(format: appText(key), locale: self, arguments: arguments)
    }

    func resultText(_ value: String) -> String {
        if value.contains("\n") {
            let parts = value.split(separator: "\n", maxSplits: 1).map(String.init)
            return parts.map(appText).joined(separator: "\n")
        }
        if let number = value.split(whereSeparator: { !$0.isNumber }).first.flatMap({ Int($0) }) {
            if value.hasPrefix("已將死對方，但超過題目的") {
                return appFormat("已將死對方，但超過題目的 %lld 步目標。", number)
            }
            if value.hasPrefix("已用完 ") {
                return appFormat("已用完 %lld 個玩家步數，尚未將死。", number)
            }
        }
        for side in Side.allCases where value == "\(side.name)封住所有逃格，完成將死。" {
            return appFormat("%@封住所有逃格，完成將死。", appText(side.name))
        }
        return appText(value)
    }
}

extension Lesson {
    func objective(in locale: Locale) -> String {
        let side = locale.appText(player.name)
        if let verifiedLimit { return locale.appFormat("%lld 步內將死 · %@執棋", verifiedLimit, side) }
        return locale.appFormat("將死對方國王 · %@執棋", side)
    }
}
