import SwiftUI

struct MainTabView: View {
    @Environment(AppDependencies.self) private var dependencies
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false

    var body: some View {
        Group {
            if !hasCompletedOnboarding {
                OnboardingView(dependencies: dependencies) {
                    withAnimation(.snappy) {
                        hasCompletedOnboarding = true
                    }
                }
            } else {
                TabView {
                    Tab("Главная", systemImage: "house") {
                        NavigationStack {
                            TodayAndMenuView(dependencies: dependencies)
                        }
                    }

                    Tab("Запасы", systemImage: "refrigerator.fill") {
                        NavigationStack {
                            PantryView(dependencies: dependencies)
                        }
                    }

                    Tab("Покупки", systemImage: "cart.fill") {
                        NavigationStack {
                            ShoppingListView(dependencies: dependencies)
                        }
                    }

                    Tab("Рецепты", systemImage: "book.closed.fill") {
                        NavigationStack {
                            RecipesView(dependencies: dependencies)
                        }
                    }
                }
                .id(dependencies.currentHouseholdID)
            }
        }
        .task {
            await dependencies.authManager.restoreSession()
            await dependencies.syncEngine.syncNow()
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                Task {
                    await dependencies.syncEngine.syncIfNeededOnForeground()
                }
            }
        }
    }
}
