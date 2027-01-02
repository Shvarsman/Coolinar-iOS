import Foundation

enum PostgresDateCodec {
    private static let fractionalFormatter: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        f.timeZone = TimeZone(secondsFromGMT: 0)
        return f
    }()

    private static let basicFormatter: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        f.timeZone = TimeZone(secondsFromGMT: 0)
        return f
    }()

    private static let dateOnlyFormatter: DateFormatter = {
        let f = DateFormatter()
        f.calendar = Calendar.current
        f.timeZone = TimeZone.current
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    static func parseTimestamp(_ string: String?) -> Date? {
        guard let string, !string.isEmpty else { return nil }
        return fractionalFormatter.date(from: string) ?? basicFormatter.date(from: string)
    }

    static func formatTimestamp(_ date: Date) -> String {
        fractionalFormatter.string(from: date)
    }

    static func parseDateOnly(_ string: String?) -> Date? {
        guard let string, !string.isEmpty else { return nil }
        return dateOnlyFormatter.date(from: string)
    }

    static func formatDateOnly(_ date: Date) -> String {
        dateOnlyFormatter.string(from: date)
    }
}

struct ServerTimestampRow: Decodable, Sendable {
    let id: UUID
    let updatedAt: String

    enum CodingKeys: String, CodingKey {
        case id
        case updatedAt = "updated_at"
    }
}

struct ServerSettingsTimestampRow: Decodable, Sendable {
    let householdID: UUID
    let updatedAt: String

    enum CodingKeys: String, CodingKey {
        case householdID = "household_id"
        case updatedAt = "updated_at"
    }
}

struct RemotePlannerSettingsDTO: Codable, Sendable {
    let householdID: UUID
    let defaultServings: Int
    let cookingWeekdays: [Int]
    let enabledMealTypes: [String]
    let currency: String
    let budgetPeriod: String?
    let weeklyBudgetLimit: Double?
    let monthlyBudgetLimit: Double?
    let dailyCalorieLimit: Double?
    let preferredStoreID: UUID?
    let updatedAt: String

    enum CodingKeys: String, CodingKey {
        case householdID = "household_id"
        case defaultServings = "default_servings"
        case cookingWeekdays = "cooking_weekdays"
        case enabledMealTypes = "enabled_meal_types"
        case currency
        case budgetPeriod = "budget_period"
        case weeklyBudgetLimit = "weekly_budget_limit"
        case monthlyBudgetLimit = "monthly_budget_limit"
        case dailyCalorieLimit = "daily_calorie_limit"
        case preferredStoreID = "preferred_store_id"
        case updatedAt = "updated_at"
    }

    init(from domain: PlannerSettings) {
        self.householdID = domain.householdID
        self.defaultServings = max(1, domain.defaultServings)
        self.cookingWeekdays = domain.cookingWeekdays
        self.enabledMealTypes = domain.enabledMealTypes.map(\.rawValue)
        self.currency = domain.currency
        self.budgetPeriod = domain.budgetPeriod.rawValue
        self.weeklyBudgetLimit = domain.weeklyBudgetLimit.flatMap { $0 > 0 ? $0 : nil }
        self.monthlyBudgetLimit = domain.monthlyBudgetLimit.flatMap { $0 > 0 ? $0 : nil }
        self.dailyCalorieLimit = domain.dailyCalorieLimit.flatMap { $0 > 0 ? $0 : nil }
        self.preferredStoreID = domain.preferredStoreID
        self.updatedAt = PostgresDateCodec.formatTimestamp(domain.updatedAt)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(householdID, forKey: .householdID)
        try container.encode(defaultServings, forKey: .defaultServings)
        try container.encode(cookingWeekdays, forKey: .cookingWeekdays)
        try container.encode(enabledMealTypes, forKey: .enabledMealTypes)
        try container.encode(currency, forKey: .currency)
        try container.encode(budgetPeriod ?? BudgetPeriod.week.rawValue, forKey: .budgetPeriod)
        try container.encode(weeklyBudgetLimit, forKey: .weeklyBudgetLimit)
        try container.encode(monthlyBudgetLimit, forKey: .monthlyBudgetLimit)
        try container.encode(dailyCalorieLimit, forKey: .dailyCalorieLimit)
        try container.encode(preferredStoreID, forKey: .preferredStoreID)
        try container.encode(updatedAt, forKey: .updatedAt)
    }

