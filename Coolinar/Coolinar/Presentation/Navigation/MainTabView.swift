import SwiftUI

private enum AppTab: Hashable {
    case home
    case pantry
    case shopping
    case recipes

    var title: String {
        switch self {
        case .home: return "Главная"
        case .pantry: return "Запасы"
        case .shopping: return "Покупки"
        case .recipes: return "Рецепты"
        }
    }

    var inactiveIcon: CoolinarIcon {
        switch self {
        case .home: return .tabHome
        case .pantry: return .tabPantry
        case .shopping: return .tabCart
        case .recipes: return .tabRecipes
        }
    }

    var activeIcon: CoolinarIcon {
        switch self {
        case .home: return .tabHomeActive
        case .pantry: return .tabPantryActive
        case .shopping: return .tabCartActive
        case .recipes: return .tabRecipesActive
        }
    }

    var sectionAccent: CoolinarSectionAccent {
        switch self {
        case .home: return .home
        case .pantry: return .pantry
        case .shopping: return .shopping
        case .recipes: return .recipes
        }
    }

    var activeAccentColor: Color {
        sectionAccent.accent
    }
}

struct MainTabView: View {
    @Environment(AppDependencies.self) private var dependencies
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false

    private let isUITestMode: Bool
    @State private var uiTestOnboardingCompleted: Bool
    @State private var selectedTab: AppTab = .home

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
                TabView(selection: $selectedTab) {
                    Tab(value: AppTab.home) {
                        NavigationStack {
                            TodayAndMenuView(dependencies: dependencies)
                        }
                        .coolinarSectionAccent(.home)
                    } label: {
                        tabLabel(for: .home)
                    }

                    Tab(value: AppTab.pantry) {
                        NavigationStack {
                            PantryView(dependencies: dependencies)
                        }
                        .coolinarSectionAccent(.pantry)
                    } label: {
                        tabLabel(for: .pantry)
                    }

                    Tab(value: AppTab.shopping) {
                        NavigationStack {
                            ShoppingListView(dependencies: dependencies)
                        }
                        .coolinarSectionAccent(.shopping)
                    } label: {
                        tabLabel(for: .shopping)
                    }

                    Tab(value: AppTab.recipes) {
                        NavigationStack {
                            RecipesView(dependencies: dependencies)
                        }
                        .coolinarSectionAccent(.recipes)
                    } label: {
                        tabLabel(for: .recipes)
                    }
                }
                .tint(selectedTab.activeAccentColor)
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

    private func tabLabel(for tab: AppTab) -> some View {
        let isSelected = selectedTab == tab
        return Label {
            Text(tab.title)
        } icon: {
            Image(isSelected ? tab.activeIcon.rawValue : tab.inactiveIcon.rawValue)
                .renderingMode(isSelected ? .original : .template)
        }
    }
}
