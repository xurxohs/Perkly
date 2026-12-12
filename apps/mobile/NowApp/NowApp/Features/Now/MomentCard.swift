// Карточка момента в ленте: обложка, бейдж времени, место и расстояние.
import SwiftUI

struct MomentCard: View {
    let item: MomentItem
    let now: Date

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .topLeading) {
                AsyncImage(url: RemoteImageURL.url(from: item.imageUrl)) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    } else {
                        Color.primaryGradient.opacity(0.35)
                    }
                }
                .frame(height: 180)
                .frame(maxWidth: .infinity)
                .clipped()

                HStack(spacing: 6) {
                    if let timing = item.timing {
                        let live = timing.isLive(at: now)
                        Text(timing.badge(now: now))
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(live ? Color.perklyRed : Color.black.opacity(0.6), in: Capsule())
                    }
                    if item.kind == .deal {
                        Text(item.priceText ?? "Скидка")
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Color.perklyGreen, in: Capsule())
                    }
                }
                .font(.caption.bold())
                .foregroundStyle(.white)
                .padding(12)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(item.category.uppercased())
                    .font(.caption2.bold())
                    .foregroundStyle(Color.perklyPurple)
                Text(item.title)
                    .font(.headline)
                    .foregroundStyle(Color.perklyTextPrimary)
                    .lineLimit(2)
                HStack(spacing: 6) {
                    Image(systemName: "mappin.and.ellipse")
                    Text(item.location ?? item.address ?? "Ташкент").lineLimit(1)
                    if let distance = item.distanceMeters {
                        Text("· \(Self.format(distance: distance))")
                    }
                    Spacer(minLength: 0)
                    if item.kind == .event, let price = item.priceText, !price.isEmpty {
                        Text(price).bold()
                    }
                }
                .font(.subheadline)
                .foregroundStyle(Color.perklyTextSecondary)
            }
            .padding(PerklyDesign.Spacing.md)
        }
        .background(Color.perklyCardBg)
        .clipShape(RoundedRectangle(cornerRadius: PerklyDesign.Radius.card, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: PerklyDesign.Radius.card, style: .continuous)
                .stroke(Color.perklyBorder, lineWidth: 1)
        )
    }

    static func format(distance: Double) -> String {
        distance < 1000
            ? "\(Int(distance.rounded())) м"
            : String(format: "%.1f км", distance / 1000)
    }
}