    func toDomain() -> PlannerSettings {
        let mealTypes = enabledMealTypes.compactMap(MealType.init(rawValue:))
        return PlannerSettings(
            householdID: householdID,
            defaultServings: max(1, defaultServings),
            cookingWeekdays: cookingWeekdays,
            enabledMealTypes: mealTypes.isEmpty ? [.breakfast, .lunch, .dinner] : mealTypes,
            currency: currency,
            budgetPeriod: budgetPeriod.flatMap(BudgetPeriod.init(rawValue:)) ?? .week,
            weeklyBudgetLimit: weeklyBudgetLimit,
            monthlyBudgetLimit: monthlyBudgetLimit,
            dailyCalorieLimit: dailyCalorieLimit,
            preferredStoreID: preferredStoreID,
            updatedAt: PostgresDateCodec.parseTimestamp(updatedAt) ?? Date()
        )
    }
}

struct RemoteProductDTO: Codable, Sendable {
    let id: UUID
    let householdID: UUID?
    let name: String
    let nameEn: String?
    let category: String
    let baseUnit: String
    let defaultDisplayUnit: String
    let iconName: String?
    let isDefaultToTaste: Bool
    let isAlwaysAvailable: Bool
    let caloriesPer100: Double?
    let proteinPer100: Double?
    let fatPer100: Double?
    let carbsPer100: Double?
    let gramsPerPiece: Double?
    let gramsPerPackage: Double?
    let packageUnit: String?
    let updatedAt: String
    let deletedAt: String?

    enum CodingKeys: String, CodingKey {
        case id
        case householdID = "household_id"
        case name
        case nameEn = "name_en"
        case category
        case baseUnit = "base_unit"
        case defaultDisplayUnit = "default_display_unit"
        case iconName = "icon_name"
        case isDefaultToTaste = "is_default_to_taste"
        case isAlwaysAvailable = "is_always_available"
        case caloriesPer100 = "calories_per_100"
        case proteinPer100 = "protein_per_100"
        case fatPer100 = "fat_per_100"
        case carbsPer100 = "carbs_per_100"
        case gramsPerPiece = "grams_per_piece"
        case gramsPerPackage = "grams_per_package"
        case packageUnit = "package_unit"
        case updatedAt = "updated_at"
        case deletedAt = "deleted_at"
    }

    init(from domain: Product) {
        let validDisplay: Set<String> = ["g", "kg", "ml", "l", "pcs", "can", "pack", "bunch"]
        let resolvedDisplay = validDisplay.contains(domain.defaultDisplayUnit.rawValue)
            ? domain.defaultDisplayUnit.rawValue
            : domain.baseUnit.rawValue

        self.id = domain.id
        self.householdID = domain.householdID
        self.name = domain.name
        self.nameEn = domain.nameEn
        self.category = domain.category.rawValue
        self.baseUnit = domain.baseUnit.rawValue
        self.defaultDisplayUnit = resolvedDisplay
        self.iconName = domain.iconName
        self.isDefaultToTaste = domain.isDefaultToTaste
        self.isAlwaysAvailable = domain.isAlwaysAvailable
        self.caloriesPer100 = domain.caloriesPer100
        self.proteinPer100 = domain.proteinPer100
        self.fatPer100 = domain.fatPer100
        self.carbsPer100 = domain.carbsPer100
        self.gramsPerPiece = domain.gramsPerPiece
        self.gramsPerPackage = domain.gramsPerPackage
        self.packageUnit = domain.packageUnit.flatMap { ["can", "pack", "bunch"].contains($0.rawValue) ? $0.rawValue : nil }
        self.updatedAt = PostgresDateCodec.formatTimestamp(domain.updatedAt)
        self.deletedAt = domain.deletedAt.map(PostgresDateCodec.formatTimestamp)
    }

