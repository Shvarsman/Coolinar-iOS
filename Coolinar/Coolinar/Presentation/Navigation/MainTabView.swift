import SwiftUI

struct MainTabView: View {
    @Environment(AppDependencies.self) private var dependencies

    var body: some View {
        TabView {
            Tab("Главная", systemImage: "house") {
                NavigationStack {
                    TodayAndMenuView(dependencies: dependencies)
                        .toolbarVisibility(.visible, for: .tabBar)
                }
            }

            Tab("Запасы", systemImage: "refrigerator.fill") {
                NavigationStack {
                    PantryView(dependencies: dependencies)
                        .toolbarVisibility(.visible, for: .tabBar)
                }
            }

            Tab("Покупки", systemImage: "cart.fill") {
                NavigationStack {
                    ShoppingListView(dependencies: dependencies)
                        .toolbarVisibility(.visible, for: .tabBar)
                }
            }

            Tab("Рецепты", systemImage: "book.closed.fill") {
                NavigationStack {
                    RecipesView(dependencies: dependencies)
                        .toolbarVisibility(.visible, for: .tabBar)
                }
            }
        }
    }
}
