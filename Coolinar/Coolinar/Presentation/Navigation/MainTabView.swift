import SwiftUI

struct MainTabView: View {
    @Environment(AppDependencies.self) private var dependencies

    var body: some View {
        TabView {
            Tab("Сегодня", systemImage: "flame.fill") {
                NavigationStack {
                    PlaceholderTabScreen(
                        title: "Сегодня и Меню",
                        subtitle: "Готовые блюда в холодильнике и план на неделю",
                        systemImage: "flame.fill"
                    )
                }
            }

            Tab("Запасы", systemImage: "refrigerator.fill") {
                NavigationStack {
                    PantryView(dependencies: dependencies)
                }
            }

            Tab("Покупки", systemImage: "cart.fill") {
                NavigationStack {
                    PlaceholderTabScreen(
                        title: "Покупки",
                        subtitle: "Автоматический список под меню",
                        systemImage: "cart.fill"
                    )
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

private struct PlaceholderTabScreen: View {
    let title: String
    let subtitle: String
    let systemImage: String

    var body: some View {
        ContentUnavailableView(title, systemImage: systemImage, description: Text(subtitle))
            .navigationTitle(title)
            .background(CoolinarTheme.warmBackground)
    }
}
