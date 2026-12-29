import SwiftUI
import SwiftData
import UIKit
import UserNotifications

@main
struct CoolinarApp: App {
    private let dependencies: AppDependencies
    private let notificationDelegate = CoolinarNotificationDelegate()

    init() {
        let schema = Schema([
            ProductEntity.self,
            ProductVariantEntity.self,
            FridgeItemEntity.self,
            RecipeEntity.self,
            PreparedDishEntity.self,
            MealSlotEntity.self,
            ShoppingListItemEntity.self,
            PurchaseRecordEntity.self,
            WasteRecordEntity.self,
            StoreEntity.self,
            StoreProductPriceEntity.self,
            PlannerSettingsEntity.self
        ])
        let isUITestMode = ProcessInfo.processInfo.arguments.contains("-UITestMode")
        UISwitch.appearance().onTintColor = UIColor(CoolinarTheme.positive)
        CoolinarIcon.configureAppearance()
        if !isUITestMode {
            UNUserNotificationCenter.current().delegate = notificationDelegate
        }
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
                .tint(CoolinarTheme.accent)
                .toggleStyle(SwitchToggleStyle(tint: CoolinarTheme.positive))
        }
        .modelContainer(dependencies.modelContainer)
    }
}
