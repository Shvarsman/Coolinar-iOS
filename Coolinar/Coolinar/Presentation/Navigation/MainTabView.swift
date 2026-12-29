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

    var activeAccentColor: Color {
        switch self {
        case .home:
            return Color(
                light: Color(red: 0xB5/255, green: 0x57/255, blue: 0x30/255),
                dark: Color(red: 0xF0/255, green: 0xB0/255, blue: 0x8A/255)
            )
        case .pantry:
            return Color(
                light: Color(red: 0x2E/255, green: 0x6F/255, blue: 0xB8/255),
                dark: Color(red: 0x9D/255, green: 0xCF/255, blue: 0xFF/255)
            )
        case .shopping:
            return Color(
                light: Color(red: 0x24/255, green: 0x75/255, blue: 0x48/255),
                dark: Color(red: 0x6D/255, green: 0xD4/255, blue: 0x92/255)
            )
        case .recipes:
            return Color(
                light: Color(red: 0xB0/255, green: 0x6E/255, blue: 0x20/255),
                dark: Color(red: 0xF4/255, green: 0xC4/255, blue: 0x6B/255)
            )
        }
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
                        .tint(CoolinarTheme.accent)
                    } label: {
                        tabLabel(for: .home)
                    }

                    Tab(value: AppTab.pantry) {
                        NavigationStack {
                            PantryView(dependencies: dependencies)
                        }
                        .tint(CoolinarTheme.accent)
                    } label: {
                        tabLabel(for: .pantry)
                    }

                    Tab(value: AppTab.shopping) {
                        NavigationStack {
                            ShoppingListView(dependencies: dependencies)
                        }
                        .tint(CoolinarTheme.accent)
                    } label: {
                        tabLabel(for: .shopping)
                    }

                    Tab(value: AppTab.recipes) {
                        NavigationStack {
                            RecipesView(dependencies: dependencies)
                        }
                        .tint(CoolinarTheme.accent)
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
