import Foundation
import SwiftData

@Model
final class ProductEntity {
    @Attribute(.unique) var id: UUID
    var householdID: UUID?
    var name: String
    var nameEn: String?
    var categoryRaw: String
    var baseUnitRaw: String
    var defaultDisplayUnitRaw: String
    var iconName: String?
    var isDefaultToTaste: Bool = false
    var isAlwaysAvailable: Bool = false
    var caloriesPer100: Double?
    var proteinPer100: Double?
    var fatPer100: Double?
    var carbsPer100: Double?
    var gramsPerPiece: Double?
    var gramsPerPackage: Double?
    var packageUnitRaw: String?
    var updatedAt: Date
    var deletedAt: Date?

    init(from domain: Product) {
        self.id = domain.id
        self.householdID = domain.householdID
        self.name = domain.name
        self.nameEn = domain.nameEn
        self.categoryRaw = domain.category.rawValue
        self.baseUnitRaw = domain.baseUnit.rawValue
        self.defaultDisplayUnitRaw = domain.defaultDisplayUnit.rawValue
        self.iconName = domain.iconName
        self.isDefaultToTaste = domain.isDefaultToTaste
        self.isAlwaysAvailable = domain.isAlwaysAvailable
        self.caloriesPer100 = domain.caloriesPer100
        self.proteinPer100 = domain.proteinPer100
        self.fatPer100 = domain.fatPer100
        self.carbsPer100 = domain.carbsPer100
        self.gramsPerPiece = domain.gramsPerPiece
        self.gramsPerPackage = domain.gramsPerPackage
        self.packageUnitRaw = domain.packageUnit?.rawValue
        self.updatedAt = domain.updatedAt
        self.deletedAt = domain.deletedAt
    }

    func apply(from domain: Product) {
        householdID = domain.householdID
        name = domain.name
        nameEn = domain.nameEn
        categoryRaw = domain.category.rawValue
        baseUnitRaw = domain.baseUnit.rawValue
        defaultDisplayUnitRaw = domain.defaultDisplayUnit.rawValue
        iconName = domain.iconName
        isDefaultToTaste = domain.isDefaultToTaste
        isAlwaysAvailable = domain.isAlwaysAvailable
        caloriesPer100 = domain.caloriesPer100
        proteinPer100 = domain.proteinPer100
        fatPer100 = domain.fatPer100
        carbsPer100 = domain.carbsPer100
        gramsPerPiece = domain.gramsPerPiece
        gramsPerPackage = domain.gramsPerPackage
        packageUnitRaw = domain.packageUnit?.rawValue
        updatedAt = domain.updatedAt
        deletedAt = domain.deletedAt
    }

    func toDomain() -> Product {
        Product(
            id: id,
            householdID: householdID,
            name: name,
            nameEn: nameEn,
            category: ProductCategory(rawValue: categoryRaw) ?? .other,
            baseUnit: BaseUnit(rawValue: baseUnitRaw) ?? .gram,
            defaultDisplayUnit: MeasurementUnit(rawValue: defaultDisplayUnitRaw),
            iconName: iconName,
            isDefaultToTaste: isDefaultToTaste,
            isAlwaysAvailable: isAlwaysAvailable,
            caloriesPer100: caloriesPer100,
            proteinPer100: proteinPer100,
            fatPer100: fatPer100,
            carbsPer100: carbsPer100,
            gramsPerPiece: gramsPerPiece,
            gramsPerPackage: gramsPerPackage,
            packageUnit: packageUnitRaw.flatMap(MeasurementUnit.init(rawValue:)),
            updatedAt: updatedAt,
            deletedAt: deletedAt
        )
    }
}

@Model
final class ProductVariantEntity {
    @Attribute(.unique) var id: UUID
    var householdID: UUID?
    var productID: UUID
    var name: String
    var brand: String?
    var packageSizeInBaseUnit: Double?
    var caloriesPer100: Double?
    var proteinPer100: Double?
    var fatPer100: Double?
    var carbsPer100: Double?
    var isDefaultChoice: Bool = false
    var aliasesData: Data = Data()
    var updatedAt: Date
    var deletedAt: Date?

