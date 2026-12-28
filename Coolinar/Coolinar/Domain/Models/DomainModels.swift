import Foundation

public enum ProductCategory: String, Codable, Sendable, CaseIterable, Hashable {
    case fruits
    case berries
    case citrus
    case vegetables
    case greens
    case mushrooms
    case meat
    case poultry
    case offal
    case fish
    case seafood
    case canned
    case dairy
    case cheese
    case eggs
    case bakery
    case grocery
    case sauces
    case grains
    case legumes
    case pasta
    case spices
    case nuts
    case driedFruits
    case frozen
    case coffeeTea
    case softDrinks
    case alcohol
    case sweets
    case snacks
    case other

    public var localizedTitle: String {
        switch self {
        case .fruits: return "Фрукты"
        case .berries: return "Ягоды"
        case .citrus: return "Цитрусовые"
        case .vegetables: return "Овощи"
        case .greens: return "Зелень и травы"
        case .mushrooms: return "Грибы"
        case .meat: return "Мясо"
        case .poultry: return "Птица"
        case .offal: return "Субпродукты"
        case .fish: return "Рыба"
        case .seafood: return "Морепродукты"
        case .canned: return "Консервы"
        case .dairy: return "Молочная продукция"
        case .cheese: return "Сыры"
        case .eggs: return "Яйца"
        case .bakery: return "Хлеб и выпечка"
        case .grocery: return "Бакалея"
        case .sauces: return "Соусы"
        case .grains: return "Крупы"
        case .legumes: return "Бобовые"
        case .pasta: return "Макароны"
        case .spices: return "Специи"
        case .nuts: return "Орехи и семена"
        case .driedFruits: return "Сухофрукты"
        case .frozen: return "Заморозка"
        case .coffeeTea: return "Кофе и чай"
        case .softDrinks: return "Напитки безалкогольные"
        case .alcohol: return "Напитки алкогольные"
        case .sweets: return "Мёд и сладости"
        case .snacks: return "Снеки"
        case .other: return "Другое"
        }
    }

    public static func fromCSV(_ raw: String) -> ProductCategory {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return allCases.first { $0.localizedTitle.caseInsensitiveCompare(trimmed) == .orderedSame } ?? .other
    }
}

public struct Product: Identifiable, Codable, Sendable, Hashable {
    public let id: UUID
    public let householdID: UUID?
    public var name: String
    public var nameEn: String?
    public var category: ProductCategory
    public var baseUnit: BaseUnit
    public var defaultDisplayUnit: MeasurementUnit
    public var iconName: String?
    public var isDefaultToTaste: Bool
    public var isAlwaysAvailable: Bool
    public var caloriesPer100: Double?
    public var proteinPer100: Double?
    public var fatPer100: Double?
    public var carbsPer100: Double?
    public var gramsPerPiece: Double?
    public var gramsPerPackage: Double?
    public var packageUnit: MeasurementUnit?
    public var updatedAt: Date
    public var deletedAt: Date?

    public var hasNutrition: Bool {
        caloriesPer100 != nil || proteinPer100 != nil || fatPer100 != nil || carbsPer100 != nil
    }

    public init(
        id: UUID = UUID(),
        householdID: UUID? = nil,
        name: String,
        nameEn: String? = nil,
        category: ProductCategory,
        baseUnit: BaseUnit,
        defaultDisplayUnit: MeasurementUnit? = nil,
        iconName: String? = nil,
        isDefaultToTaste: Bool = false,
        isAlwaysAvailable: Bool = false,
        caloriesPer100: Double? = nil,
        proteinPer100: Double? = nil,
        fatPer100: Double? = nil,
        carbsPer100: Double? = nil,
        gramsPerPiece: Double? = nil,
        gramsPerPackage: Double? = nil,
        packageUnit: MeasurementUnit? = nil,
        updatedAt: Date = Date(),
        deletedAt: Date? = nil
    ) {
        self.id = id
        self.householdID = householdID
        self.name = name
        self.nameEn = nameEn
        self.category = category
        self.baseUnit = baseUnit
        self.defaultDisplayUnit = defaultDisplayUnit ?? MeasurementUnit(rawValue: baseUnit.rawValue) ?? .piece
        self.iconName = iconName
        self.isDefaultToTaste = isDefaultToTaste
        self.isAlwaysAvailable = isAlwaysAvailable
        self.caloriesPer100 = caloriesPer100
        self.proteinPer100 = proteinPer100
        self.fatPer100 = fatPer100
        self.carbsPer100 = carbsPer100
        self.gramsPerPiece = gramsPerPiece
        self.gramsPerPackage = gramsPerPackage
        self.packageUnit = packageUnit
        self.updatedAt = updatedAt
        self.deletedAt = deletedAt
    }
}

