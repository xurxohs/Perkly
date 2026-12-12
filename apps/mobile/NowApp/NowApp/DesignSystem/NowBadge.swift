// Бейджи статуса момента: «Идёт сейчас» с пульсирующей точкой, «Через 40 мин», скидка, хит.
import SwiftUI

struct NowBadge: View {
    enum Style {
        case live(String)
        case upcoming(String)
        case deal(String)
        case featured

        var text: String {
            switch self {
            case .live(let text), .upcoming(let text), .deal(let text): return text
            case .featured: return "Хит"
            }
        }

        var background: AnyShapeStyle {
            switch self {
            case .live: return AnyShapeStyle(NowColor.live)
            case .upcoming: return AnyShapeStyle(Color.black.opacity(0.55))
            case .deal: return AnyShapeStyle(NowColor.deal)
            case .featured: return AnyShapeStyle(NowColor.accentGradient)
            }
        }

        var foreground: Color {
            switch self {
            case .deal: return NowColor.onDeal
            default: return .white
            }
        }
    }

    let style: Style

    var body: some View {
        HStack(spacing: 6) {
            if case .live = style {
                LiveDot()
            } else if case .featured = style {
                Image(systemName: "flame.fill").imageScale(.small)
            }
            Text(style.text)
                .lineLimit(1)
        }
        .font(NowFont.badge)
        .foregroundStyle(style.foreground)
        .padding(.horizontal, NowComponent.Badge.horizontalPadding)
        .padding(.vertical, NowComponent.Badge.verticalPadding)
        .background(style.background, in: Capsule())
        .fixedSize()
    }
}

/// Пульсирующая точка «в эфире». С «Уменьшением движения» не анимируется.
struct LiveDot: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pulsing = false

    var body: some View {
        Circle()
            .fill(.white)
            .frame(width: 7, height: 7)
            .overlay(
                Circle()
                    .stroke(.white.opacity(0.7), lineWidth: 2)
                    .scaleEffect(pulsing ? 2.2 : 1)
                    .opacity(pulsing ? 0 : 1)
            )
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeOut(duration: 1.4).repeatForever(autoreverses: false)) {
                    pulsing = true
                }
            }
            .accessibilityHidden(true)
    }
}

extension MomentItem {
    /// Главный бейдж времени для карточки.
    func timeBadge(now: Date) -> NowBadge.Style? {
        guard let timing else { return nil }
        let text = timing.badge(now: now)
        return timing.isLive(at: now) ? .live(text) : .upcoming(text)
    }
}