    init(from domain: ProductVariant) {
        self.id = domain.id
        self.householdID = domain.householdID
        self.productID = domain.productID
        self.name = domain.name
        self.brand = domain.brand
        self.packageSizeInBaseUnit = domain.packageSizeInBaseUnit
        self.caloriesPer100 = domain.caloriesPer100
        self.proteinPer100 = domain.proteinPer100
        self.fatPer100 = domain.fatPer100
        self.carbsPer100 = domain.carbsPer100
        self.isDefaultChoice = domain.isDefaultChoice
        self.aliasesData = (try? JSONEncoder().encode(domain.aliases)) ?? Data()
        self.updatedAt = domain.updatedAt
        self.deletedAt = domain.deletedAt
    }

    func apply(from domain: ProductVariant) {
        householdID = domain.householdID
        name = domain.name
        brand = domain.brand
        packageSizeInBaseUnit = domain.packageSizeInBaseUnit
        caloriesPer100 = domain.caloriesPer100
        proteinPer100 = domain.proteinPer100
        fatPer100 = domain.fatPer100
        carbsPer100 = domain.carbsPer100
        isDefaultChoice = domain.isDefaultChoice
        aliasesData = (try? JSONEncoder().encode(domain.aliases)) ?? Data()
        updatedAt = domain.updatedAt
        deletedAt = domain.deletedAt
    }

    func toDomain() -> ProductVariant {
        let aliases = (try? JSONDecoder().decode([String].self, from: aliasesData)) ?? []
        return ProductVariant(
            id: id,
            householdID: householdID,
            productID: productID,
            name: name,
            brand: brand,
            packageSizeInBaseUnit: packageSizeInBaseUnit,
            caloriesPer100: caloriesPer100,
            proteinPer100: proteinPer100,
            fatPer100: fatPer100,
            carbsPer100: carbsPer100,
            isDefaultChoice: isDefaultChoice,
            aliases: aliases,
            updatedAt: updatedAt,
            deletedAt: deletedAt
        )
    }
}

@Model
final class FridgeItemEntity {
    @Attribute(.unique) var id: UUID
    var householdID: UUID
    var productID: UUID
    var variantID: UUID?
    var quantityInBaseUnit: Double
    var lastPricePerBaseUnit: Double?
    var expiresAt: Date?
    var updatedAt: Date
    var deletedAt: Date?

    init(from domain: FridgeItem) {
        self.id = domain.id
        self.householdID = domain.householdID
        self.productID = domain.productID
        self.variantID = domain.variantID
        self.quantityInBaseUnit = domain.quantityInBaseUnit
        self.lastPricePerBaseUnit = domain.lastPricePerBaseUnit
        self.expiresAt = domain.expiresAt
        self.updatedAt = domain.updatedAt
        self.deletedAt = domain.deletedAt
    }

    func apply(from domain: FridgeItem) {
        householdID = domain.householdID
        productID = domain.productID
        variantID = domain.variantID
        quantityInBaseUnit = domain.quantityInBaseUnit
        lastPricePerBaseUnit = domain.lastPricePerBaseUnit
        expiresAt = domain.expiresAt
        updatedAt = domain.updatedAt
        deletedAt = domain.deletedAt
    }

    func toDomain() -> FridgeItem {
        FridgeItem(
            id: id,
            householdID: householdID,
            productID: productID,
            variantID: variantID,
            quantityInBaseUnit: quantityInBaseUnit,
            lastPricePerBaseUnit: lastPricePerBaseUnit,
            expiresAt: expiresAt,
            updatedAt: updatedAt,
            deletedAt: deletedAt
        )
    }
}

@Model
final class RecipeEntity {
    @Attribute(.unique) var id: UUID
    var householdID: UUID
    var title: String
    var descriptionText: String = ""
    var categoryRaw: String
    var difficultyRaw: String = "easy"
    var cookingMethodRaw: String?
    var prepTimeMinutes: Int?
    var baseServings: Int
    var isFavorite: Bool = false
    var ingredientsData: Data
    var stepsData: Data
    var imagePath: String?
    var updatedAt: Date
    var deletedAt: Date?

    init(from domain: Recipe) {
        self.id = domain.id
        self.householdID = domain.householdID
        self.title = domain.title
        self.descriptionText = domain.descriptionText
        self.categoryRaw = domain.category.rawValue
        self.difficultyRaw = domain.difficulty.rawValue
        self.cookingMethodRaw = domain.cookingMethod?.rawValue
        self.prepTimeMinutes = domain.prepTimeMinutes
        self.baseServings = domain.baseServings
        self.isFavorite = domain.isFavorite
        self.ingredientsData = (try? JSONEncoder().encode(domain.ingredients)) ?? Data()
        self.stepsData = (try? JSONEncoder().encode(domain.steps)) ?? Data()
        self.imagePath = domain.imagePath
        self.updatedAt = domain.updatedAt
        self.deletedAt = domain.deletedAt
    }