public struct ProductVariant: Identifiable, Codable, Sendable, Hashable {
    public let id: UUID
    public let householdID: UUID?
    public let productID: UUID
    public var name: String
    public var brand: String?
    public var packageSizeInBaseUnit: Double?
    public var caloriesPer100: Double?
    public var proteinPer100: Double?
    public var fatPer100: Double?
    public var carbsPer100: Double?
    public var isDefaultChoice: Bool
    public var aliases: [String]
    public var updatedAt: Date
    public var deletedAt: Date?

    public var hasNutrition: Bool {
        caloriesPer100 != nil || proteinPer100 != nil || fatPer100 != nil || carbsPer100 != nil
    }

    public var displayTitle: String {
        if let brand, !brand.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return "\(brand) \(name)"
        }
        return name
    }

    public func effectiveProduct(over base: Product) -> Product {
        guard hasNutrition else { return base }
        var copy = base
        copy.caloriesPer100 = caloriesPer100 ?? base.caloriesPer100
        copy.proteinPer100 = proteinPer100 ?? base.proteinPer100
        copy.fatPer100 = fatPer100 ?? base.fatPer100
        copy.carbsPer100 = carbsPer100 ?? base.carbsPer100
        return copy
    }

    public init(
        id: UUID = UUID(),
        householdID: UUID? = nil,
        productID: UUID,
        name: String,
        brand: String? = nil,
        packageSizeInBaseUnit: Double? = nil,
        caloriesPer100: Double? = nil,
        proteinPer100: Double? = nil,
        fatPer100: Double? = nil,
        carbsPer100: Double? = nil,
        isDefaultChoice: Bool = false,
        aliases: [String] = [],
        updatedAt: Date = Date(),
        deletedAt: Date? = nil
    ) {
        self.id = id
        self.householdID = householdID
        self.productID = productID
        self.name = name
        self.brand = brand
        self.packageSizeInBaseUnit = packageSizeInBaseUnit.flatMap { $0 > 0 ? $0 : nil }
        self.caloriesPer100 = caloriesPer100
        self.proteinPer100 = proteinPer100
        self.fatPer100 = fatPer100
        self.carbsPer100 = carbsPer100
        self.isDefaultChoice = isDefaultChoice
        self.aliases = aliases
        self.updatedAt = updatedAt
        self.deletedAt = deletedAt
    }
}

public struct FridgeItem: Identifiable, Codable, Sendable, Hashable {
    public let id: UUID
    public let householdID: UUID
    public let productID: UUID
    public var variantID: UUID?
    public var quantityInBaseUnit: Double
    public var lastPricePerBaseUnit: Double?
    public var expiresAt: Date?
    public var updatedAt: Date
    public var deletedAt: Date?

    public init(
        id: UUID = UUID(),
        householdID: UUID,
        productID: UUID,
        variantID: UUID? = nil,
        quantityInBaseUnit: Double,
        lastPricePerBaseUnit: Double? = nil,
        expiresAt: Date? = nil,
        updatedAt: Date = Date(),
        deletedAt: Date? = nil
    ) {
        self.id = id
        self.householdID = householdID
        self.productID = productID
        self.variantID = variantID
        self.quantityInBaseUnit = max(0, quantityInBaseUnit)
        self.lastPricePerBaseUnit = lastPricePerBaseUnit
        self.expiresAt = expiresAt
        self.updatedAt = updatedAt
        self.deletedAt = deletedAt
    }
}

public enum RecipeCategory: String, Codable, Sendable, CaseIterable, Hashable {
    case saladsAndAppetizers = "salads_and_appetizers"
    case soups = "soups"
    case mainMeat = "main_meat"
    case mainPoultry = "main_poultry"
    case mainFishSeafood = "main_fish_seafood"
    case mainVegetarian = "main_vegetarian"
    case sidesSauces = "sides_sauces"
    case breadBaking = "bread_baking"
    case desserts = "desserts"
    case drinksAlcohol = "drinks_alcohol"
    case drinksNonAlcohol = "drinks_non_alcohol"
    case other = "other"

