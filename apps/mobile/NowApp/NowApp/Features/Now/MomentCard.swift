// Карточка момента в ленте: обложка, бейдж времени, место и расстояние.
import SwiftUI

struct MomentCard: View {
    let event: Event
    let now: Date
    let distance: Double?

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .topLeading) {
                AsyncImage(url: RemoteImageURL.url(from: event.media?.preview16x9Url ?? event.imageUrl)) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    } else {
                        Color.primaryGradient.opacity(0.35)
                    }
                }
                .frame(height: 180)
                .frame(maxWidth: .infinity)
                .clipped()

                if let timing = event.timing {
                    let live = timing.isLive(at: now)
                    Text(timing.badge(now: now))
                        .font(.caption.bold())
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(live ? Color.perklyRed : Color.black.opacity(0.6), in: Capsule())
                        .foregroundStyle(.white)
                        .padding(12)
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(event.category.uppercased())
                    .font(.caption2.bold())
                    .foregroundStyle(Color.perklyPurple)
                Text(event.title)
                    .font(.headline)
                    .foregroundStyle(Color.perklyTextPrimary)
                    .lineLimit(2)
                HStack(spacing: 6) {
                    Image(systemName: "mappin.and.ellipse")
                    Text(event.location).lineLimit(1)
                    if let distance {
                        Text("· \(Self.format(distance: distance))")
                    }
                    Spacer(minLength: 0)
                    if let price = event.priceText, !price.isEmpty {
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