    func apply(from domain: Recipe) {
        householdID = domain.householdID
        title = domain.title
        descriptionText = domain.descriptionText
        categoryRaw = domain.category.rawValue
        difficultyRaw = domain.difficulty.rawValue
        cookingMethodRaw = domain.cookingMethod?.rawValue
        prepTimeMinutes = domain.prepTimeMinutes
        baseServings = domain.baseServings
        isFavorite = domain.isFavorite
        ingredientsData = (try? JSONEncoder().encode(domain.ingredients)) ?? Data()
        stepsData = (try? JSONEncoder().encode(domain.steps)) ?? Data()
        imagePath = domain.imagePath
        updatedAt = domain.updatedAt
        deletedAt = domain.deletedAt
    }

    func toDomain() -> Recipe {
        let ingredients = (try? JSONDecoder().decode([RecipeIngredient].self, from: ingredientsData)) ?? []
        let steps = (try? JSONDecoder().decode([RecipeStep].self, from: stepsData)) ?? []
        return Recipe(
            id: id,
            householdID: householdID,
            title: title,
            descriptionText: descriptionText,
            category: RecipeCategory(legacyRawValue: categoryRaw),
            difficulty: RecipeDifficulty(rawValue: difficultyRaw) ?? .easy,
            cookingMethod: cookingMethodRaw.flatMap(CookingMethod.init(rawValue:)),
            prepTimeMinutes: prepTimeMinutes,
            baseServings: baseServings,
            isFavorite: isFavorite,
            ingredients: ingredients,
            steps: steps,
            imagePath: imagePath,
            updatedAt: updatedAt,
            deletedAt: deletedAt
        )
    }
}

@Model
final class PreparedDishEntity {
    @Attribute(.unique) var id: UUID
    var householdID: UUID
    var recipeID: UUID
    var cookedServings: Int
    var remainingServings: Int
    var cookedAt: Date
    var expiresAt: Date?
    var updatedAt: Date
    var deletedAt: Date?

    init(from domain: PreparedDish) {
        self.id = domain.id
        self.householdID = domain.householdID
        self.recipeID = domain.recipeID
        self.cookedServings = domain.cookedServings
        self.remainingServings = domain.remainingServings
        self.cookedAt = domain.cookedAt
        self.expiresAt = domain.expiresAt
        self.updatedAt = domain.updatedAt
        self.deletedAt = domain.deletedAt
    }

    func apply(from domain: PreparedDish) {
        cookedServings = domain.cookedServings
        remainingServings = domain.remainingServings
        cookedAt = domain.cookedAt
        expiresAt = domain.expiresAt
        updatedAt = domain.updatedAt
        deletedAt = domain.deletedAt
    }

    func toDomain() -> PreparedDish {
        PreparedDish(
            id: id,
            householdID: householdID,
            recipeID: recipeID,
            cookedServings: cookedServings,
            remainingServings: remainingServings,
            cookedAt: cookedAt,
            expiresAt: expiresAt,
            updatedAt: updatedAt,
            deletedAt: deletedAt
        )
    }
}

@Model
final class MealSlotEntity {
    @Attribute(.unique) var id: UUID
    var householdID: UUID
    var date: Date
    var mealTypeRaw: String
    var recipeID: UUID?
    var productID: UUID?
    var productQuantityInBaseUnit: Double?
    var servings: Int
    var statusRaw: String
    var preparedDishID: UUID?
    var updatedAt: Date
    var deletedAt: Date?

    init(from domain: MealSlot) {
        self.id = domain.id
        self.householdID = domain.householdID
        self.date = domain.date
        self.mealTypeRaw = domain.mealType.rawValue
        self.recipeID = domain.recipeID
        self.productID = domain.productID
        self.productQuantityInBaseUnit = domain.productQuantityInBaseUnit
        self.servings = domain.servings
        self.statusRaw = domain.status.rawValue
        self.preparedDishID = domain.preparedDishID
        self.updatedAt = domain.updatedAt
        self.deletedAt = domain.deletedAt
    }

