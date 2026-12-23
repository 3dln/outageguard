import Foundation
import OutageGuardCore

enum L10n {
    static var language: AppLanguage = .system

    static func resolvedLanguage() -> AppLanguage {
        switch language {
        case .en, .fa:
            return language
        case .system:
            let code = Locale.current.language.languageCode?.identifier ?? "en"
            return code.hasPrefix("fa") ? .fa : .en
        }
    }

    static var isRTL: Bool { resolvedLanguage() == .fa }

    static func t(_ key: String) -> String {
        let lang = resolvedLanguage().rawValue
        if let path = Bundle.module.path(forResource: lang, ofType: "lproj"),
           let bundle = Bundle(path: path) {
            let value = bundle.localizedString(forKey: key, value: nil, table: nil)
            if value != key { return value }
        }
        if let path = Bundle.module.path(forResource: "en", ofType: "lproj"),
           let bundle = Bundle(path: path) {
            return bundle.localizedString(forKey: key, value: key, table: nil)
        }
        return key
    }
}
