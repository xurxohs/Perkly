// Момент из ленты GET /moments: событие или скидка с готовыми временем начала и конца.
// Время и окна считает backend (по Ташкенту), клиент только показывает.
import Foundation

struct MomentItem: Codable, Identifiable, Hashable {
    enum Kind: String, Codable {
        case event
        case deal
    }

    let id: String
    let kind: Kind
    let refId: String
    let title: String
    let subtitle: String?
    let description: String
    let category: String
    let imageUrl: String?
    let startsAt: String
    let endsAt: String
    let timeKnown: Bool
    let isLive: Bool
    let location: String?
    let address: String?
    let latitude: Double?
    let longitude: Double?
    let distanceMeters: Double?
    let priceText: String?
    let discountPercent: Int?
    let ctaText: String?
    let ctaUrl: String?
    let isFeatured: Bool

    var timing: MomentTiming? {
        guard let start = Self.parse(startsAt), let end = Self.parse(endsAt) else { return nil }
        return MomentTiming(start: start, end: end, timeKnown: timeKnown)
    }

    private static func parse(_ value: String) -> Date? {
        let withFraction = ISO8601DateFormatter()
        withFraction.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return withFraction.date(from: value) ?? ISO8601DateFormatter().date(from: value)
    }

    private static func iso(_ date: Date) -> String {
        ISO8601DateFormatter().string(from: date)
    }
}

extension MomentItem {
    /// Для «Моего плана»: сохранённое событие в формате момента.
    init?(event: Event) {
        guard let timing = event.timing else { return nil }
        self.init(
            id: "event:\(event.id)",
            kind: .event,
            refId: event.id,
            title: event.title,
            subtitle: event.subtitle,
            description: event.fullDescription ?? event.description,
            category: event.category,
            imageUrl: event.media?.preview16x9Url ?? event.posterImageUrl,
            startsAt: Self.iso(timing.start),
            endsAt: Self.iso(timing.end),
            timeKnown: timing.timeKnown,
            isLive: timing.isLive(at: .now),
            location: event.location,
            address: event.address,
            latitude: event.latitude,
            longitude: event.longitude,
            distanceMeters: nil,
            priceText: event.priceText,
            discountPercent: nil,
            ctaText: event.ctaText,
            ctaUrl: event.ctaUrl,
            isFeatured: event.isFeatured ?? false
        )
    }
}

struct MomentsResponse: Codable {
    let window: String
    let generatedAt: String
    let total: Int
    let data: [MomentItem]
}
