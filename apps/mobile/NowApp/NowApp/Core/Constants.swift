// Общие константы Perkly Now. Backend и ключи Keychain совпадают с Perkly,
// потому что приложение работает с тем же аккаунтом и API.
import Foundation

enum Constants {
    static let productionAPIBaseURL = "https://perkly.uz/api"
    static let apiBaseURLOverrideKey = "now.apiBaseURL"

    /// Адрес API: ручная настройка в профиле (только Debug) → NowAPIBaseURL из Info.plist
    /// (build setting NOW_API_BASE_URL) → боевой perkly.uz.
    static var apiBaseURL: String {
        #if DEBUG
        if let override = UserDefaults.standard.string(forKey: apiBaseURLOverrideKey)?.trimmed, !override.isEmpty {
            return override
        }
        #endif
        if let configured = (Bundle.main.object(forInfoDictionaryKey: "NowAPIBaseURL") as? String)?.trimmed,
           !configured.isEmpty, !configured.hasPrefix("$(") {
            return configured
        }
        return productionAPIBaseURL
    }

    static let keychainTokenKey = "perkly_auth_token"
    static let keychainDeviceIdKey = "perkly_device_id"
}

private extension String {
    var trimmed: String {
        trimmingCharacters(in: .whitespacesAndNewlines).trimmingCharacters(in: CharacterSet(charactersIn: "/"))
    }
}
