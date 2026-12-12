// Главная вкладка «Сейчас»: чипсы времени и лента моментов.
import SwiftUI

struct NowFeedView: View {
    @StateObject private var model = NowFeedViewModel()
    @ObservedObject private var location = NowLocationProvider.shared

    var body: some View {
        // Перерисовываем раз в минуту, чтобы бейджи «через 40 мин» не устаревали.
        TimelineView(.periodic(from: .now, by: 60)) { context in
            let items = model.visibleEvents(now: context.date, location: location)
            ScrollView {
                LazyVStack(spacing: PerklyDesign.Spacing.md) {
                    windowPicker
                    content(items: items, now: context.date)
                }
                .padding(.horizontal, PerklyDesign.Spacing.md)
                .padding(.bottom, PerklyDesign.Spacing.xl)
            }
        }
        .background(Color.perklyDark.ignoresSafeArea())
        .navigationTitle("Что происходит")
        .navigationDestination(for: String.self) { id in
            if let event = model.events.first(where: { $0.id == id }) {
                MomentDetailView(event: event)
            }
        }
        .refreshable { await model.load() }
        .task {
            location.requestIfNeeded()
            if model.events.isEmpty { await model.load() }
        }
    }

    private var windowPicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(MomentWindow.allCases) { window in
                    let selected = model.window == window
                    Button {
                        model.window = window
                        HapticManager.shared.playSelection()
                    } label: {
                        Text(window.title)
                            .font(.subheadline.bold())
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(selected ? Color.perklyPurple : Color.perklyCardBg, in: Capsule())
                            .foregroundStyle(selected ? Color.white : Color.perklyTextPrimary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.vertical, PerklyDesign.Spacing.xs)
        }
    }

    @ViewBuilder
    private func content(items: [Event], now: Date) -> some View {
        if model.isLoading && model.events.isEmpty {
            ProgressView().padding(.top, 60)
        } else if let error = model.errorMessage, model.events.isEmpty {
            ContentUnavailableView {
                Label("Не удалось загрузить", systemImage: "wifi.exclamationmark")
            } description: {
                Text(error)
            } actions: {
                Button("Повторить") { Task { await model.load() } }
            }
        } else if items.isEmpty {
            ContentUnavailableView(
                "Пока пусто",
                systemImage: "moon.zzz",
                description: Text("В этом окне ничего не нашлось. Загляните в «Сегодня» или «Выходные».")
            )
        } else {
            ForEach(items) { event in
                NavigationLink(value: event.id) {
                    MomentCard(event: event, now: now, distance: location.distance(to: event))
                }
                .buttonStyle(.plain)
            }
        }
    }
}