    public init(legacyRawValue: String) {
        if let direct = RecipeCategory(rawValue: legacyRawValue) {
            self = direct
            return
        }
        switch legacyRawValue {
        case "breakfast": self = .breadBaking
        case "soup": self = .soups
        case "main": self = .mainMeat
        case "salad": self = .saladsAndAppetizers
        case "dessert": self = .desserts
        case "snack": self = .other
        default: self = .other
        }
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let raw = try container.decode(String.self)
        self = RecipeCategory(legacyRawValue: raw)
    }

    public var localizedTitle: String {
        switch self {
        case .saladsAndAppetizers: return "Салаты и закуски"
        case .soups: return "Супы"
        case .mainMeat: return "Вторые блюда. Мясо"
        case .mainPoultry: return "Вторые блюда. Птица"
        case .mainFishSeafood: return "Вторые блюда. Рыба"
        case .mainVegetarian: return "Вегетарианские"
        case .sidesSauces: return "Гарниры и соусы"
        case .breadBaking: return "Хлеб и выпечка"
        case .desserts: return "Десерты"
        case .drinksAlcohol: return "Напитки. Алкоголь"
        case .drinksNonAlcohol: return "Напитки. Без алкоголя"
        case .other: return "Другое"
        }
    }
}

public enum RecipeDifficulty: String, Codable, Sendable, CaseIterable, Hashable {
    case easy
    case medium
    case hard

    public var localizedTitle: String {
        switch self {
        case .easy: return "Лёгкий"
        case .medium: return "Средний"
        case .hard: return "Сложный"
        }
    }

    public var starCount: Int {
        switch self {
        case .easy: return 1
        case .medium: return 2
        case .hard: return 3
        }
    }
}

public enum CookingMethod: String, Codable, Sendable, CaseIterable, Hashable {
    case stovetop = "boiling_stovetop"
    case frying = "pan_frying"
    case oven = "oven_baking"
    case stewing = "stewing"
    case steaming = "steaming"
    case grill = "grilling"
    case slowCooker = "slow_cooker"
    case airFryer = "air_fryer"
    case microwave = "microwave"
    case noCook = "no_cooking"

    public var localizedTitle: String {
        switch self {
        case .stovetop: return "Плита / Варка"
        case .frying: return "Жарка"
        case .oven: return "Духовка"
        case .stewing: return "Тушение"
        case .steaming: return "На пару"
        case .grill: return "Гриль"
        case .slowCooker: return "Мультиварка"
        case .airFryer: return "Аэрогриль"
        case .microwave: return "Микроволновка"
        case .noCook: return "Без готовки"
        }
    }
}

public enum RecipeStepKind: String, Codable, Sendable, Hashable {
    case text
    case timer
    case image
}

public struct RecipeStep: Identifiable, Codable, Sendable, Hashable {
    public let id: UUID
    public var order: Int
    public var kind: RecipeStepKind
    public var text: String
    public var timerSeconds: Int?
    public var imagePath: String?

    public init(
        id: UUID = UUID(),
        order: Int,
        kind: RecipeStepKind = .text,
        text: String = "",
        timerSeconds: Int? = nil,
        imagePath: String? = nil
    ) {
        self.id = id
        self.order = order
        self.kind = kind
        self.text = text
        self.timerSeconds = timerSeconds
        self.imagePath = imagePath
    }

    private enum CodingKeys: String, CodingKey {
        case id, order, kind, text, timerSeconds, imagePath
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decode(UUID.self, forKey: .id)
        self.order = try container.decode(Int.self, forKey: .order)
        self.kind = try container.decodeIfPresent(RecipeStepKind.self, forKey: .kind) ?? .text
        self.text = try container.decodeIfPresent(String.self, forKey: .text) ?? ""
        self.timerSeconds = try container.decodeIfPresent(Int.self, forKey: .timerSeconds)
        self.imagePath = try container.decodeIfPresent(String.self, forKey: .imagePath)
    }
}

public struct RecipeIngredient: Identifiable, Codable, Sendable, Hashable {
    public let id: UUID
    public let productID: UUID
    public var variantID: UUID?
    public var quantity: Double
    public var unit: MeasurementUnit
    public var isOptional: Bool
    public var sortOrder: Int

