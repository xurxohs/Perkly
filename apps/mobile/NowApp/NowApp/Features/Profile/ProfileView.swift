// Профиль: аккаунт Perkly, тема и язык.
import SwiftUI

struct ProfileView: View {
    @EnvironmentObject private var auth: AuthViewModel
    @EnvironmentObject private var appearance: AppAppearance
    @State private var showLogin = false

    var body: some View {
        Form {
            Section("Аккаунт") {
                if let user = auth.user {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(user.displayName ?? "Пользователь Perkly").font(.headline)
                        if let email = user.email {
                            Text(email).foregroundStyle(Color.perklyTextSecondary)
                        }
                    }
                    Button("Выйти", role: .destructive) { auth.logout() }
                } else {
                    Button("Войти в аккаунт Perkly") { showLogin = true }
                }
            }

            Section("Оформление") {
                Picker("Тема", selection: $appearance.theme) {
                    ForEach(PerklyTheme.allCases) { Text($0.title).tag($0) }
                }
                Picker("Язык", selection: $appearance.language) {
                    ForEach(PerklyLanguage.allCases) { Text($0.title).tag($0) }
                }
            }

            Section {
                Text("Город: Ташкент")
                    .foregroundStyle(Color.perklyTextSecondary)
            } footer: {
                Text("Perkly Now · версия 0.1")
            }
        }
        .navigationTitle("Профиль")
        .sheet(isPresented: $showLogin) { LoginView() }
    }
}
