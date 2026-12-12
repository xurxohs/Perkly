// Вход и регистрация в общий аккаунт Perkly. Открывается листом из «Моего плана» и профиля.
import SwiftUI

struct LoginView: View {
    @EnvironmentObject private var auth: AuthViewModel
    @Environment(\.dismiss) private var dismiss

    @State private var isRegistering = false
    @State private var email = ""
    @State private var password = ""
    @State private var displayName = ""

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Text("Один аккаунт для Perkly и Perkly Now.")
                        .foregroundStyle(Color.perklyTextSecondary)
                }
                Section {
                    if isRegistering {
                        TextField("Имя", text: $displayName)
                            .textContentType(.name)
                    }
                    TextField("Email", text: $email)
                        .textContentType(.emailAddress)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    SecureField("Пароль", text: $password)
                        .textContentType(isRegistering ? .newPassword : .password)
                }
                if let error = auth.errorMessage {
                    Section {
                        Text(error).foregroundStyle(Color.perklyRed)
                    }
                }
                Section {
                    Button {
                        Task { await submit() }
                    } label: {
                        HStack {
                            Spacer()
                            if auth.isLoading {
                                ProgressView()
                            } else {
                                Text(isRegistering ? "Создать аккаунт" : "Войти").bold()
                            }
                            Spacer()
                        }
                    }
                    .disabled(!canSubmit || auth.isLoading)

                    Button(isRegistering ? "У меня уже есть аккаунт" : "Создать аккаунт") {
                        isRegistering.toggle()
                        auth.errorMessage = nil
                    }
                }
            }
            .navigationTitle(isRegistering ? "Регистрация" : "Вход")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L10n.tr("common.cancel")) { dismiss() }
                }
            }
        }
    }

    private var canSubmit: Bool {
        email.contains("@") && password.count >= 6
    }

    private func submit() async {
        if isRegistering {
            await auth.register(email: email, password: password, displayName: displayName)
        } else {
            await auth.login(email: email, password: password)
        }
        if auth.isAuthenticated { dismiss() }
    }
}
