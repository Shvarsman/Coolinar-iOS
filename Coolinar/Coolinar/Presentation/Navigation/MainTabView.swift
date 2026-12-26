import SwiftUI

struct MainTabView: View {
    @Environment(AppDependencies.self) private var dependencies
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false

    private let isUITestMode: Bool
    @State private var uiTestOnboardingCompleted: Bool

    init() {
        let args = ProcessInfo.processInfo.arguments
        let uiTest = args.contains("-UITestMode")
        self.isUITestMode = uiTest
        _uiTestOnboardingCompleted = State(initialValue: !args.contains("-UITestShowOnboarding"))
    }

    private var isOnboardingCompleted: Bool {
        isUITestMode ? uiTestOnboardingCompleted : hasCompletedOnboarding
    }

    var body: some View {
        Group {
            if !isOnboardingCompleted {
                OnboardingView(dependencies: dependencies) {
                    withAnimation(.snappy) {
                        if isUITestMode {
                            uiTestOnboardingCompleted = true
                        } else {
                            hasCompletedOnboarding = true
                        }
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
                .coolinarKeyboardDismissable()
            }
        }
        .task {
            guard !isUITestMode else { return }
            await dependencies.authManager.restoreSession()
            await dependencies.syncEngine.syncNow()
            await dependencies.rescheduleExpirationNotifications()
        }
        .onChange(of: scenePhase) { _, newPhase in
            if newPhase == .active {
                Task {
                    await dependencies.syncEngine.syncIfNeededOnForeground()
                    await dependencies.rescheduleExpirationNotifications()
                }
            }
        }
        .onChange(of: dependencies.syncEngine.remoteRevision) { _, _ in
            Task {
                await dependencies.rescheduleExpirationNotifications()
            }
        }
    }
}
