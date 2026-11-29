import SwiftUI

struct MainTabView: View {
    @Environment(AppDependencies.self) private var dependencies

    var body: some View {
        TabView {
            Tab("Сегодня", systemImage: "flame.fill") {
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
    }
}