    func toDomain() -> Product {
        Product(
            id: id,
            householdID: householdID,
            name: name,
            nameEn: nameEn,
            category: ProductCategory(rawValue: category) ?? .other,
            baseUnit: BaseUnit(rawValue: baseUnit) ?? .gram,
            defaultDisplayUnit: MeasurementUnit(rawValue: defaultDisplayUnit),
            iconName: iconName,
            isDefaultToTaste: isDefaultToTaste,
            isAlwaysAvailable: isAlwaysAvailable,
            caloriesPer100: caloriesPer100,
            proteinPer100: proteinPer100,
            fatPer100: fatPer100,
            carbsPer100: carbsPer100,
            gramsPerPiece: gramsPerPiece,
            gramsPerPackage: gramsPerPackage,
            packageUnit: packageUnit.flatMap(MeasurementUnit.init(rawValue:)),
            updatedAt: PostgresDateCodec.parseTimestamp(updatedAt) ?? Date(),
            deletedAt: PostgresDateCodec.parseTimestamp(deletedAt)
        )
    }
}

struct RemoteProductVariantDTO: Codable, Sendable {
    let id: UUID
    let householdID: UUID?
    let productID: UUID
    let name: String
    let brand: String?
    let packageSizeInBaseUnit: Double?
    let caloriesPer100: Double?
    let proteinPer100: Double?
    let fatPer100: Double?
    let carbsPer100: Double?
    let isDefaultChoice: Bool
    let aliases: [String]
    let updatedAt: String
    let deletedAt: String?

    enum CodingKeys: String, CodingKey {
        case id
        case householdID = "household_id"
        case productID = "product_id"
        case name
        case brand
        case packageSizeInBaseUnit = "package_size_in_base_unit"
        case caloriesPer100 = "calories_per_100"
        case proteinPer100 = "protein_per_100"
        case fatPer100 = "fat_per_100"
        case carbsPer100 = "carbs_per_100"
        case isDefaultChoice = "is_default_choice"
        case aliases
        case updatedAt = "updated_at"
        case deletedAt = "deleted_at"
    }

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
        self.aliases = domain.aliases
        self.updatedAt = PostgresDateCodec.formatTimestamp(domain.updatedAt)
        self.deletedAt = domain.deletedAt.map(PostgresDateCodec.formatTimestamp)
    }

    func toDomain() -> ProductVariant {
        ProductVariant(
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
            updatedAt: PostgresDateCodec.parseTimestamp(updatedAt) ?? Date(),
            deletedAt: PostgresDateCodec.parseTimestamp(deletedAt)
        )
    }
}

struct RemoteFridgeItemDTO: Codable, Sendable {
    let id: UUID
    let householdID: UUID
    let productID: UUID
    let variantID: UUID?
    let quantityInBaseUnit: Double
    let lastPricePerBaseUnit: Double?
    let expiresAt: String?
    let updatedAt: String
    let deletedAt: String?

    enum CodingKeys: String, CodingKey {
        case id
        case householdID = "household_id"
        case productID = "product_id"
        case variantID = "variant_id"
        case quantityInBaseUnit = "quantity_in_base_unit"
        case lastPricePerBaseUnit = "last_price_per_base_unit"
        case expiresAt = "expires_at"
        case updatedAt = "updated_at"
        case deletedAt = "deleted_at"
    }

    init(from domain: FridgeItem) {
        self.id = domain.id
        self.householdID = domain.householdID
        self.productID = domain.productID
        self.variantID = domain.variantID
        self.quantityInBaseUnit = max(0, domain.quantityInBaseUnit)
        self.lastPricePerBaseUnit = domain.lastPricePerBaseUnit.map { max(0, $0) }
        self.expiresAt = domain.expiresAt.map(PostgresDateCodec.formatTimestamp)
        self.updatedAt = PostgresDateCodec.formatTimestamp(domain.updatedAt)
        self.deletedAt = domain.deletedAt.map(PostgresDateCodec.formatTimestamp)
    }

    func toDomain() -> FridgeItem {
        FridgeItem(
            id: id,
            householdID: householdID,
            productID: productID,
            variantID: variantID,
            quantityInBaseUnit: quantityInBaseUnit,
            lastPricePerBaseUnit: lastPricePerBaseUnit,
            expiresAt: PostgresDateCodec.parseTimestamp(expiresAt),
            updatedAt: PostgresDateCodec.parseTimestamp(updatedAt) ?? Date(),
            deletedAt: PostgresDateCodec.parseTimestamp(deletedAt)
        )
    }
}

