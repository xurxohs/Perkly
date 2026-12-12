// Главная вкладка «Сейчас»: чипсы времени и лента моментов.
import SwiftUI

struct NowFeedView: View {
    @StateObject private var model = NowFeedViewModel()
    @ObservedObject private var location = NowLocationProvider.shared

    var body: some View {
        // Перерисовываем раз в минуту, чтобы бейджи «через 40 мин» не устаревали.
        TimelineView(.periodic(from: .now, by: 60)) { context in
            ScrollView {
                LazyVStack(spacing: PerklyDesign.Spacing.md) {
                    windowPicker
                    content(now: context.date)
                }
                .padding(.horizontal, PerklyDesign.Spacing.md)
                .padding(.bottom, PerklyDesign.Spacing.xl)
            }
        }
        .background(Color.perklyDark.ignoresSafeArea())
        .navigationTitle("Что происходит")
        .navigationDestination(for: String.self) { id in
            if let item = model.item(id: id) {
                MomentDetailView(item: item)
            }
        }
        .refreshable { await model.load(near: location.location) }
        .task(id: model.window) {
            location.requestIfNeeded()
            await model.load(near: location.location)
        }
        .onChange(of: location.location == nil) { _, _ in
            // Первая локация пришла: обновим расстояния и радиус.
            Task { await model.load(near: location.location) }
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
    private func content(now: Date) -> some View {
        if model.isLoading && model.items.isEmpty {
            ProgressView().padding(.top, 60)
        } else if let error = model.errorMessage, model.items.isEmpty {
            ContentUnavailableView {
                Label("Не удалось загрузить", systemImage: "wifi.exclamationmark")
            } description: {
                Text(error)
            } actions: {
                Button("Повторить") { Task { await model.load(near: location.location) } }
            }
        } else if model.items.isEmpty {
            ContentUnavailableView(
                "Пока пусто",
                systemImage: "moon.zzz",
                description: Text("В этом окне ничего не нашлось. Загляните в «Сегодня» или «Выходные».")
            )
        } else {
            ForEach(model.items) { item in
                NavigationLink(value: item.id) {
                    MomentCard(item: item, now: now)
                }
                .buttonStyle(.plain)
            }
        }
    }
}