    func apply(from domain: MealSlot) {
        date = domain.date
        mealTypeRaw = domain.mealType.rawValue
        recipeID = domain.recipeID
        productID = domain.productID
        productQuantityInBaseUnit = domain.productQuantityInBaseUnit
        servings = domain.servings
        statusRaw = domain.status.rawValue
        preparedDishID = domain.preparedDishID
        updatedAt = domain.updatedAt
        deletedAt = domain.deletedAt
    }

    func toDomain() -> MealSlot {
        MealSlot(
            id: id,
            householdID: householdID,
            date: date,
            mealType: MealType(rawValue: mealTypeRaw) ?? .dinner,
            recipeID: recipeID,
            productID: productID,
            productQuantityInBaseUnit: productQuantityInBaseUnit,
            servings: servings,
            status: MealSlotStatus(rawValue: statusRaw) ?? .planned,
            preparedDishID: preparedDishID,
            updatedAt: updatedAt,
            deletedAt: deletedAt
        )
    }
}

@Model
final class ShoppingListItemEntity {
    @Attribute(.unique) var id: UUID
    var householdID: UUID
    var productID: UUID?
    var variantID: UUID?
    var customName: String?
    var quantityInBaseUnit: Double?
    var displayUnitRaw: String?
    var isManual: Bool
    var isPurchased: Bool
    var purchasedPriceTotal: Double?
    var periodStartDate: Date
    var updatedAt: Date
    var deletedAt: Date?

    init(from domain: ShoppingListItem) {
        self.id = domain.id
        self.householdID = domain.householdID
        self.productID = domain.productID
        self.variantID = domain.variantID
        self.customName = domain.customName
        self.quantityInBaseUnit = domain.quantityInBaseUnit
        self.displayUnitRaw = domain.displayUnit?.rawValue
        self.isManual = domain.isManual
        self.isPurchased = domain.isPurchased
        self.purchasedPriceTotal = domain.purchasedPriceTotal
        self.periodStartDate = domain.periodStartDate
        self.updatedAt = domain.updatedAt
        self.deletedAt = domain.deletedAt
    }

    func apply(from domain: ShoppingListItem) {
        variantID = domain.variantID
        customName = domain.customName
        quantityInBaseUnit = domain.quantityInBaseUnit
        displayUnitRaw = domain.displayUnit?.rawValue
        isManual = domain.isManual
        isPurchased = domain.isPurchased
        purchasedPriceTotal = domain.purchasedPriceTotal
        periodStartDate = domain.periodStartDate
        updatedAt = domain.updatedAt
        deletedAt = domain.deletedAt
    }

    func toDomain() -> ShoppingListItem {
        ShoppingListItem(
            id: id,
            householdID: householdID,
            productID: productID,
            variantID: variantID,
            customName: customName,
            quantityInBaseUnit: quantityInBaseUnit,
            displayUnit: displayUnitRaw.flatMap(MeasurementUnit.init(rawValue:)),
            isManual: isManual,
            isPurchased: isPurchased,
            purchasedPriceTotal: purchasedPriceTotal,
            periodStartDate: periodStartDate,
            updatedAt: updatedAt,
            deletedAt: deletedAt
        )
    }
}

@Model
final class PurchaseRecordEntity {
    @Attribute(.unique) var id: UUID
    var householdID: UUID
    var productID: UUID?
    var variantID: UUID?
    var itemName: String
    var quantityInBaseUnit: Double
    var totalPrice: Double
    var pricePerBaseUnit: Double
    var purchasedAt: Date
    var purchasedBy: UUID?

    init(from domain: PurchaseRecord) {
        self.id = domain.id
        self.householdID = domain.householdID
        self.productID = domain.productID
        self.variantID = domain.variantID
        self.itemName = domain.itemName
        self.quantityInBaseUnit = domain.quantityInBaseUnit
        self.totalPrice = domain.totalPrice
        self.pricePerBaseUnit = domain.pricePerBaseUnit
        self.purchasedAt = domain.purchasedAt
        self.purchasedBy = domain.purchasedBy
    }

    func toDomain() -> PurchaseRecord {
        PurchaseRecord(
            id: id,
            householdID: householdID,
            productID: productID,
            variantID: variantID,
            itemName: itemName,
            quantityInBaseUnit: quantityInBaseUnit,
            totalPrice: totalPrice,
            pricePerBaseUnit: pricePerBaseUnit,
            purchasedAt: purchasedAt,
            purchasedBy: purchasedBy
        )
    }
}