struct RemoteRecipeIngredientDTO: Codable, Sendable {
    let id: UUID
    let recipeID: UUID
    let productID: UUID
    let variantID: UUID?
    let quantity: Double
    let unit: String
    let isOptional: Bool
    let sortOrder: Int

    enum CodingKeys: String, CodingKey {
        case id
        case recipeID = "recipe_id"
        case productID = "product_id"
        case variantID = "variant_id"
        case quantity
        case unit
        case isOptional = "is_optional"
        case sortOrder = "sort_order"
    }

    init(from domain: RecipeIngredient, recipeID: UUID) {
        self.id = domain.id
        self.recipeID = recipeID
        self.productID = domain.productID
        self.variantID = domain.variantID
        self.quantity = max(0, domain.quantity)
        self.unit = domain.unit.rawValue
        self.isOptional = domain.isOptional
        self.sortOrder = domain.sortOrder
    }

    func toDomain() -> RecipeIngredient {
        RecipeIngredient(
            id: id,
            productID: productID,
            variantID: variantID,
            quantity: quantity,
            unit: MeasurementUnit(rawValue: unit) ?? .gram,
            isOptional: isOptional,
            sortOrder: sortOrder
        )
    }
}

struct RemoteRecipeDTO: Decodable, Sendable {
    let id: UUID
    let householdID: UUID
    let title: String
    let descriptionText: String
    let category: String
    let difficulty: String
    let cookingMethod: String?
    let prepTimeMinutes: Int?
    let baseServings: Int
    let isFavorite: Bool
    let steps: [RecipeStep]
    let imagePath: String?
    let updatedAt: String
    let deletedAt: String?
    let recipeIngredients: [RemoteRecipeIngredientDTO]?

    enum CodingKeys: String, CodingKey {
        case id
        case householdID = "household_id"
        case title
        case descriptionText = "description_text"
        case category
        case difficulty
        case cookingMethod = "cooking_method"
        case prepTimeMinutes = "prep_time_minutes"
        case baseServings = "base_servings"
        case isFavorite = "is_favorite"
        case steps
        case imagePath = "image_path"
        case updatedAt = "updated_at"
        case deletedAt = "deleted_at"
        case recipeIngredients = "recipe_ingredients"
    }

    func toDomain() -> Recipe {
        let sortedIngredients = (recipeIngredients ?? [])
            .sorted { $0.sortOrder < $1.sortOrder }
            .map { $0.toDomain() }
        let sortedSteps = steps.sorted { $0.order < $1.order }

        return Recipe(
            id: id,
            householdID: householdID,
            title: title,
            descriptionText: descriptionText,
            category: RecipeCategory(legacyRawValue: category),
            difficulty: RecipeDifficulty(rawValue: difficulty) ?? .easy,
            cookingMethod: cookingMethod.flatMap(CookingMethod.init(rawValue:)),
            prepTimeMinutes: prepTimeMinutes,
            baseServings: max(1, baseServings),
            isFavorite: isFavorite,
            ingredients: sortedIngredients,
            steps: sortedSteps,
            imagePath: imagePath,
            updatedAt: PostgresDateCodec.parseTimestamp(updatedAt) ?? Date(),
            deletedAt: PostgresDateCodec.parseTimestamp(deletedAt)
        )
    }
}

struct RemoteRecipeUpsertDTO: Encodable, Sendable {
    let id: UUID
    let householdID: UUID
    let title: String
    let descriptionText: String
    let category: String
    let difficulty: String
    let cookingMethod: String?
    let prepTimeMinutes: Int?
    let baseServings: Int
    let isFavorite: Bool
    let steps: [RecipeStep]
    let imagePath: String?
    let updatedAt: String
    let deletedAt: String?