    public init(
        id: UUID = UUID(),
        productID: UUID,
        variantID: UUID? = nil,
        quantity: Double,
        unit: MeasurementUnit,
        isOptional: Bool = false,
        sortOrder: Int = 0
    ) {
        self.id = id
        self.productID = productID
        self.variantID = variantID
        self.quantity = quantity
        self.unit = unit
        self.isOptional = isOptional
        self.sortOrder = sortOrder
    }
}

public struct Recipe: Identifiable, Codable, Sendable, Hashable {
    public let id: UUID
    public let householdID: UUID
    public var title: String
    public var descriptionText: String
    public var category: RecipeCategory
    public var difficulty: RecipeDifficulty
    public var cookingMethod: CookingMethod?
    public var prepTimeMinutes: Int?
    public var baseServings: Int
    public var isFavorite: Bool
    public var ingredients: [RecipeIngredient]
    public var steps: [RecipeStep]
    public var imagePath: String?
    public var updatedAt: Date
    public var deletedAt: Date?

    public init(
        id: UUID = UUID(),
        householdID: UUID,
        title: String,
        descriptionText: String = "",
        category: RecipeCategory,
        difficulty: RecipeDifficulty = .easy,
        cookingMethod: CookingMethod? = nil,
        prepTimeMinutes: Int? = nil,
        baseServings: Int = 2,
        isFavorite: Bool = false,
        ingredients: [RecipeIngredient] = [],
        steps: [RecipeStep] = [],
        imagePath: String? = nil,
        updatedAt: Date = Date(),
        deletedAt: Date? = nil
    ) {
        self.id = id
        self.householdID = householdID
        self.title = title
        self.descriptionText = descriptionText
        self.category = category
        self.difficulty = difficulty
        self.cookingMethod = cookingMethod
        self.prepTimeMinutes = prepTimeMinutes
        self.baseServings = max(1, baseServings)
        self.isFavorite = isFavorite
        self.ingredients = ingredients
        self.steps = steps
        self.imagePath = imagePath
        self.updatedAt = updatedAt
        self.deletedAt = deletedAt
    }
}

public struct RecipeIngredientGroup: Identifiable, Sendable, Hashable {
    public let category: ProductCategory
    public let ingredients: [RecipeIngredient]

    public var id: ProductCategory { category }

    public init(category: ProductCategory, ingredients: [RecipeIngredient]) {
        self.category = category
        self.ingredients = ingredients
    }
}

public extension Recipe {
    static func groupIngredientsByCategory(
        _ ingredients: [RecipeIngredient],
        productsByID: [UUID: Product]
    ) -> [RecipeIngredientGroup] {
        var bucket: [ProductCategory: [RecipeIngredient]] = [:]
        for ingredient in ingredients {
            let category = productsByID[ingredient.productID]?.category ?? .other
            bucket[category, default: []].append(ingredient)
        }

        return ProductCategory.allCases.compactMap { category in
            guard let list = bucket[category], !list.isEmpty else { return nil }
            let sorted = list.sorted { lhs, rhs in
                let lhsName = productsByID[lhs.productID]?.name ?? ""
                let rhsName = productsByID[rhs.productID]?.name ?? ""
                let cmp = lhsName.localizedCaseInsensitiveCompare(rhsName)
                if cmp != .orderedSame {
                    return cmp == .orderedAscending
                }
                if lhs.sortOrder != rhs.sortOrder {
                    return lhs.sortOrder < rhs.sortOrder
                }
                return lhs.id.uuidString < rhs.id.uuidString
            }
            return RecipeIngredientGroup(category: category, ingredients: sorted)
        }
    }

    func groupedIngredients(productsByID: [UUID: Product]) -> [RecipeIngredientGroup] {
        Self.groupIngredientsByCategory(ingredients, productsByID: productsByID)
    }

    static func sortedIngredientsByCategory(
        _ ingredients: [RecipeIngredient],
        productsByID: [UUID: Product]
    ) -> [RecipeIngredient] {
        groupIngredientsByCategory(ingredients, productsByID: productsByID).flatMap(\.ingredients)
    }

