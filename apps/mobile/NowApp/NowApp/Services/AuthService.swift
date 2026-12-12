// Вход в общий аккаунт Perkly. Урезанная версия AuthService из Perkly iOS:
// только email/пароль и профиль. Apple и Telegram добавим отдельно.
import Foundation

struct AuthResponse: Codable {
    let access_token: String
}

/// Минимальный профиль: backend возвращает больше полей, лишние игнорируются.
struct NowUser: Codable, Identifiable {
    let id: String
    let email: String?
    let displayName: String?
}

final class AuthService {
    static let shared = AuthService()
    private let api = APIClient.shared
    private init() {}

    func login(email: String, password: String) async throws -> AuthResponse {
        try await api.post("/auth/login", body: [
            "email": email,
            "password": password
        ])
    }

    func register(email: String, password: String, displayName: String?) async throws -> AuthResponse {
        var body: [String: Any] = [
            "email": email,
            "password": password
        ]
        if let displayName, !displayName.isEmpty {
            body["displayName"] = displayName
        }
        // Регистрация возвращает пользователя без токена, поэтому сразу входим.
        let _: NowUser = try await api.post("/auth/register", body: body)
        return try await login(email: email, password: password)
    }

    func getMe() async throws -> NowUser {
        try await api.get("/users/me")
    }
}
