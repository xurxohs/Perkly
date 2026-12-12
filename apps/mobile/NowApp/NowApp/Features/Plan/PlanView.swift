// «Мой план»: сохранённые моменты из общего списка сохранённых событий Perkly (GET /events/saved).
import SwiftUI

struct PlanView: View {
    @EnvironmentObject private var auth: AuthViewModel
    @State private var events: [Event] = []
    @State private var isLoading = false
    @State private var showLogin = false

    var body: some View {
        Group {
            if !auth.isAuthenticated {
                ContentUnavailableView {
                    Label("Соберите свой план", systemImage: "bookmark")
                } description: {
                    Text("Войдите в аккаунт Perkly, чтобы сохранять события и получать напоминания.")
                } actions: {
                    Button("Войти") { showLogin = true }
                        .buttonStyle(.borderedProminent)
                }
            } else if isLoading && events.isEmpty {
                ProgressView()
            } else if events.isEmpty {
                ContentUnavailableView(
                    "План пуст",
                    systemImage: "bookmark",
                    description: Text("Нажмите «Добавить в план» на карточке события.")
                )
            } else {
                List(events) { event in
                    NavigationLink(value: event.id) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(event.title).font(.headline)
                            Text(event.timing?.badge(now: .now) ?? event.shortDisplayDate)
                                .font(.subheadline)
                                .foregroundStyle(Color.perklyTextSecondary)
                        }
                    }
                }
                .refreshable { await load() }
            }
        }
        .navigationTitle("Мой план")
        .navigationDestination(for: String.self) { id in
            if let event = events.first(where: { $0.id == id }) {
                MomentDetailView(event: event)
            }
        }
        .sheet(isPresented: $showLogin) { LoginView() }
        .task(id: auth.isAuthenticated) { await load() }
    }

    private func load() async {
        guard auth.isAuthenticated else {
            events = []
            return
        }
        isLoading = true
        defer { isLoading = false }
        let saved = (try? await EventsService.shared.saved()) ?? []
        // TODO(этап 2): отдавать события целиком с сервера, чтобы не делать запрос на каждое.
        var loaded: [Event] = []
        for record in saved {
            if let event = try? await EventsService.shared.getById(record.eventId) {
                loaded.append(event)
            }
        }
        let now = Date()
        events = loaded
            .filter { !($0.timing?.isOver(at: now) ?? false) }
            .sorted { ($0.timing?.start ?? .distantFuture) < ($1.timing?.start ?? .distantFuture) }
    }
}
