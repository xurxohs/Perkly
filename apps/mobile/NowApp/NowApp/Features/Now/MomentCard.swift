// Карточка момента. Большая (immersive) для ленты: фото на всю карточку, заголовок поверх затемнения.
// Компактная строка для «Скоро» и превью на карте.
import SwiftUI

struct MomentCard: View {
    let item: MomentItem
    let now: Date

    var body: some View {
        MomentImage(url: item.imageUrl)
            .aspectRatio(NowComponent.MomentCard.imageAspect, contentMode: .fit)
            .overlay(NowColor.imageScrim)
            .overlay(alignment: .bottomLeading) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(item.category.uppercased())
                        .font(NowFont.badge)
                        .foregroundStyle(.white.opacity(0.8))
                    Text(item.title)
                        .font(NowFont.cardTitle)
                        .foregroundStyle(.white)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                    MomentMetaRow(item: item, onImage: true)
                }
                .padding(PerklyDesign.Spacing.md)
            }
            .overlay(alignment: .top) {
                HStack(spacing: 6) {
                    if let badge = item.timeBadge(now: now) { NowBadge(style: badge) }
                    if item.kind == .deal { NowBadge(style: .deal(item.priceText ?? "Скидка")) }
                    Spacer(minLength: 0)
                    if item.isFeatured { NowBadge(style: .featured) }
                }
                .padding(12)
            }
        .clipShape(RoundedRectangle(cornerRadius: NowComponent.MomentCard.radius, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: NowComponent.MomentCard.radius, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(item.accessibilitySummary(now: now))
        .accessibilityAddTraits(.isButton)
    }

    static func format(distance: Double) -> String {
        distance < 1000
            ? "\(Int(distance.rounded())) м"
            : String(format: "%.1f км", distance / 1000)
    }
}

/// Компактная карточка: миниатюра слева, текст справа.
struct MomentRow: View {
    let item: MomentItem
    let now: Date

    var body: some View {
        HStack(spacing: PerklyDesign.Spacing.sm) {
            MomentImage(url: item.imageUrl)
                .frame(width: NowComponent.MomentCard.compactImageSize, height: NowComponent.MomentCard.compactImageSize)
                .clipShape(RoundedRectangle(cornerRadius: PerklyDesign.Radius.control, style: .continuous))

            VStack(alignment: .leading, spacing: 6) {
                if let badge = item.timeBadge(now: now) {
                    NowBadge(style: badge)
                }
                Text(item.title)
                    .font(.headline)
                    .foregroundStyle(NowColor.textPrimary)
                    .lineLimit(2)
                MomentMetaRow(item: item, onImage: false)
            }
            Spacer(minLength: 0)
        }
        .padding(PerklyDesign.Spacing.sm)
        .background(NowColor.surface, in: RoundedRectangle(cornerRadius: PerklyDesign.Radius.card, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: PerklyDesign.Radius.card, style: .continuous)
                .stroke(NowColor.border, lineWidth: 1)
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(item.accessibilitySummary(now: now))
        .accessibilityAddTraits(.isButton)
    }
}

/// Место · расстояние · цена.
struct MomentMetaRow: View {
    let item: MomentItem
    let onImage: Bool

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: item.kind == .deal ? "storefront" : "mappin.and.ellipse")
            Text(item.location ?? item.address ?? "Ташкент").lineLimit(1)
            if let distance = item.distanceMeters {
                Text("· \(MomentCard.format(distance: distance))").fixedSize()
            }
            Spacer(minLength: 0)
            if item.kind == .event, let price = item.priceText, !price.isEmpty {
                Text(price).bold().lineLimit(1)
            }
        }
        .font(.subheadline)
        .foregroundStyle(onImage ? .white.opacity(0.85) : NowColor.textSecondary)
    }
}

/// Фото момента с плейсхолдером в фирменном градиенте; место под картинку зарезервировано.
struct MomentImage: View {
    let url: String?

    var body: some View {
        Color.clear
            .overlay { NowColor.accentGradient.opacity(0.35) }
            .overlay {
                AsyncImage(url: RemoteImageURL.url(from: url), transaction: Transaction(animation: .easeOut(duration: 0.2))) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    } else {
                        Image(systemName: "sparkles")
                            .font(.title)
                            .foregroundStyle(.white.opacity(0.6))
                    }
                }
            }
            .clipped()
            .accessibilityHidden(true)
    }
}

/// Скелет карточки на время загрузки: та же геометрия, без скачка вёрстки.
struct MomentCardSkeleton: View {
    var body: some View {
        RoundedRectangle(cornerRadius: NowComponent.MomentCard.radius, style: .continuous)
            .fill(NowColor.surface)
            .aspectRatio(NowComponent.MomentCard.imageAspect, contentMode: .fit)
            .overlay(alignment: .bottomLeading) {
                VStack(alignment: .leading, spacing: 8) {
                    Capsule().fill(NowColor.border).frame(width: 80, height: 10)
                    Capsule().fill(NowColor.border).frame(width: 220, height: 18)
                    Capsule().fill(NowColor.border).frame(width: 160, height: 12)
                }
                .padding(PerklyDesign.Spacing.md)
            }
            .accessibilityHidden(true)
    }
}

extension MomentItem {
    /// Одна фраза для VoiceOver: что, когда, где.
    func accessibilitySummary(now: Date) -> String {
        var parts = [title]
        if let badge = timing?.badge(now: now) { parts.append(badge) }
        if kind == .deal, let price = priceText { parts.append("скидка \(price)") }
        if let location { parts.append(location) }
        if let distanceMeters { parts.append(MomentCard.format(distance: distanceMeters)) }
        return parts.joined(separator: ", ")
    }
}
