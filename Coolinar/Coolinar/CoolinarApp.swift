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
            WasteRecordEntity.self,
            PlannerSettingsEntity.self
        ])
        let isUITestMode = ProcessInfo.processInfo.arguments.contains("-UITestMode")
        let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: isUITestMode)

        do {
            let container = try ModelContainer(for: schema, configurations: [configuration])
            self.dependencies = AppDependencies(modelContainer: container, isUITestMode: isUITestMode)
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
