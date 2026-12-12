// Карточка момента: обложка, время, место, маршрут, сохранение и CTA организатора.
import MapKit
import SwiftUI

struct MomentDetailView: View {
    let event: Event

    @EnvironmentObject private var auth: AuthViewModel
    @State private var isSaved = false
    @State private var isSaving = false
    @State private var showLogin = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PerklyDesign.Spacing.md) {
                AsyncImage(url: RemoteImageURL.url(from: event.posterImageUrl)) { phase in
                    if let image = phase.image {
                        image.resizable().scaledToFill()
                    } else {
                        Color.primaryGradient.opacity(0.35)
                    }
                }
                .frame(height: 320)
                .frame(maxWidth: .infinity)
                .clipped()

                VStack(alignment: .leading, spacing: PerklyDesign.Spacing.sm) {
                    if let timing = event.timing {
                        Text(timing.badge(now: .now))
                            .font(.caption.bold())
                            .foregroundStyle(timing.isLive(at: .now) ? Color.perklyRed : Color.perklyPurple)
                    }
                    Text(event.title).font(.title2.bold())
                    if let subtitle = event.subtitle, !subtitle.isEmpty {
                        Text(subtitle).foregroundStyle(Color.perklyTextSecondary)
                    }

                    infoRow(icon: "calendar", text: "\(event.longDisplayDate), \(event.startTime)" + (event.endTime.map { "–\($0)" } ?? ""))
                    infoRow(icon: "mappin.and.ellipse", text: [event.location, event.address].filter { !$0.isEmpty }.joined(separator: ", "))
                    if let price = event.priceText, !price.isEmpty {
                        infoRow(icon: "ticket", text: price)
                    }
                    if event.ageLimit != "0+" {
                        infoRow(icon: "person.badge.shield.checkmark", text: event.ageLimit)
                    }

                    Text(event.fullDescription ?? event.description)
                        .padding(.top, PerklyDesign.Spacing.xs)

                    actions
                }
                .padding(.horizontal, PerklyDesign.Spacing.md)
            }
            .padding(.bottom, PerklyDesign.Spacing.xxl)
        }
        .background(Color.perklyDark.ignoresSafeArea())
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                ShareLink(item: shareURL) { Image(systemName: "square.and.arrow.up") }
            }
        }
        .sheet(isPresented: $showLogin) { LoginView() }
        .task(id: auth.isAuthenticated) { await refreshSaved() }
    }

    private var actions: some View {
        VStack(spacing: PerklyDesign.Spacing.sm) {
            Button {
                Task { await toggleSave() }
            } label: {
                Label(isSaved ? "В плане" : "Добавить в план", systemImage: isSaved ? "bookmark.fill" : "bookmark")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            .disabled(isSaving)

            if event.latitude != nil, event.longitude != nil {
                Button {
                    openRoute()
                } label: {
                    Label("Маршрут", systemImage: "arrow.triangle.turn.up.right.diamond")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
            }

            if let cta = event.ctaUrl, let url = URL(string: cta) {
                Link(destination: url) {
                    Label(event.ctaText ?? "Подробнее", systemImage: "arrow.up.right")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
            }
        }
        .padding(.top, PerklyDesign.Spacing.sm)
    }

    private func infoRow(icon: String, text: String) -> some View {
        Label(text, systemImage: icon)
            .font(.subheadline)
            .foregroundStyle(Color.perklyTextSecondary)
    }

    private var shareURL: URL {
        // Пока делимся веб-страницей события Perkly; deep link приложения появится на этапе 5.
        URL(string: "https://perkly.uz/feed?event=\(event.id)") ?? URL(string: "https://perkly.uz")!
    }

    private func refreshSaved() async {
        guard auth.isAuthenticated else {
            isSaved = false
            return
        }
        let saved = (try? await EventsService.shared.saved()) ?? []
        isSaved = saved.contains { $0.eventId == event.id }
    }

    private func toggleSave() async {
        guard auth.isAuthenticated else {
            showLogin = true
            return
        }
        isSaving = true
        defer { isSaving = false }
        do {
            if isSaved {
                _ = try await EventsService.shared.unsave(event.id)
                isSaved = false
            } else {
                _ = try await EventsService.shared.save(event.id)
                isSaved = true
                HapticManager.shared.playSuccess()
            }
        } catch {
            HapticManager.shared.playError()
        }
    }

    private func openRoute() {
        guard let lat = event.latitude, let lng = event.longitude else { return }
        let item = MKMapItem(placemark: MKPlacemark(coordinate: CLLocationCoordinate2D(latitude: lat, longitude: lng)))
        item.name = event.location
        item.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeDefault])
    }
}
