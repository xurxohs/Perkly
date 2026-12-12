// Четыре вкладки MVP: Сейчас, Карта, Мой план, Профиль.
import SwiftUI

struct MainTabView: View {
    @State private var selectedTab = 0

    var body: some View {
        TabView(selection: $selectedTab) {
            NavigationStack { NowFeedView() }
                .tabItem { Label("Сейчас", systemImage: "bolt.fill") }
                .tag(0)

            NavigationStack { MomentsMapView() }
                .tabItem { Label("Карта", systemImage: "map.fill") }
                .tag(1)

            NavigationStack { PlanView() }
                .tabItem { Label("Мой план", systemImage: "bookmark.fill") }
                .tag(2)

            NavigationStack { ProfileView() }
                .tabItem { Label("Профиль", systemImage: "person.crop.circle") }
                .tag(3)
        }
        .onChange(of: selectedTab) { _, _ in
            HapticManager.shared.playTabSwitch()
        }
    }
}