@Model
final class WasteRecordEntity {
    @Attribute(.unique) var id: UUID
    var householdID: UUID
    var productID: UUID?
    var itemName: String
    var categoryRaw: String
    var baseUnitRaw: String
    var quantityInBaseUnit: Double
    var estimatedLoss: Double
    var reasonRaw: String
    var wastedAt: Date
    var recordedBy: UUID?
    var updatedAt: Date
    var deletedAt: Date?

    init(from domain: WasteRecord) {
        self.id = domain.id
        self.householdID = domain.householdID
        self.productID = domain.productID
        self.itemName = domain.itemName
        self.categoryRaw = domain.category.rawValue
        self.baseUnitRaw = domain.baseUnit.rawValue
        self.quantityInBaseUnit = domain.quantityInBaseUnit
        self.estimatedLoss = domain.estimatedLoss
        self.reasonRaw = domain.reason.rawValue
        self.wastedAt = domain.wastedAt
        self.recordedBy = domain.recordedBy
        self.updatedAt = domain.updatedAt
        self.deletedAt = domain.deletedAt
    }

    func apply(from domain: WasteRecord) {
        itemName = domain.itemName
        categoryRaw = domain.category.rawValue
        baseUnitRaw = domain.baseUnit.rawValue
        quantityInBaseUnit = domain.quantityInBaseUnit
        estimatedLoss = domain.estimatedLoss
        reasonRaw = domain.reason.rawValue
        wastedAt = domain.wastedAt
        recordedBy = domain.recordedBy
        updatedAt = domain.updatedAt
        deletedAt = domain.deletedAt
    }

    func toDomain() -> WasteRecord {
        WasteRecord(
            id: id,
            householdID: householdID,
            productID: productID,
            itemName: itemName,
            category: ProductCategory(rawValue: categoryRaw) ?? .other,
            baseUnit: BaseUnit(rawValue: baseUnitRaw) ?? .gram,
            quantityInBaseUnit: quantityInBaseUnit,
            estimatedLoss: estimatedLoss,
            reason: WasteReason(rawValue: reasonRaw) ?? .spoiled,
            wastedAt: wastedAt,
            recordedBy: recordedBy,
            updatedAt: updatedAt,
            deletedAt: deletedAt
        )
    }
}

@Model
final class StoreEntity {
    @Attribute(.unique) var id: UUID
    var slug: String
    var name: String
    var chain: String
    var city: String
    var isActive: Bool
    var updatedAt: Date

    init(from domain: Store) {
        self.id = domain.id
        self.slug = domain.slug
        self.name = domain.name
        self.chain = domain.chain
        self.city = domain.city
        self.isActive = domain.isActive
        self.updatedAt = domain.updatedAt
    }

    func apply(from domain: Store) {
        slug = domain.slug
        name = domain.name
        chain = domain.chain
        city = domain.city
        isActive = domain.isActive
        updatedAt = domain.updatedAt
    }

    func toDomain() -> Store {
        Store(
            id: id,
            slug: slug,
            name: name,
            chain: chain,
            city: city,
            isActive: isActive,
            updatedAt: updatedAt
        )
    }
}

@Model
final class StoreProductPriceEntity {
    @Attribute(.unique) var id: UUID
    var householdID: UUID?
    var storeID: UUID
    var productID: UUID
    var variantID: UUID?
    var pricePerBaseUnit: Double
    var sampleSkuName: String?
    var samplePackPrice: Double?
    var samplePackQtyBase: Double?
    var isPromo: Bool = false
    var sourceRaw: String = StorePriceSource.seed.rawValue
    var fetchedAt: Date
    var updatedAt: Date
    var deletedAt: Date?

    init(from domain: StoreProductPrice) {
        self.id = domain.id
        self.householdID = domain.householdID
        self.storeID = domain.storeID
        self.productID = domain.productID
        self.variantID = domain.variantID
        self.pricePerBaseUnit = domain.pricePerBaseUnit
        self.sampleSkuName = domain.sampleSkuName
        self.samplePackPrice = domain.samplePackPrice
        self.samplePackQtyBase = domain.samplePackQtyBase
        self.isPromo = domain.isPromo
        self.sourceRaw = domain.source.rawValue
        self.fetchedAt = domain.fetchedAt
        self.updatedAt = domain.updatedAt
        self.deletedAt = domain.deletedAt
    }

