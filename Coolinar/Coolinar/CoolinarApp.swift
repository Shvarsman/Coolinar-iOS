import SwiftUI
import SwiftData

@main
struct CoolinarApp: App {
    private let dependencies: AppDependencies

    init() {
        let schema = Schema([
            ProductEntity.self,
            FridgeItemEntity.self,
            RecipeEntity.self,
            PreparedDishEntity.self,
            MealSlotEntity.self,
            ShoppingListItemEntity.self,
            PurchaseRecordEntity.self,
            PlannerSettingsEntity.self
        ])
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)

        do {
            let container = try ModelContainer(for: schema, configurations: [configuration])
            self.dependencies = AppDependencies(modelContainer: container)
        } catch {
            fatalError("Не удалось инициализировать ModelContainer: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            MainTabView()
                .environment(dependencies)
                .environment(\.locale, Locale(identifier: "ru_RU"))
                .tint(CoolinarTheme.olive)
        }
        .modelContainer(dependencies.modelContainer)
    }
}
