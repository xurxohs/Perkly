// Точка входа Perkly Now. Ленту и карту можно смотреть без входа,
// аккаунт Perkly нужен только для «Моего плана» и профиля.
import SwiftUI

@main
struct NowApp: App {
    @StateObject private var auth = AuthViewModel()
    @StateObject private var appearance = AppAppearance.shared

    var body: some Scene {
        WindowGroup {
            MainTabView()
                .environmentObject(auth)
                .environmentObject(appearance)
                .environment(\.locale, appearance.language.locale)
                .preferredColorScheme(appearance.theme.colorScheme)
                .tint(NowColor.accent)
                .task { await auth.restoreSession() }
        }
    }
}
