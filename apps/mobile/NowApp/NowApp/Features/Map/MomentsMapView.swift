// Карта моментов рядом. Показывает моменты выбранного окна, у которых есть координаты.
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
        let items = model.items.filter { $0.latitude != nil && $0.longitude != nil }

        Map(position: $position, selection: $selectedId) {
            UserAnnotation()
            ForEach(items) { item in
                if let lat = item.latitude, let lng = item.longitude {
                    let live = item.timing?.isLive(at: now) == true
                    Marker(
                        item.title,
                        systemImage: item.kind == .deal ? "percent" : (live ? "flame.fill" : "sparkles"),
                        coordinate: CLLocationCoordinate2D(latitude: lat, longitude: lng)
                    )
                    .tint(item.kind == .deal ? Color.perklyGreen : (live ? Color.perklyRed : Color.perklyPurple))
                    .tag(item.id)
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
            if let id = selectedId, let item = items.first(where: { $0.id == id }) {
                NavigationLink(value: item.id) {
                    MomentCard(item: item, now: now)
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
            if let item = model.item(id: id) {
                MomentDetailView(item: item)
            }
        }
        .task(id: model.window) {
            location.requestIfNeeded()
            await model.load(near: location.location)
        }
    }
}
