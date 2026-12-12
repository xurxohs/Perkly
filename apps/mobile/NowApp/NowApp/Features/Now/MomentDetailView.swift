// Карточка момента: обложка, время, место, маршрут, сохранение и CTA.
// Сохранять в план можно только события; у скидок кнопка ведёт в Perkly.
import MapKit
import SwiftUI

struct MomentDetailView: View {
    let item: MomentItem

    @EnvironmentObject private var auth: AuthViewModel
    @State private var isSaved = false
    @State private var isSaving = false
    @State private var showLogin = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: PerklyDesign.Spacing.md) {
                AsyncImage(url: RemoteImageURL.url(from: item.imageUrl)) { phase in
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
                    if let timing = item.timing {
                        Text(timing.badge(now: .now))
                            .font(.caption.bold())
                            .foregroundStyle(timing.isLive(at: .now) ? Color.perklyRed : Color.perklyPurple)
                    }
                    Text(item.title).font(.title2.bold())
                    if let subtitle = item.subtitle, !subtitle.isEmpty {
                        Text(subtitle).foregroundStyle(Color.perklyTextSecondary)
                    }

                    if let timing = item.timing {
                        infoRow(icon: "calendar", text: Self.timeText(timing))
                    }
                    let place = [item.location, item.address].compactMap { $0 }.filter { !$0.isEmpty }
                    if !place.isEmpty {
                        infoRow(icon: "mappin.and.ellipse", text: place.joined(separator: ", "))
                    }
                    if let distance = item.distanceMeters {
                        infoRow(icon: "figure.walk", text: MomentCard.format(distance: distance))
                    }
                    if let price = item.priceText, !price.isEmpty {
                        infoRow(icon: item.kind == .deal ? "percent" : "ticket", text: price)
                    }

                    Text(item.description)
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
            if item.kind == .event {
                Button {
                    Task { await toggleSave() }
                } label: {
                    Label(isSaved ? "В плане" : "Добавить в план", systemImage: isSaved ? "bookmark.fill" : "bookmark")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(isSaving)
            } else {
                Link(destination: perklyOfferURL) {
                    Label(item.ctaText ?? "Забрать скидку в Perkly", systemImage: "ticket")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            }

            if item.latitude != nil, item.longitude != nil {
                Button {
                    openRoute()
                } label: {
                    Label("Маршрут", systemImage: "arrow.triangle.turn.up.right.diamond")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .controlSize(.large)
            }

            if let cta = item.ctaUrl, let url = URL(string: cta) {
                Link(destination: url) {
                    Label(item.ctaText ?? "Подробнее", systemImage: "arrow.up.right")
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

    private static func timeText(_ timing: MomentTiming) -> String {
        let formatter = DateFormatter()
        formatter.locale = L10n.locale
        guard timing.timeKnown else {
            formatter.dateFormat = "d MMMM, весь день"
            return formatter.string(from: timing.start)
        }
        formatter.dateFormat = "d MMMM, HH:mm"
        let end = DateFormatter()
        end.dateFormat = "HH:mm"
        return "\(formatter.string(from: timing.start))–\(end.string(from: timing.end))"
    }

    private var perklyOfferURL: URL {
        URL(string: "https://perkly.uz/offer?id=\(item.refId)") ?? URL(string: "https://perkly.uz")!
    }

    private var shareURL: URL {
        // Пока делимся веб-страницей Perkly; deep link приложения появится позже.
        item.kind == .deal
            ? perklyOfferURL
            : URL(string: "https://perkly.uz/feed?event=\(item.refId)") ?? URL(string: "https://perkly.uz")!
    }

    private func refreshSaved() async {
        guard item.kind == .event, auth.isAuthenticated else {
            isSaved = false
            return
        }
        let saved = (try? await EventsService.shared.saved()) ?? []
        isSaved = saved.contains { $0.eventId == item.refId }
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
                _ = try await EventsService.shared.unsave(item.refId)
                isSaved = false
            } else {
                _ = try await EventsService.shared.save(item.refId)
                isSaved = true
                HapticManager.shared.playSuccess()
            }
        } catch {
            HapticManager.shared.playError()
        }
    }

    private func openRoute() {
        guard let lat = item.latitude, let lng = item.longitude else { return }
        let mapItem = MKMapItem(placemark: MKPlacemark(coordinate: CLLocationCoordinate2D(latitude: lat, longitude: lng)))
        mapItem.name = item.location ?? item.title
        mapItem.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeDefault])
    }
}