    func sortedIngredientsByCategory(productsByID: [UUID: Product]) -> [RecipeIngredient] {
        Self.sortedIngredientsByCategory(ingredients, productsByID: productsByID)
    }
}

public enum MealType: String, Codable, Sendable, CaseIterable, Hashable {
    case breakfast
    case lunch
    case dinner
    case snack

    public var localizedTitle: String {
        switch self {
        case .breakfast: return "Завтрак"
        case .lunch: return "Обед"
        case .dinner: return "Ужин"
        case .snack: return "Перекус"
        }
    }
}

public enum MealSlotStatus: String, Codable, Sendable, Hashable {
    case planned
    case cooked
    case coveredByPrepared = "covered_by_prepared"
    case consumed
    case skipped

    public var isCooked: Bool {
        self == .cooked || self == .coveredByPrepared || self == .consumed
    }
}

public struct MealSlot: Identifiable, Codable, Sendable, Hashable {
    public let id: UUID
    public let householdID: UUID
    public var date: Date
    public var mealType: MealType
    public let recipeID: UUID?
    public let productID: UUID?
    public var productQuantityInBaseUnit: Double?
    public var servings: Int
    public var status: MealSlotStatus
    public var preparedDishID: UUID?
    public var updatedAt: Date
    public var deletedAt: Date?

    public var isProductSlot: Bool {
        productID != nil && recipeID == nil
    }

    public init(
        id: UUID = UUID(),
        householdID: UUID,
        date: Date,
        mealType: MealType,
        recipeID: UUID? = nil,
        productID: UUID? = nil,
        productQuantityInBaseUnit: Double? = nil,
        servings: Int = 2,
        status: MealSlotStatus = .planned,
        preparedDishID: UUID? = nil,
        updatedAt: Date = Date(),
        deletedAt: Date? = nil
    ) {
        self.id = id
        self.householdID = householdID
        self.date = date
        self.mealType = mealType
        self.recipeID = recipeID
        self.productID = productID
        self.productQuantityInBaseUnit = productQuantityInBaseUnit.map { max(0, $0) }
        self.servings = max(1, servings)
        self.status = status
        self.preparedDishID = preparedDishID
        self.updatedAt = updatedAt
        self.deletedAt = deletedAt
    }
}

public struct PreparedDish: Identifiable, Codable, Sendable, Hashable {
    public let id: UUID
    public let householdID: UUID
    public let recipeID: UUID
    public var cookedServings: Int
    public var remainingServings: Int
    public var cookedAt: Date
    public var expiresAt: Date?
    public var updatedAt: Date
    public var deletedAt: Date?

    public init(
        id: UUID = UUID(),
        householdID: UUID,
        recipeID: UUID,
        cookedServings: Int,
        remainingServings: Int? = nil,
        cookedAt: Date = Date(),
        expiresAt: Date? = nil,
        updatedAt: Date = Date(),
        deletedAt: Date? = nil
    ) {
        self.id = id
        self.householdID = householdID
        self.recipeID = recipeID
        self.cookedServings = max(1, cookedServings)
        self.remainingServings = max(0, remainingServings ?? cookedServings)
        self.cookedAt = cookedAt
        self.expiresAt = expiresAt
        self.updatedAt = updatedAt
        self.deletedAt = deletedAt
    }
}

public struct ShoppingListItem: Identifiable, Codable, Sendable, Hashable {
    public let id: UUID
    public let householdID: UUID
    public let productID: UUID?
    public var variantID: UUID?
    public var customName: String?
    public var quantityInBaseUnit: Double?
    public var displayUnit: MeasurementUnit?
    public var isManual: Bool
    public var isPurchased: Bool
    public var purchasedPriceTotal: Double?
    public var periodStartDate: Date
    public var updatedAt: Date
    public var deletedAt: Date?

    public init(
        id: UUID = UUID(),
        householdID: UUID,
        productID: UUID? = nil,
        variantID: UUID? = nil,
        customName: String? = nil,
        quantityInBaseUnit: Double? = nil,
        displayUnit: MeasurementUnit? = nil,
        isManual: Bool = true,
        isPurchased: Bool = false,
        purchasedPriceTotal: Double? = nil,
        periodStartDate: Date = Date(),
        updatedAt: Date = Date(),
        deletedAt: Date? = nil
    ) {
        self.id = id
        self.householdID = householdID
        self.productID = productID
        self.variantID = variantID
        self.customName = customName
        self.quantityInBaseUnit = quantityInBaseUnit
        self.displayUnit = displayUnit
        self.isManual = isManual
        self.isPurchased = isPurchased
        self.purchasedPriceTotal = purchasedPriceTotal
        self.periodStartDate = periodStartDate
        self.updatedAt = updatedAt
        self.deletedAt = deletedAt
    }
}

