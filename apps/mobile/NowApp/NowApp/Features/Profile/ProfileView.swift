// Профиль: аккаунт Perkly, тема и язык.
import SwiftUI

struct ProfileView: View {
    @EnvironmentObject private var auth: AuthViewModel
    @EnvironmentObject private var appearance: AppAppearance
    @State private var showLogin = false
    #if DEBUG
    @AppStorage(Constants.apiBaseURLOverrideKey) private var serverOverride = ""
    #endif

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

            #if DEBUG
            Section {
                TextField("http://мой-mac.local:3011", text: $serverOverride)
                    .keyboardType(.URL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                Text("Сейчас: \(Constants.apiBaseURL)")
                    .font(.footnote)
                    .foregroundStyle(Color.perklyTextSecondary)
                if !serverOverride.isEmpty {
                    Button("Вернуть perkly.uz") { serverOverride = "" }
                }
            } header: {
                Text("Сервер (только для разработки)")
            } footer: {
                Text("После смены сервера потяните ленту вниз, чтобы обновить.")
            }
            #endif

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