    enum CodingKeys: String, CodingKey {
        case id
        case householdID = "household_id"
        case title
        case descriptionText = "description_text"
        case category
        case difficulty
        case cookingMethod = "cooking_method"
        case prepTimeMinutes = "prep_time_minutes"
        case baseServings = "base_servings"
        case isFavorite = "is_favorite"
        case steps
        case imagePath = "image_path"
        case updatedAt = "updated_at"
        case deletedAt = "deleted_at"
    }

    init(from domain: Recipe) {
        self.id = domain.id
        self.householdID = domain.householdID
        self.title = domain.title
        self.descriptionText = domain.descriptionText
        self.category = domain.category.rawValue
        self.difficulty = domain.difficulty.rawValue
        self.cookingMethod = domain.cookingMethod?.rawValue
        self.prepTimeMinutes = domain.prepTimeMinutes.map { max(0, $0) }
        self.baseServings = max(1, domain.baseServings)
        self.isFavorite = domain.isFavorite
        self.steps = domain.steps
        self.imagePath = domain.imagePath
        self.updatedAt = PostgresDateCodec.formatTimestamp(domain.updatedAt)
        self.deletedAt = domain.deletedAt.map(PostgresDateCodec.formatTimestamp)
    }
}

struct RemotePreparedDishDTO: Codable, Sendable {
    let id: UUID
    let householdID: UUID
    let recipeID: UUID
    let cookedServings: Int
    let remainingServings: Int
    let cookedAt: String
    let expiresAt: String?
    let updatedAt: String
    let deletedAt: String?

    enum CodingKeys: String, CodingKey {
        case id
        case householdID = "household_id"
        case recipeID = "recipe_id"
        case cookedServings = "cooked_servings"
        case remainingServings = "remaining_servings"
        case cookedAt = "cooked_at"
        case expiresAt = "expires_at"
        case updatedAt = "updated_at"
        case deletedAt = "deleted_at"
    }

    init(from domain: PreparedDish) {
        self.id = domain.id
        self.householdID = domain.householdID
        self.recipeID = domain.recipeID
        self.cookedServings = max(1, domain.cookedServings)
        self.remainingServings = max(0, domain.remainingServings)
        self.cookedAt = PostgresDateCodec.formatTimestamp(domain.cookedAt)
        self.expiresAt = domain.expiresAt.map(PostgresDateCodec.formatTimestamp)
        self.updatedAt = PostgresDateCodec.formatTimestamp(domain.updatedAt)
        self.deletedAt = domain.deletedAt.map(PostgresDateCodec.formatTimestamp)
    }

    func toDomain() -> PreparedDish {
        PreparedDish(
            id: id,
            householdID: householdID,
            recipeID: recipeID,
            cookedServings: max(1, cookedServings),
            remainingServings: max(0, remainingServings),
            cookedAt: PostgresDateCodec.parseTimestamp(cookedAt) ?? Date(),
            expiresAt: PostgresDateCodec.parseTimestamp(expiresAt),
            updatedAt: PostgresDateCodec.parseTimestamp(updatedAt) ?? Date(),
            deletedAt: PostgresDateCodec.parseTimestamp(deletedAt)
        )
    }
}

struct RemoteMealSlotDTO: Codable, Sendable {
    let id: UUID
    let householdID: UUID
    let date: String
    let mealType: String
    let recipeID: UUID?
    let productID: UUID?
    let productQuantityInBaseUnit: Double?
    let servings: Int
    let status: String
    let preparedDishID: UUID?
    let updatedAt: String
    let deletedAt: String?

    enum CodingKeys: String, CodingKey {
        case id
        case householdID = "household_id"
        case date
        case mealType = "meal_type"
        case recipeID = "recipe_id"
        case productID = "product_id"
        case productQuantityInBaseUnit = "product_quantity_in_base_unit"
        case servings
        case status
        case preparedDishID = "prepared_dish_id"
        case updatedAt = "updated_at"
        case deletedAt = "deleted_at"
    }

