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
            VStack(alignment: .leading, spacing: PerklyDesign.Spacing.lg) {
                hero

                VStack(alignment: .leading, spacing: PerklyDesign.Spacing.sm) {
                    if let timing = item.timing {
                        infoRow(icon: "calendar", text: Self.timeText(timing))
                    }
                    let place = [item.location, item.address].compactMap { $0 }.filter { !$0.isEmpty }
                    if !place.isEmpty {
                        infoRow(icon: "mappin.and.ellipse", text: place.joined(separator: ", "))
                    }
                    if let distance = item.distanceMeters {
                        infoRow(icon: "figure.walk", text: "\(MomentCard.format(distance: distance)) от вас")
                    }
                    if let price = item.priceText, !price.isEmpty {
                        infoRow(icon: item.kind == .deal ? "percent" : "ticket", text: price)
                    }
                }
                .padding(PerklyDesign.Spacing.md)
                .background(NowColor.surface, in: RoundedRectangle(cornerRadius: PerklyDesign.Radius.card, style: .continuous))
                .padding(.horizontal, PerklyDesign.Spacing.md)

                Text(item.description)
                    .font(.body)
                    .foregroundStyle(NowColor.textPrimary)
                    .padding(.horizontal, PerklyDesign.Spacing.md)

                if let cta = item.ctaUrl, let url = URL(string: cta) {
                    Link(destination: url) {
                        Label(item.ctaText ?? "Подробнее у организатора", systemImage: "arrow.up.right")
                    }
                    .font(.headline)
                    .tint(NowColor.accent)
                    .padding(.horizontal, PerklyDesign.Spacing.md)
                }
            }
            .padding(.bottom, PerklyDesign.Spacing.xxl)
        }
        .ignoresSafeArea(edges: .top)
        .background(NowColor.background.ignoresSafeArea())
        .safeAreaInset(edge: .bottom) { actionBar }
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                ShareLink(item: shareURL) {
                    Image(systemName: "square.and.arrow.up")
                        .accessibilityLabel("Поделиться")
                }
            }
        }
        .sheet(isPresented: $showLogin) { LoginView() }
        .task(id: auth.isAuthenticated) { await refreshSaved() }
    }

    private var hero: some View {
        MomentImage(url: item.imageUrl)
            .frame(height: 380)
            .overlay(NowColor.imageScrim)
            .overlay(alignment: .bottomLeading) {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 6) {
                        if let badge = item.timeBadge(now: .now) { NowBadge(style: badge) }
                        if item.kind == .deal { NowBadge(style: .deal(item.priceText ?? "Скидка")) }
                        if item.isFeatured { NowBadge(style: .featured) }
                    }
                    Text(item.title)
                        .font(NowFont.display)
                        .foregroundStyle(.white)
                        .lineLimit(3)
                        .minimumScaleFactor(0.7)
                    if let subtitle = item.subtitle, !subtitle.isEmpty {
                        Text(subtitle)
                            .font(.headline)
                            .foregroundStyle(.white.opacity(0.85))
                    }
                }
                .padding(PerklyDesign.Spacing.md)
            }
            .clipped()
    }

    /// Нижняя панель действий: всегда под пальцем, над home indicator.
    private var actionBar: some View {
        HStack(spacing: PerklyDesign.Spacing.sm) {
            if item.kind == .event {
                Button {
                    Task { await toggleSave() }
                } label: {
                    Label(isSaved ? "В плане" : "Добавить в план", systemImage: isSaved ? "bookmark.fill" : "bookmark")
                        .frame(maxWidth: .infinity, minHeight: NowComponent.CTA.height)
                }
                .buttonStyle(NowPrimaryButtonStyle())
                .disabled(isSaving)
            } else {
                Link(destination: perklyOfferURL) {
                    Label(item.ctaText ?? "Забрать скидку", systemImage: "ticket")
                        .frame(maxWidth: .infinity, minHeight: NowComponent.CTA.height)
                }
                .buttonStyle(NowPrimaryButtonStyle())
            }

            if item.latitude != nil, item.longitude != nil {
                Button {
                    openRoute()
                } label: {
                    Image(systemName: "arrow.triangle.turn.up.right.diamond.fill")
                        .font(.title3)
                        .frame(width: NowComponent.CTA.height, height: NowComponent.CTA.height)
                        .background(NowColor.route, in: RoundedRectangle(cornerRadius: NowComponent.CTA.radius, style: .continuous))
                        .foregroundStyle(.white)
                }
                .accessibilityLabel("Маршрут")
            }
        }
        .padding(.horizontal, PerklyDesign.Spacing.md)
        .padding(.vertical, PerklyDesign.Spacing.sm)
        .background(.ultraThinMaterial)
    }

    private func infoRow(icon: String, text: String) -> some View {
        Label {
            Text(text).foregroundStyle(NowColor.textPrimary)
        } icon: {
            Image(systemName: icon).foregroundStyle(NowColor.accent)
        }
        .font(.subheadline)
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
