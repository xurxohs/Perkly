// Дизайн-система Perkly Now в три слоя: примитивы → семантика → компоненты.
// Базу (тёмные поверхности, текст, отступы, радиусы) берём у Perkly (Core/Colors+Extension.swift),
// а акцент свой: «ember» (оранжевый → розовый), чтобы приложение не выглядело копией Perkly.
// В экранах используйте только семантические и компонентные токены, не сырые цвета.
import SwiftUI

// MARK: - 1. Примитивы

enum NowPalette {
    /// Ember 500, основной акцент Now. Контраст с белым текстом жирного начертания ≥ 3:1, с чёрным 7.8:1.
    static let ember = Color(red: 255 / 255, green: 106 / 255, blue: 43 / 255)       // #FF6A2B
    static let emberDeep = Color(red: 234 / 255, green: 88 / 255, blue: 12 / 255)     // #EA580C
    static let magenta = Color.perklyPink                                             // #EC4899, общий с Perkly
    static let liveRed = Color(red: 244 / 255, green: 63 / 255, blue: 94 / 255)       // #F43F5E
    static let dealMint = Color.perklyMint                                            // #0ADC97, общий с Perkly
    static let mapBlue = Color(red: 59 / 255, green: 130 / 255, blue: 246 / 255)      // #3B82F6
    static let lavender = Color.perklyLavender                                        // #A19DF7, общий с Perkly
}

// MARK: - 2. Семантика

enum NowColor {
    static let accent = NowPalette.ember
    static let onAccent = Color.black
    static let accentGradient = LinearGradient(
        colors: [NowPalette.ember, NowPalette.magenta],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    /// Момент идёт прямо сейчас.
    static let live = NowPalette.liveRed
    /// Начнётся скоро (в ближайшие часы).
    static let upcoming = NowPalette.lavender
    /// Скидка или акция.
    static let deal = NowPalette.dealMint
    static let onDeal = Color.black
    /// Маршрут и всё, что связано с картой.
    static let route = NowPalette.mapBlue

    static let background = Color.perklyDark
    static let surface = Color.perklyCardBg
    static let border = Color.perklyBorder
    static let textPrimary = Color.perklyTextPrimary
    static let textSecondary = Color.perklyTextSecondary

    /// Затемнение под текстом поверх фото: гарантирует читаемость белого текста.
    static let imageScrim = LinearGradient(
        colors: [.black.opacity(0), .black.opacity(0.35), .black.opacity(0.85)],
        startPoint: .top,
        endPoint: .bottom
    )
}

enum NowFont {
    /// Крупные заголовки: SF Rounded heavy, масштабируется с Dynamic Type.
    static let display = Font.system(.largeTitle, design: .rounded, weight: .heavy)
    static let title = Font.system(.title2, design: .rounded, weight: .bold)
    static let cardTitle = Font.system(.title3, design: .rounded, weight: .bold)
    static let badge = Font.system(.caption, design: .rounded, weight: .bold)
    static let chip = Font.system(.subheadline, design: .rounded, weight: .semibold)
}

// MARK: - 3. Компоненты

enum NowComponent {
    enum MomentCard {
        static let radius = PerklyDesign.Radius.feature
        static let imageAspect: CGFloat = 4 / 3
        static let compactImageSize: CGFloat = 88
    }

    enum Chip {
        static let height = PerklyDesign.Size.minimumTouchTarget
        static let horizontalPadding: CGFloat = 16
    }

    enum Badge {
        static let horizontalPadding: CGFloat = 10
        static let verticalPadding: CGFloat = 5
    }

    enum CTA {
        static let height = PerklyDesign.Size.controlHeight
        static let radius = PerklyDesign.Radius.control
    }
}

/// Главная кнопка Now: градиент ember, чёрный текст (контраст 7:1+), сжатие при нажатии.
struct NowPrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(NowColor.onAccent)
            .background(NowColor.accentGradient, in: RoundedRectangle(cornerRadius: NowComponent.CTA.radius, style: .continuous))
            .opacity(isEnabled ? 1 : 0.5)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.snappy(duration: 0.15), value: configuration.isPressed)
    }
}
