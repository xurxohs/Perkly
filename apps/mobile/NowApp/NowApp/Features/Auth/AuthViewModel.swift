// Состояние входа в аккаунт Perkly. Токен хранится в Keychain под тем же ключом, что и в Perkly.
import Foundation

@MainActor
final class AuthViewModel: ObservableObject {
    @Published private(set) var user: NowUser?
    @Published private(set) var isRestoring = false
    @Published var isLoading = false
    @Published var errorMessage: String?

    var isAuthenticated: Bool { user != nil }

    func restoreSession() async {
        guard KeychainHelper.shared.read(forKey: Constants.keychainTokenKey) != nil else { return }
        isRestoring = true
        defer { isRestoring = false }
        do {
            user = try await AuthService.shared.getMe()
        } catch APIError.unauthorized {
            KeychainHelper.shared.delete(forKey: Constants.keychainTokenKey)
        } catch {
            // Нет сети: токен оставляем, попробуем при следующем запуске.
        }
    }

    func login(email: String, password: String) async {
        await authenticate {
            try await AuthService.shared.login(email: email, password: password)
        }
    }

    func register(email: String, password: String, displayName: String) async {
        await authenticate {
            try await AuthService.shared.register(email: email, password: password, displayName: displayName)
        }
    }

    func logout() {
        KeychainHelper.shared.delete(forKey: Constants.keychainTokenKey)
        user = nil
    }

    private func authenticate(_ request: () async throws -> AuthResponse) async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            let response = try await request()
            KeychainHelper.shared.save(response.access_token, forKey: Constants.keychainTokenKey)
            user = try await AuthService.shared.getMe()
            HapticManager.shared.playSuccess()
        } catch {
            errorMessage = error.localizedDescription
            HapticManager.shared.playError()
        }
    }
}
