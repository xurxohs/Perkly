// Данные ленты «Сейчас». Пока берём одобренные события из GET /events и фильтруем по времени на клиенте.
// На этапе 2 это заменит серверный GET /moments с фильтром по времени и радиусу.
import Foundation

@MainActor
final class NowFeedViewModel: ObservableObject {
    @Published var window: MomentWindow = .now
    @Published private(set) var events: [Event] = []
    @Published private(set) var isLoading = false
    @Published private(set) var errorMessage: String?

    private let pageSize = 100

    func load() async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            events = try await EventsService.shared.list(skip: 0, take: pageSize).data
        } catch is CancellationError {
            return
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// События выбранного окна: сначала идущие сейчас, потом по времени начала, при равенстве ближе выше.
    func visibleEvents(now: Date, location: NowLocationProvider) -> [Event] {
        events
            .compactMap { event -> (Event, MomentTiming)? in
                guard let timing = event.timing, timing.matches(window, now: now) else { return nil }
                return (event, timing)
            }
            .sorted { lhs, rhs in
                let lhsLive = lhs.1.isLive(at: now)
                let rhsLive = rhs.1.isLive(at: now)
                if lhsLive != rhsLive { return lhsLive }
                if lhs.1.start != rhs.1.start { return lhs.1.start < rhs.1.start }
                let lhsDistance = location.distance(to: lhs.0) ?? .greatestFiniteMagnitude
                let rhsDistance = location.distance(to: rhs.0) ?? .greatestFiniteMagnitude
                return lhsDistance < rhsDistance
            }
            .map(\.0)
    }
}
