// Карта моментов рядом. Показывает события текущего окна, у которых есть координаты.
import MapKit
import SwiftUI

struct MomentsMapView: View {
    @StateObject private var model = NowFeedViewModel()
    @ObservedObject private var location = NowLocationProvider.shared
    @State private var position: MapCameraPosition = .region(
        MKCoordinateRegion(
            center: NowLocationProvider.fallbackCoordinate,
            span: MKCoordinateSpan(latitudeDelta: 0.12, longitudeDelta: 0.12)
        )
    )
    @State private var selectedId: String?

    var body: some View {
        let now = Date()
        let items = model.visibleEvents(now: now, location: location)
            .filter { $0.latitude != nil && $0.longitude != nil }

        Map(position: $position, selection: $selectedId) {
            UserAnnotation()
            ForEach(items) { event in
                if let lat = event.latitude, let lng = event.longitude {
                    Marker(
                        event.title,
                        systemImage: event.timing?.isLive(at: now) == true ? "flame.fill" : "sparkles",
                        coordinate: CLLocationCoordinate2D(latitude: lat, longitude: lng)
                    )
                    .tint(event.timing?.isLive(at: now) == true ? Color.perklyRed : Color.perklyPurple)
                    .tag(event.id)
                }
            }
        }
        .mapControls {
            MapUserLocationButton()
        }
        .safeAreaInset(edge: .top) {
            Picker("Когда", selection: $model.window) {
                ForEach(MomentWindow.allCases) { window in
                    Text(window.title).tag(window)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal, PerklyDesign.Spacing.md)
            .padding(.vertical, PerklyDesign.Spacing.xs)
            .background(.ultraThinMaterial)
        }
        .safeAreaInset(edge: .bottom) {
            if let id = selectedId, let event = items.first(where: { $0.id == id }) {
                NavigationLink(value: event.id) {
                    MomentCard(event: event, now: now, distance: location.distance(to: event))
                }
                .buttonStyle(.plain)
                .padding(PerklyDesign.Spacing.md)
            }
        }
        .onChange(of: selectedId) { _, newValue in
            if newValue != nil { HapticManager.shared.playMapMarkerSelection() }
        }
        .navigationTitle("Карта")
        .navigationBarTitleDisplayMode(.inline)
        .navigationDestination(for: String.self) { id in
            if let event = model.events.first(where: { $0.id == id }) {
                MomentDetailView(event: event)
            }
        }
        .task {
            location.requestIfNeeded()
            if model.events.isEmpty { await model.load() }
        }
    }
}