public struct PurchaseRecord: Identifiable, Codable, Sendable, Hashable {
    public let id: UUID
    public let householdID: UUID
    public let productID: UUID?
    public var variantID: UUID?
    public var itemName: String
    public var quantityInBaseUnit: Double
    public var totalPrice: Double
    public var pricePerBaseUnit: Double
    public var purchasedAt: Date
    public var purchasedBy: UUID?

    public init(
        id: UUID = UUID(),
        householdID: UUID,
        productID: UUID? = nil,
        variantID: UUID? = nil,
        itemName: String,
        quantityInBaseUnit: Double,
        totalPrice: Double,
        pricePerBaseUnit: Double,
        purchasedAt: Date = Date(),
        purchasedBy: UUID? = nil
    ) {
        self.id = id
        self.householdID = householdID
        self.productID = productID
        self.variantID = variantID
        self.itemName = itemName
        self.quantityInBaseUnit = quantityInBaseUnit
        self.totalPrice = totalPrice
        self.pricePerBaseUnit = pricePerBaseUnit
        self.purchasedAt = purchasedAt
        self.purchasedBy = purchasedBy
    }
}

public enum WasteReason: String, Codable, Sendable, CaseIterable, Hashable {
    case expired
    case spoiled
    case other

    public var localizedTitle: String {
        switch self {
        case .expired: return "Истёк срок"
        case .spoiled: return "Испортилось"
        case .other: return "Выброшено"
        }
    }
}

public struct WasteRecord: Identifiable, Codable, Sendable, Hashable {
    public let id: UUID
    public let householdID: UUID
    public let productID: UUID?
    public var itemName: String
    public var category: ProductCategory
    public var baseUnit: BaseUnit
    public var quantityInBaseUnit: Double
    public var estimatedLoss: Double
    public var reason: WasteReason
    public var wastedAt: Date
    public var recordedBy: UUID?
    public var updatedAt: Date
    public var deletedAt: Date?

    public init(
        id: UUID = UUID(),
        householdID: UUID,
        productID: UUID? = nil,
        itemName: String,
        category: ProductCategory = .other,
        baseUnit: BaseUnit = .gram,
        quantityInBaseUnit: Double,
        estimatedLoss: Double,
        reason: WasteReason = .spoiled,
        wastedAt: Date = Date(),
        recordedBy: UUID? = nil,
        updatedAt: Date = Date(),
        deletedAt: Date? = nil
    ) {
        self.id = id
        self.householdID = householdID
        self.productID = productID
        self.itemName = itemName
        self.category = category
        self.baseUnit = baseUnit
        self.quantityInBaseUnit = max(0, quantityInBaseUnit)
        self.estimatedLoss = max(0, estimatedLoss)
        self.reason = reason
        self.wastedAt = wastedAt
        self.recordedBy = recordedBy
        self.updatedAt = updatedAt
        self.deletedAt = deletedAt
    }
}

public enum CoolinarCurrency {
    public static let defaultCode = "BYN"
    private static let storageKey = "coolinarCurrencyCode"

    public static var currentCode: String {
        get { UserDefaults.standard.string(forKey: storageKey) ?? defaultCode }
        set { UserDefaults.standard.set(newValue, forKey: storageKey) }
    }

    public static var currentSymbol: String {
        symbol(for: currentCode)
    }

    public static func symbol(for code: String) -> String {
        switch code {
        case "BYN": return "BYN"
        case "RUB": return "₽"
        case "USD": return "$"
        case "EUR": return "€"
        default: return code
        }
    }
}

public enum BudgetPeriod: String, Codable, Sendable, CaseIterable, Hashable {
    case week
    case month

    public var localizedTitle: String {
        switch self {
        case .week: return "Неделя"
        case .month: return "Месяц"
        }
    }

    public var genitiveTitle: String {
        switch self {
        case .week: return "неделю"
        case .month: return "месяц"
        }
    }
}

