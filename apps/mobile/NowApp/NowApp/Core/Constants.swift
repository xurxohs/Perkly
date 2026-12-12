// Общие константы Perkly Now. Backend и ключи Keychain совпадают с Perkly,
// потому что приложение работает с тем же аккаунтом и API.
import Foundation

enum Constants {
    static let apiBaseURL = "https://perkly.uz/api"

    static let keychainTokenKey = "perkly_auth_token"
    static let keychainDeviceIdKey = "perkly_device_id"
}