    func apply(from domain: StoreProductPrice) {
        householdID = domain.householdID
        storeID = domain.storeID
        productID = domain.productID
        variantID = domain.variantID
        pricePerBaseUnit = domain.pricePerBaseUnit
        sampleSkuName = domain.sampleSkuName
        samplePackPrice = domain.samplePackPrice
        samplePackQtyBase = domain.samplePackQtyBase
        isPromo = domain.isPromo
        sourceRaw = domain.source.rawValue
        fetchedAt = domain.fetchedAt
        updatedAt = domain.updatedAt
        deletedAt = domain.deletedAt
    }

    func toDomain() -> StoreProductPrice {
        StoreProductPrice(
            id: id,
            householdID: householdID,
            storeID: storeID,
            productID: productID,
            variantID: variantID,
            pricePerBaseUnit: pricePerBaseUnit,
            sampleSkuName: sampleSkuName,
            samplePackPrice: samplePackPrice,
            samplePackQtyBase: samplePackQtyBase,
            isPromo: isPromo,
            source: StorePriceSource(rawValue: sourceRaw) ?? .seed,
            fetchedAt: fetchedAt,
            updatedAt: updatedAt,
            deletedAt: deletedAt
        )
    }
}

@Model
final class PlannerSettingsEntity {
    @Attribute(.unique) var householdID: UUID
    var defaultServings: Int
    var cookingWeekdaysData: Data
    var enabledMealTypesData: Data
    var currency: String
    var budgetPeriodRaw: String = BudgetPeriod.week.rawValue
    var weeklyBudgetLimit: Double?
    var monthlyBudgetLimit: Double?
    var dailyCalorieLimit: Double?
    var preferredStoreID: UUID?
    var updatedAt: Date

    init(from domain: PlannerSettings) {
        self.householdID = domain.householdID
        self.defaultServings = domain.defaultServings
        self.cookingWeekdaysData = (try? JSONEncoder().encode(domain.cookingWeekdays)) ?? Data()
        self.enabledMealTypesData = (try? JSONEncoder().encode(domain.enabledMealTypes)) ?? Data()
        self.currency = domain.currency
        self.budgetPeriodRaw = domain.budgetPeriod.rawValue
        self.weeklyBudgetLimit = domain.weeklyBudgetLimit
        self.monthlyBudgetLimit = domain.monthlyBudgetLimit
        self.dailyCalorieLimit = domain.dailyCalorieLimit
        self.preferredStoreID = domain.preferredStoreID
        self.updatedAt = domain.updatedAt
    }

    func apply(from domain: PlannerSettings) {
        defaultServings = domain.defaultServings
        cookingWeekdaysData = (try? JSONEncoder().encode(domain.cookingWeekdays)) ?? Data()
        enabledMealTypesData = (try? JSONEncoder().encode(domain.enabledMealTypes)) ?? Data()
        currency = domain.currency
        budgetPeriodRaw = domain.budgetPeriod.rawValue
        weeklyBudgetLimit = domain.weeklyBudgetLimit
        monthlyBudgetLimit = domain.monthlyBudgetLimit
        dailyCalorieLimit = domain.dailyCalorieLimit
        preferredStoreID = domain.preferredStoreID
        updatedAt = domain.updatedAt
    }

    func toDomain() -> PlannerSettings {
        let weekdays = (try? JSONDecoder().decode([Int].self, from: cookingWeekdaysData)) ?? [1, 3, 6]
        let mealTypes = (try? JSONDecoder().decode([MealType].self, from: enabledMealTypesData)) ?? [.breakfast, .lunch, .dinner]
        return PlannerSettings(
            householdID: householdID,
            defaultServings: defaultServings,
            cookingWeekdays: weekdays,
            enabledMealTypes: mealTypes,
            currency: currency,
            budgetPeriod: BudgetPeriod(rawValue: budgetPeriodRaw) ?? .week,
            weeklyBudgetLimit: weeklyBudgetLimit,
            monthlyBudgetLimit: monthlyBudgetLimit,
            dailyCalorieLimit: dailyCalorieLimit,
            preferredStoreID: preferredStoreID,
            updatedAt: updatedAt
        )
    }
}
