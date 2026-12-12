// Текущая локация для расстояний в ленте и центра карты.
// Только «при использовании»: фоновая локация и геозоны из Perkly здесь не нужны.
import CoreLocation

@MainActor
final class NowLocationProvider: NSObject, ObservableObject, CLLocationManagerDelegate {
    static let shared = NowLocationProvider()

    /// Центр Ташкента, пока нет разрешения на локацию.
    static let fallbackCoordinate = CLLocationCoordinate2D(latitude: 41.3111, longitude: 69.2797)

    @Published private(set) var location: CLLocation?
    @Published private(set) var authorization: CLAuthorizationStatus = .notDetermined

    private let manager = CLLocationManager()

    private override init() {
        super.init()
        authorization = manager.authorizationStatus
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
    }

    func requestIfNeeded() {
        switch manager.authorizationStatus {
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse, .authorizedAlways:
            manager.requestLocation()
        default:
            break
        }
    }

    func distance(to event: Event) -> CLLocationDistance? {
        guard let location, let lat = event.latitude, let lng = event.longitude else { return nil }
        return location.distance(from: CLLocation(latitude: lat, longitude: lng))
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in
            self.authorization = status
            if status == .authorizedWhenInUse || status == .authorizedAlways {
                self.manager.requestLocation()
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let last = locations.last else { return }
        Task { @MainActor in self.location = last }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        // Без локации лента работает, просто без расстояний.
    }
}