    init(from domain: MealSlot) {
        self.id = domain.id
        self.householdID = domain.householdID
        self.date = PostgresDateCodec.formatDateOnly(domain.date)
        self.mealType = domain.mealType.rawValue
        self.recipeID = domain.recipeID
        self.productID = domain.productID
        self.productQuantityInBaseUnit = domain.productQuantityInBaseUnit
        self.servings = max(1, domain.servings)
        self.status = domain.status.rawValue
        self.preparedDishID = domain.preparedDishID
        self.updatedAt = PostgresDateCodec.formatTimestamp(domain.updatedAt)
        self.deletedAt = domain.deletedAt.map(PostgresDateCodec.formatTimestamp)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(householdID, forKey: .householdID)
        try container.encode(date, forKey: .date)
        try container.encode(mealType, forKey: .mealType)
        try container.encode(recipeID, forKey: .recipeID)
        try container.encode(productID, forKey: .productID)
        try container.encode(productQuantityInBaseUnit, forKey: .productQuantityInBaseUnit)
        try container.encode(servings, forKey: .servings)
        try container.encode(status, forKey: .status)
        try container.encode(preparedDishID, forKey: .preparedDishID)
        try container.encode(updatedAt, forKey: .updatedAt)
        try container.encode(deletedAt, forKey: .deletedAt)
    }

    func toDomain() -> MealSlot {
        MealSlot(
            id: id,
            householdID: householdID,
            date: PostgresDateCodec.parseDateOnly(date) ?? Date(),
            mealType: MealType(rawValue: mealType) ?? .dinner,
            recipeID: recipeID,
            productID: productID,
            productQuantityInBaseUnit: productQuantityInBaseUnit,
            servings: max(1, servings),
            status: MealSlotStatus(rawValue: status) ?? .planned,
            preparedDishID: preparedDishID,
            updatedAt: PostgresDateCodec.parseTimestamp(updatedAt) ?? Date(),
            deletedAt: PostgresDateCodec.parseTimestamp(deletedAt)
        )
    }
}

struct RemoteShoppingItemDTO: Codable, Sendable {
    let id: UUID
    let householdID: UUID
    let productID: UUID?
    let variantID: UUID?
    let customName: String?
    let quantityInBaseUnit: Double?
    let displayUnit: String?
    let isManual: Bool
    let isPurchased: Bool
    let purchasedPriceTotal: Double?
    let periodStartDate: String
    let updatedAt: String
    let deletedAt: String?

    enum CodingKeys: String, CodingKey {
        case id
        case householdID = "household_id"
        case productID = "product_id"
        case variantID = "variant_id"
        case customName = "custom_name"
        case quantityInBaseUnit = "quantity_in_base_unit"
        case displayUnit = "display_unit"
        case isManual = "is_manual"
        case isPurchased = "is_purchased"
        case purchasedPriceTotal = "purchased_price_total"
        case periodStartDate = "period_start_date"
        case updatedAt = "updated_at"
        case deletedAt = "deleted_at"
    }

    init(from domain: ShoppingListItem) {
        let validDisplay: Set<String> = ["g", "kg", "ml", "l", "pcs", "can", "pack", "bunch"]
        let resolvedDisplay = domain.displayUnit.flatMap { unit in
            validDisplay.contains(unit.rawValue) ? unit.rawValue : nil
        }

        self.id = domain.id
        self.householdID = domain.householdID
        self.productID = domain.productID
        self.variantID = domain.variantID
        self.customName = domain.customName
        self.quantityInBaseUnit = domain.quantityInBaseUnit.map { max(0, $0) }
        self.displayUnit = resolvedDisplay
        self.isManual = domain.isManual
        self.isPurchased = domain.isPurchased
        self.purchasedPriceTotal = domain.purchasedPriceTotal.map { max(0, $0) }
        self.periodStartDate = PostgresDateCodec.formatDateOnly(domain.periodStartDate)
        self.updatedAt = PostgresDateCodec.formatTimestamp(domain.updatedAt)
        self.deletedAt = domain.deletedAt.map(PostgresDateCodec.formatTimestamp)
    }

    func toDomain() -> ShoppingListItem {
        ShoppingListItem(
            id: id,
            householdID: householdID,
            productID: productID,
            variantID: variantID,
            customName: customName,
            quantityInBaseUnit: quantityInBaseUnit,
            displayUnit: displayUnit.flatMap(MeasurementUnit.init(rawValue:)),
            isManual: isManual,
            isPurchased: isPurchased,
            purchasedPriceTotal: purchasedPriceTotal,
            periodStartDate: PostgresDateCodec.parseDateOnly(periodStartDate) ?? Date(),
            updatedAt: PostgresDateCodec.parseTimestamp(updatedAt) ?? Date(),
            deletedAt: PostgresDateCodec.parseTimestamp(deletedAt)
        )
    }
}

