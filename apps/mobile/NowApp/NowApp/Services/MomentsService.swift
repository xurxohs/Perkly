// Лента моментов для Perkly Now: GET /moments на общем backend Perkly.
import CoreLocation
import Foundation

final class MomentsService {
    static let shared = MomentsService()
    private let api = APIClient.shared
    private init() {}

    /// Радиус по умолчанию: весь город.
    static let defaultRadiusKm = 30

    func list(
        window: MomentWindow,
        near location: CLLocation?,
        radiusKm: Int = MomentsService.defaultRadiusKm,
        take: Int = 100
    ) async throws -> MomentsResponse {
        var items: [URLQueryItem] = [
            .init(name: "window", value: window.rawValue),
            .init(name: "take", value: "\(take)"),
        ]
        if let coordinate = location?.coordinate {
            items.append(.init(name: "lat", value: "\(coordinate.latitude)"))
            items.append(.init(name: "lng", value: "\(coordinate.longitude)"))
            items.append(.init(name: "radiusKm", value: "\(radiusKm)"))
        }
        return try await api.get("/moments", queryItems: items)
    }
}
