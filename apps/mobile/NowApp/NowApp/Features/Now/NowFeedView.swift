// Главная вкладка «Сейчас»: окна времени, фильтр по типу, сначала то, что идёт прямо сейчас, потом «Дальше».
import SwiftUI

enum MomentFilter: String, CaseIterable, Identifiable {
    case all, events, deals

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: return "Всё"
        case .events: return "События"
        case .deals: return "Скидки"
        }
    }

    var icon: String {
        switch self {
        case .all: return "square.grid.2x2"
        case .events: return "music.mic"
        case .deals: return "percent"
        }
    }

    func includes(_ item: MomentItem) -> Bool {
        switch self {
        case .all: return true
        case .events: return item.kind == .event
        case .deals: return item.kind == .deal
        }
    }
}

struct NowFeedView: View {
    @StateObject private var model = NowFeedViewModel()
    @ObservedObject private var location = NowLocationProvider.shared
    @State private var filter: MomentFilter = .all

    var body: some View {
        // Перерисовываем раз в минуту, чтобы бейджи «через 40 мин» не устаревали.
        TimelineView(.periodic(from: .now, by: 60)) { context in
            let now = context.date
            let items = model.items.filter(filter.includes)
            let live = items.filter { $0.timing?.isLive(at: now) == true }
            let next = items.filter { $0.timing?.isLive(at: now) != true }

            ScrollView {
                LazyVStack(alignment: .leading, spacing: PerklyDesign.Spacing.md, pinnedViews: [.sectionHeaders]) {
                    Section {
                        content(live: live, next: next, now: now)
                    } header: {
                        filters
                    }
                }
                .padding(.horizontal, PerklyDesign.Spacing.md)
                .padding(.bottom, PerklyDesign.Spacing.xxl)
            }
            .safeAreaInset(edge: .top, spacing: 0) {
                header(liveCount: live.count, now: now)
            }
        }
        .background(NowColor.background.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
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

    private func header(liveCount: Int, now: Date) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Что происходит")
                .font(NowFont.display)
                .foregroundStyle(NowColor.textPrimary)
            HStack(spacing: 6) {
                if liveCount > 0 {
                    LiveDot().colorMultiply(NowColor.live)
                    Text("\(liveCount) \(Self.plural(liveCount)) прямо сейчас · Ташкент")
                } else {
                    Image(systemName: "location.fill").imageScale(.small)
                    Text("Ташкент · \(now.formatted(date: .omitted, time: .shortened))")
                }
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(NowColor.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, PerklyDesign.Spacing.md)
        .padding(.top, PerklyDesign.Spacing.xs)
        .padding(.bottom, PerklyDesign.Spacing.xs)
        .background(NowColor.background)
        .accessibilityElement(children: .combine)
    }

    private var filters: some View {
        VStack(alignment: .leading, spacing: 8) {
            NowChipBar(values: MomentWindow.allCases, selection: $model.window, title: \.title)
            NowChipBar(values: MomentFilter.allCases, selection: $filter, title: \.title, icon: { $0.icon })
        }
        .padding(.vertical, PerklyDesign.Spacing.xs)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(NowColor.background)
    }

    @ViewBuilder
    private func content(live: [MomentItem], next: [MomentItem], now: Date) -> some View {
        if model.isLoading && model.items.isEmpty {
            ForEach(0..<3, id: \.self) { _ in MomentCardSkeleton() }
        } else if let error = model.errorMessage, model.items.isEmpty {
            ContentUnavailableView {
                Label("Не удалось загрузить", systemImage: "wifi.exclamationmark")
            } description: {
                Text(error)
            } actions: {
                Button("Повторить") { Task { await model.load(near: location.location) } }
                    .buttonStyle(.borderedProminent)
            }
        } else if live.isEmpty && next.isEmpty {
            emptyState
        } else {
            if !live.isEmpty {
                sectionTitle("Идёт сейчас", color: NowColor.live)
                ForEach(live) { item in
                    NavigationLink(value: item.id) { MomentCard(item: item, now: now) }
                        .buttonStyle(.plain)
                }
            }
            if !next.isEmpty {
                sectionTitle(live.isEmpty ? "Скоро" : "Дальше", color: NowColor.upcoming)
                ForEach(next) { item in
                    NavigationLink(value: item.id) { MomentRow(item: item, now: now) }
                        .buttonStyle(.plain)
                }
            }
        }
    }

    private func sectionTitle(_ title: String, color: Color) -> some View {
        HStack(spacing: 8) {
            Capsule().fill(color).frame(width: 4, height: 18)
            Text(title).font(NowFont.title).foregroundStyle(NowColor.textPrimary)
        }
        .padding(.top, PerklyDesign.Spacing.xs)
        .accessibilityAddTraits(.isHeader)
    }

    private var emptyState: some View {
        ContentUnavailableView {
            Label("Пока тихо", systemImage: "moon.stars")
        } description: {
            Text("В этом окне ничего не нашлось. Попробуйте другое время.")
        } actions: {
            if model.window != .weekend {
                Button("Смотреть выходные") { model.window = .weekend }
                    .buttonStyle(.borderedProminent)
            }
            if filter != .all {
                Button("Показать всё") { filter = .all }
            }
        }
        .padding(.top, PerklyDesign.Spacing.xl)
    }

    private static func plural(_ count: Int) -> String {
        let mod10 = count % 10, mod100 = count % 100
        if mod10 == 1 && mod100 != 11 { return "идёт" }
        return "идут"
    }
}