public struct Store: Identifiable, Codable, Sendable, Hashable {
    public let id: UUID
    public let slug: String
    public var name: String
    public var chain: String
    public var city: String
    public var isActive: Bool
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        slug: String,
        name: String,
        chain: String,
        city: String = "Минск",
        isActive: Bool = true,
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.slug = slug
        self.name = name
        self.chain = chain
        self.city = city
        self.isActive = isActive
        self.updatedAt = updatedAt
    }
}

public enum StorePriceSource: String, Codable, Sendable, Hashable {
    case seed
    case scraper
    case receipt
    case manual
}

public struct StoreProductPrice: Identifiable, Codable, Sendable, Hashable {
    public let id: UUID
    public let householdID: UUID?
    public let storeID: UUID
    public let productID: UUID
    public var variantID: UUID?
    public var pricePerBaseUnit: Double
    public var sampleSkuName: String?
    public var samplePackPrice: Double?
    public var samplePackQtyBase: Double?
    public var isPromo: Bool
    public var source: StorePriceSource
    public var fetchedAt: Date
    public var updatedAt: Date
    public var deletedAt: Date?

    public init(
        id: UUID = UUID(),
        householdID: UUID? = nil,
        storeID: UUID,
        productID: UUID,
        variantID: UUID? = nil,
        pricePerBaseUnit: Double,
        sampleSkuName: String? = nil,
        samplePackPrice: Double? = nil,
        samplePackQtyBase: Double? = nil,
        isPromo: Bool = false,
        source: StorePriceSource = .seed,
        fetchedAt: Date = Date(),
        updatedAt: Date = Date(),
        deletedAt: Date? = nil
    ) {
        self.id = id
        self.householdID = householdID
        self.storeID = storeID
        self.productID = productID
        self.variantID = variantID
        self.pricePerBaseUnit = max(0, pricePerBaseUnit)
        self.sampleSkuName = sampleSkuName
        self.samplePackPrice = samplePackPrice.map { max(0, $0) }
        self.samplePackQtyBase = samplePackQtyBase.flatMap { $0 > 0 ? $0 : nil }
        self.isPromo = isPromo
        self.source = source
        self.fetchedAt = fetchedAt
        self.updatedAt = updatedAt
        self.deletedAt = deletedAt
    }
}

public struct PlannerSettings: Codable, Sendable, Hashable {
    public let householdID: UUID
    public var defaultServings: Int
    public var cookingWeekdays: [Int]
    public var enabledMealTypes: [MealType]
    public var currency: String
    public var budgetPeriod: BudgetPeriod
    public var weeklyBudgetLimit: Double?
    public var monthlyBudgetLimit: Double?
    public var dailyCalorieLimit: Double?
    public var preferredStoreID: UUID?
    public var updatedAt: Date

    public var activeBudgetLimit: Double? {
        let candidate = budgetPeriod == .week ? weeklyBudgetLimit : monthlyBudgetLimit
        guard let candidate, candidate > 0 else { return nil }
        return candidate
    }

    public init(
        householdID: UUID,
        defaultServings: Int = 2,
        cookingWeekdays: [Int] = [1, 3, 6],
        enabledMealTypes: [MealType] = [.breakfast, .lunch, .dinner],
        currency: String = CoolinarCurrency.defaultCode,
        budgetPeriod: BudgetPeriod = .week,
        weeklyBudgetLimit: Double? = nil,
        monthlyBudgetLimit: Double? = nil,
        dailyCalorieLimit: Double? = nil,
        preferredStoreID: UUID? = nil,
        updatedAt: Date = Date()
    ) {
        self.householdID = householdID
        self.defaultServings = max(1, defaultServings)
        self.cookingWeekdays = cookingWeekdays
        self.enabledMealTypes = enabledMealTypes
        self.currency = currency
        self.budgetPeriod = budgetPeriod
        self.weeklyBudgetLimit = weeklyBudgetLimit.flatMap { $0 > 0 ? $0 : nil }
        self.monthlyBudgetLimit = monthlyBudgetLimit.flatMap { $0 > 0 ? $0 : nil }
        self.dailyCalorieLimit = dailyCalorieLimit.flatMap { $0 > 0 ? $0 : nil }
        self.preferredStoreID = preferredStoreID
        self.updatedAt = updatedAt
    }
}