struct RemotePurchaseRecordDTO: Codable, Sendable {
    let id: UUID
    let householdID: UUID
    let productID: UUID?
    let variantID: UUID?
    let itemName: String
    let quantityInBaseUnit: Double
    let totalPrice: Double
    let pricePerBaseUnit: Double
    let purchasedAt: String
    let purchasedBy: UUID?

    enum CodingKeys: String, CodingKey {
        case id
        case householdID = "household_id"
        case productID = "product_id"
        case variantID = "variant_id"
        case itemName = "item_name"
        case quantityInBaseUnit = "quantity_in_base_unit"
        case totalPrice = "total_price"
        case pricePerBaseUnit = "price_per_base_unit"
        case purchasedAt = "purchased_at"
        case purchasedBy = "purchased_by"
    }

    init(from domain: PurchaseRecord) {
        self.id = domain.id
        self.householdID = domain.householdID
        self.productID = domain.productID
        self.variantID = domain.variantID
        self.itemName = domain.itemName
        self.quantityInBaseUnit = max(0, domain.quantityInBaseUnit)
        self.totalPrice = max(0, domain.totalPrice)
        self.pricePerBaseUnit = max(0, domain.pricePerBaseUnit)
        self.purchasedAt = PostgresDateCodec.formatTimestamp(domain.purchasedAt)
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
            purchasedAt: PostgresDateCodec.parseTimestamp(purchasedAt) ?? Date(),
            purchasedBy: purchasedBy
        )
    }
}

struct RemoteWasteRecordDTO: Codable, Sendable {
    let id: UUID
    let householdID: UUID
    let productID: UUID?
    let itemName: String
    let category: String
    let baseUnit: String
    let quantityInBaseUnit: Double
    let estimatedLoss: Double
    let reason: String
    let wastedAt: String
    let recordedBy: UUID?
    let updatedAt: String
    let deletedAt: String?

    enum CodingKeys: String, CodingKey {
        case id
        case householdID = "household_id"
        case productID = "product_id"
        case itemName = "item_name"
        case category
        case baseUnit = "base_unit"
        case quantityInBaseUnit = "quantity_in_base_unit"
        case estimatedLoss = "estimated_loss"
        case reason
        case wastedAt = "wasted_at"
        case recordedBy = "recorded_by"
        case updatedAt = "updated_at"
        case deletedAt = "deleted_at"
    }

    init(from domain: WasteRecord) {
        self.id = domain.id
        self.householdID = domain.householdID
        self.productID = domain.productID
        self.itemName = domain.itemName
        self.category = domain.category.rawValue
        self.baseUnit = domain.baseUnit.rawValue
        self.quantityInBaseUnit = max(0, domain.quantityInBaseUnit)
        self.estimatedLoss = max(0, domain.estimatedLoss)
        self.reason = domain.reason.rawValue
        self.wastedAt = PostgresDateCodec.formatTimestamp(domain.wastedAt)
        self.recordedBy = domain.recordedBy
        self.updatedAt = PostgresDateCodec.formatTimestamp(domain.updatedAt)
        self.deletedAt = domain.deletedAt.map(PostgresDateCodec.formatTimestamp)
    }

    func toDomain() -> WasteRecord {
        WasteRecord(
            id: id,
            householdID: householdID,
            productID: productID,
            itemName: itemName,
            category: ProductCategory(rawValue: category) ?? .other,
            baseUnit: BaseUnit(rawValue: baseUnit) ?? .gram,
            quantityInBaseUnit: quantityInBaseUnit,
            estimatedLoss: estimatedLoss,
            reason: WasteReason(rawValue: reason) ?? .spoiled,
            wastedAt: PostgresDateCodec.parseTimestamp(wastedAt) ?? Date(),
            recordedBy: recordedBy,
            updatedAt: PostgresDateCodec.parseTimestamp(updatedAt) ?? Date(),
            deletedAt: PostgresDateCodec.parseTimestamp(deletedAt)
        )
    }
}

