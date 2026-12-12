// Данные ленты «Сейчас» и карты: GET /moments для выбранного окна времени и текущей локации.
import CoreLocation
import Foundation

@MainActor
final class NowFeedViewModel: ObservableObject {
    @Published var window: MomentWindow = .now
    @Published private(set) var items: [MomentItem] = []
    @Published private(set) var isLoading = false
    @Published private(set) var errorMessage: String?

    func load(near location: CLLocation?) async {
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            items = try await MomentsService.shared.list(window: window, near: location).data
        } catch is CancellationError {
            return
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func item(id: String) -> MomentItem? {
        items.first { $0.id == id }
    }
}
