// Упрощённая версия AppAppearance из Perkly iOS: тема и язык без синхронизации с профилем.
// L10n из Core/Localization.swift читает выбранный язык через AppAppearance.selectedLanguage.
import SwiftUI

enum PerklyTheme: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: return "Системная"
        case .light: return "Светлая"
        case .dark: return "Тёмная"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

enum PerklyLanguage: String, CaseIterable, Identifiable {
    case system
    case ru
    case uz

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: return "Как на iPhone"
        case .ru: return "Русский"
        case .uz: return "O‘zbekcha"
        }
    }

    var locale: Locale {
        switch self {
        case .system: return .autoupdatingCurrent
        case .ru: return Locale(identifier: "ru")
        case .uz: return Locale(identifier: "uz")
        }
    }
}

@MainActor
final class AppAppearance: ObservableObject {
    static let shared = AppAppearance()
    nonisolated static let themeKey = "now.appearance.theme"
    nonisolated static let languageKey = "now.appearance.language"

    @Published var theme: PerklyTheme {
        didSet { UserDefaults.standard.set(theme.rawValue, forKey: Self.themeKey) }
    }

    @Published var language: PerklyLanguage {
        didSet { UserDefaults.standard.set(language.rawValue, forKey: Self.languageKey) }
    }

    private init() {
        let defaults = UserDefaults.standard
        theme = PerklyTheme(rawValue: defaults.string(forKey: Self.themeKey) ?? "") ?? .system
        language = PerklyLanguage(rawValue: defaults.string(forKey: Self.languageKey) ?? "") ?? .system
    }

    nonisolated static var selectedLanguage: PerklyLanguage {
        PerklyLanguage(
            rawValue: UserDefaults.standard.string(forKey: languageKey) ?? ""
        ) ?? .system
    }
}