struct RemoteStoreDTO: Codable, Sendable {
    let id: UUID
    let slug: String
    let name: String
    let chain: String
    let city: String
    let isActive: Bool
    let updatedAt: String

    enum CodingKeys: String, CodingKey {
        case id
        case slug
        case name
        case chain
        case city
        case isActive = "is_active"
        case updatedAt = "updated_at"
    }

    func toDomain() -> Store {
        Store(
            id: id,
            slug: slug,
            name: name,
            chain: chain,
            city: city,
            isActive: isActive,
            updatedAt: PostgresDateCodec.parseTimestamp(updatedAt) ?? Date()
        )
    }
}

struct RemoteStoreProductPriceDTO: Codable, Sendable {
    let id: UUID
    let householdID: UUID?
    let storeID: UUID
    let productID: UUID
    let variantID: UUID?
    let pricePerBaseUnit: Double
    let sampleSkuName: String?
    let samplePackPrice: Double?
    let samplePackQtyBase: Double?
    let isPromo: Bool
    let source: String
    let fetchedAt: String
    let updatedAt: String
    let deletedAt: String?

    enum CodingKeys: String, CodingKey {
        case id
        case householdID = "household_id"
        case storeID = "store_id"
        case productID = "product_id"
        case variantID = "variant_id"
        case pricePerBaseUnit = "price_per_base_unit"
        case sampleSkuName = "sample_sku_name"
        case samplePackPrice = "sample_pack_price"
        case samplePackQtyBase = "sample_pack_qty_base"
        case isPromo = "is_promo"
        case source
        case fetchedAt = "fetched_at"
        case updatedAt = "updated_at"
        case deletedAt = "deleted_at"
    }

    init(from domain: StoreProductPrice) {
        self.id = domain.id
        self.householdID = domain.householdID
        self.storeID = domain.storeID
        self.productID = domain.productID
        self.variantID = domain.variantID
        self.pricePerBaseUnit = max(0, domain.pricePerBaseUnit)
        self.sampleSkuName = domain.sampleSkuName
        self.samplePackPrice = domain.samplePackPrice.map { max(0, $0) }
        self.samplePackQtyBase = domain.samplePackQtyBase.flatMap { $0 > 0 ? $0 : nil }
        self.isPromo = domain.isPromo
        self.source = domain.source.rawValue
        self.fetchedAt = PostgresDateCodec.formatTimestamp(domain.fetchedAt)
        self.updatedAt = PostgresDateCodec.formatTimestamp(domain.updatedAt)
        self.deletedAt = domain.deletedAt.map(PostgresDateCodec.formatTimestamp)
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
            source: StorePriceSource(rawValue: source) ?? .seed,
            fetchedAt: PostgresDateCodec.parseTimestamp(fetchedAt) ?? Date(),
            updatedAt: PostgresDateCodec.parseTimestamp(updatedAt) ?? Date(),
            deletedAt: PostgresDateCodec.parseTimestamp(deletedAt)
        )
    }
}

struct RemoteProfileNutritionRow: Decodable, Sendable {
    let id: UUID
    let nutritionGoal: PersonalNutritionProfile?
    let nutritionGoalUpdatedAt: String?

    enum CodingKeys: String, CodingKey {
        case id
        case nutritionGoal = "nutrition_goal"
        case nutritionGoalUpdatedAt = "nutrition_goal_updated_at"
    }
}

struct RemoteProfileNutritionPatchDTO: Encodable, Sendable {
    let nutritionGoal: PersonalNutritionProfile
    let nutritionGoalUpdatedAt: String

    enum CodingKeys: String, CodingKey {
        case nutritionGoal = "nutrition_goal"
        case nutritionGoalUpdatedAt = "nutrition_goal_updated_at"
    }

    init(profile: PersonalNutritionProfile) {
        self.nutritionGoal = profile
        self.nutritionGoalUpdatedAt = PostgresDateCodec.formatTimestamp(profile.updatedAt)
    }
}
