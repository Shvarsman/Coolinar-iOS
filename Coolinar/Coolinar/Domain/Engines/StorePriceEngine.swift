import Foundation

public struct StorePriceEntry: Identifiable, Sendable, Equatable {
    public var id: UUID { store.id }
    public let store: Store
    public let pricePerBaseUnit: Double
    public let source: StorePriceSource
    public let isPromo: Bool
    public let fetchedAt: Date
    public let isCheapest: Bool
    public let isPreferred: Bool
    public let isHouseholdPrice: Bool

    public init(
        store: Store,
        pricePerBaseUnit: Double,
        source: StorePriceSource,
        isPromo: Bool,
        fetchedAt: Date,
        isCheapest: Bool,
        isPreferred: Bool,
        isHouseholdPrice: Bool
    ) {
        self.store = store
        self.pricePerBaseUnit = pricePerBaseUnit
        self.source = source
        self.isPromo = isPromo
        self.fetchedAt = fetchedAt
        self.isCheapest = isCheapest
        self.isPreferred = isPreferred
        self.isHouseholdPrice = isHouseholdPrice
    }
}

public struct ProductStorePriceSummary: Sendable, Equatable {
    public let productID: UUID
    public let variantID: UUID?
    public let averagePricePerBaseUnit: Double?
    public let cheapestPricePerBaseUnit: Double?
    public let cheapestStoreID: UUID?
    public let entries: [StorePriceEntry]
    public let isAggregatedFromVariants: Bool

    public var isEmpty: Bool { entries.isEmpty }

    public init(
        productID: UUID,
        variantID: UUID?,
        averagePricePerBaseUnit: Double?,
        cheapestPricePerBaseUnit: Double?,
        cheapestStoreID: UUID?,
        entries: [StorePriceEntry],
        isAggregatedFromVariants: Bool
    ) {
        self.productID = productID
        self.variantID = variantID
        self.averagePricePerBaseUnit = averagePricePerBaseUnit
        self.cheapestPricePerBaseUnit = cheapestPricePerBaseUnit
        self.cheapestStoreID = cheapestStoreID
        self.entries = entries
        self.isAggregatedFromVariants = isAggregatedFromVariants
    }
}

/// Движок 3-уровневого выбора цены (личная → выбранный магазин → средняя по магазинам)
/// и сводки сравнения цен по магазинам Беларуси.
public enum StorePriceEngine {
    public static func standardUnitFactor(for baseUnit: BaseUnit) -> Double {
        baseUnit == .piece ? 1 : 1000
    }

    public static func standardUnitLabel(for baseUnit: BaseUnit) -> String {
        switch baseUnit {
        case .gram: return "кг"
        case .milliliter: return "л"
        case .piece: return "шт"
        }
    }

    public static func formatStandardValue(_ pricePerBaseUnit: Double, baseUnit: BaseUnit) -> String {
        let standard = max(0, pricePerBaseUnit * standardUnitFactor(for: baseUnit))
        let rounded = (standard * 100).rounded() / 100
        return String(format: "%.2f", rounded)
    }

    public static func formatStandardPrice(
        _ pricePerBaseUnit: Double,
        baseUnit: BaseUnit,
        currencySymbol: String = CoolinarCurrency.currentSymbol
    ) -> String {
        "\(formatStandardValue(pricePerBaseUnit, baseUnit: baseUnit)) \(currencySymbol)/\(standardUnitLabel(for: baseUnit))"
    }

    public static func formatAmount(_ amount: Double, currencySymbol: String = CoolinarCurrency.currentSymbol) -> String {
        let rounded = (max(0, amount) * 100).rounded() / 100
        if rounded >= 100 || rounded.truncatingRemainder(dividingBy: 1) == 0 {
            return "\(Int(rounded.rounded())) \(currencySymbol)"
        }
        return "\(String(format: "%.2f", rounded)) \(currencySymbol)"
    }

    /// 3-уровневый приоритет цены строго в разрезе магазинов (за базовую единицу `г`/`мл`/`шт`):
    /// 1. Цена выбранного `preferredStoreID` (с учётом `variantID` или ⭐ привычного варианта; household-цена перекрывает системную того же магазина).
    /// 2. Средняя цена по всем магазинам (если выбранный магазин не задан или в нём нет цены).
    /// 3. Legacy-фолбэк на `FridgeItem.lastPricePerBaseUnit`, только если в `storePrices` вообще нет цен для продукта.
    public static func resolveUnitPrice(
        productID: UUID,
        variantID: UUID?,
        fridgeItems: [FridgeItem],
        variantsByID: [UUID: ProductVariant] = [:],
        storePrices: [StoreProductPrice] = [],
        preferredStoreID: UUID? = nil
    ) -> Double? {
        let defaultVariantID = variantsByID.values.first {
            $0.deletedAt == nil && $0.productID == productID && $0.isDefaultChoice
        }?.id

        let effectivePrices = deduplicatedActivePrices(for: productID, from: storePrices)

        if !effectivePrices.isEmpty {
            // 1. Цена строго выбранного магазина
            if let preferredStoreID {
                let storeRows = effectivePrices.filter { $0.storeID == preferredStoreID }
                if let resolved = resolveFromStorePool(
                    storeRows,
                    variantID: variantID,
                    defaultVariantID: defaultVariantID
                ) {
                    return resolved
                }
            }

            // 2. Средняя цена по всем магазинам
            if let average = resolveAverage(
                from: effectivePrices,
                variantID: variantID,
                defaultVariantID: defaultVariantID
            ) {
                return average
            }
        }

        // 3. Legacy-фолбэк для товаров без записей цен по магазинам
        let activeFridge = fridgeItems.filter {
            $0.deletedAt == nil && $0.productID == productID && ($0.lastPricePerBaseUnit ?? 0) > 0
        }
        if let variantID {
            return activeFridge
                .filter { $0.variantID == variantID }
                .sorted { $0.updatedAt > $1.updatedAt }
                .first?.lastPricePerBaseUnit
        }
        return activeFridge
            .sorted { lhs, rhs in
                let lDefault = lhs.variantID == defaultVariantID && defaultVariantID != nil
                let rDefault = rhs.variantID == defaultVariantID && defaultVariantID != nil
                if lDefault != rDefault { return lDefault }
                return lhs.updatedAt > rhs.updatedAt
            }
            .first?.lastPricePerBaseUnit
    }

    /// Возвращает цену строго в указанном магазине (без фолбэка на другие магазины и `FridgeItem`).
    public static func resolveExactStoreUnitPrice(
        productID: UUID,
        variantID: UUID?,
        storeID: UUID,
        storePrices: [StoreProductPrice]
    ) -> Double? {
        let storeRows = deduplicatedActivePrices(for: productID, from: storePrices)
            .filter { $0.storeID == storeID }
        if let exact = storeRows.first(where: { $0.variantID == variantID }) {
            return exact.pricePerBaseUnit
        }
        if variantID != nil, let base = storeRows.first(where: { $0.variantID == nil }) {
            return base.pricePerBaseUnit
        }
        return nil
    }

    /// Возвращает новую/обновлённую запись цены домохозяйства для конкретного магазина,
    /// только если новая цена отличается от текущей цены **этого** магазина.
    /// Переиспользует `id` существующей активной household-записи, чтобы upsert не конфликтовал с уникальным индексом.
    public static func updatedStorePriceIfChanged(
        householdID: UUID,
        storeID: UUID,
        productID: UUID,
        variantID: UUID?,
        purchasedUnitPrice: Double,
        existingStorePrices: [StoreProductPrice],
        source: StorePriceSource = .manual,
        now: Date = Date()
    ) -> StoreProductPrice? {
        guard purchasedUnitPrice > 0 else { return nil }

        let activeMatching = existingStorePrices.filter {
            $0.deletedAt == nil &&
            $0.storeID == storeID &&
            $0.productID == productID &&
            $0.variantID == variantID
        }
        let existingHousehold = activeMatching
            .filter { $0.householdID == householdID }
            .max { lhs, rhs in
                if lhs.fetchedAt != rhs.fetchedAt { return lhs.fetchedAt < rhs.fetchedAt }
                return lhs.updatedAt < rhs.updatedAt
            }
        let effectiveCurrent = existingHousehold ?? activeMatching
            .filter { $0.householdID == nil }
            .max { lhs, rhs in
                if lhs.fetchedAt != rhs.fetchedAt { return lhs.fetchedAt < rhs.fetchedAt }
                return lhs.updatedAt < rhs.updatedAt
            }

        if let current = effectiveCurrent,
           abs(current.pricePerBaseUnit - purchasedUnitPrice) <= 0.00001 {
            return nil
        }

        return StoreProductPrice(
            id: existingHousehold?.id ?? UUID(),
            householdID: householdID,
            storeID: storeID,
            productID: productID,
            variantID: variantID,
            pricePerBaseUnit: purchasedUnitPrice,
            isPromo: false,
            source: source,
            fetchedAt: now,
            updatedAt: now,
            deletedAt: nil
        )
    }

    /// Строит сводку цен продукта по всем магазинам с выделением самого дешёвого магазина.
    /// При указанном `variantID` цены других разновидностей не подмешиваются.
    public static func summarizePrices(
        forProductID productID: UUID,
        variantID: UUID?,
        stores: [Store],
        storePrices: [StoreProductPrice],
        preferredStoreID: UUID? = nil
    ) -> ProductStorePriceSummary {
        let storesByID = Dictionary(uniqueKeysWithValues: stores.filter(\.isActive).map { ($0.id, $0) })
        let deduped = deduplicatedActivePrices(for: productID, from: storePrices)
            .filter { storesByID[$0.storeID] != nil }

        var rawEntries: [(store: Store, price: Double, source: StorePriceSource, isPromo: Bool, fetchedAt: Date, isHousehold: Bool)] = []
        var isAggregatedFromVariants = false

        if let variantID {
            let matching = deduped.filter { $0.variantID == variantID }
            rawEntries = matching.compactMap { row in
                guard let store = storesByID[row.storeID] else { return nil }
                return (store, row.pricePerBaseUnit, row.source, row.isPromo, row.fetchedAt, row.householdID != nil)
            }
        } else {
            let baseRows = deduped.filter { $0.variantID == nil }
            if !baseRows.isEmpty {
                rawEntries = baseRows.compactMap { row in
                    guard let store = storesByID[row.storeID] else { return nil }
                    return (store, row.pricePerBaseUnit, row.source, row.isPromo, row.fetchedAt, row.householdID != nil)
                }
            } else if !deduped.isEmpty {
                isAggregatedFromVariants = true
                let groupedByStore = Dictionary(grouping: deduped, by: \.storeID)
                rawEntries = groupedByStore.compactMap { storeID, rows in
                    guard let store = storesByID[storeID], !rows.isEmpty else { return nil }
                    let avg = rows.reduce(0) { $0 + $1.pricePerBaseUnit } / Double(rows.count)
                    let freshest = rows.max { $0.fetchedAt < $1.fetchedAt }!
                    let hasPromo = rows.contains(where: \.isPromo)
                    let hasHousehold = rows.contains { $0.householdID != nil }
                    return (store, avg, freshest.source, hasPromo, freshest.fetchedAt, hasHousehold)
                }
            }
        }

        guard !rawEntries.isEmpty else {
            return ProductStorePriceSummary(
                productID: productID,
                variantID: variantID,
                averagePricePerBaseUnit: nil,
                cheapestPricePerBaseUnit: nil,
                cheapestStoreID: nil,
                entries: [],
                isAggregatedFromVariants: isAggregatedFromVariants
            )
        }

        let sorted = rawEntries.sorted { lhs, rhs in
            if abs(lhs.price - rhs.price) > 0.000001 {
                return lhs.price < rhs.price
            }
            return lhs.store.name.localizedCaseInsensitiveCompare(rhs.store.name) == .orderedAscending
        }

        let minPrice = sorted[0].price
        let avgPrice = sorted.reduce(0) { $0 + $1.price } / Double(sorted.count)

        let entries = sorted.map { item in
            StorePriceEntry(
                store: item.store,
                pricePerBaseUnit: item.price,
                source: item.source,
                isPromo: item.isPromo,
                fetchedAt: item.fetchedAt,
                isCheapest: abs(item.price - minPrice) <= 0.000001,
                isPreferred: item.store.id == preferredStoreID,
                isHouseholdPrice: item.isHousehold
            )
        }

        return ProductStorePriceSummary(
            productID: productID,
            variantID: variantID,
            averagePricePerBaseUnit: avgPrice,
            cheapestPricePerBaseUnit: minPrice,
            cheapestStoreID: entries.first?.store.id,
            entries: entries,
            isAggregatedFromVariants: isAggregatedFromVariants
        )
    }

    private struct StoreVariantKey: Hashable {
        let storeID: UUID
        let variantID: UUID?
    }

    private static func deduplicatedActivePrices(
        for productID: UUID,
        from prices: [StoreProductPrice]
    ) -> [StoreProductPrice] {
        var bestByKey: [StoreVariantKey: StoreProductPrice] = [:]
        for price in prices where price.deletedAt == nil && price.productID == productID && price.pricePerBaseUnit > 0 {
            let key = StoreVariantKey(storeID: price.storeID, variantID: price.variantID)
            if let existing = bestByKey[key] {
                if isHigherPriority(price, than: existing) {
                    bestByKey[key] = price
                }
            } else {
                bestByKey[key] = price
            }
        }
        return Array(bestByKey.values)
    }

    private static func isHigherPriority(_ candidate: StoreProductPrice, than current: StoreProductPrice) -> Bool {
        let candidateIsHousehold = candidate.householdID != nil
        let currentIsHousehold = current.householdID != nil
        if candidateIsHousehold != currentIsHousehold {
            return candidateIsHousehold
        }
        if candidate.fetchedAt != current.fetchedAt {
            return candidate.fetchedAt > current.fetchedAt
        }
        return candidate.updatedAt > current.updatedAt
    }

    private static func resolveFromStorePool(
        _ rows: [StoreProductPrice],
        variantID: UUID?,
        defaultVariantID: UUID?
    ) -> Double? {
        guard !rows.isEmpty else { return nil }
        if let variantID {
            if let exact = rows.first(where: { $0.variantID == variantID }) {
                return exact.pricePerBaseUnit
            }
            if let base = rows.first(where: { $0.variantID == nil }) {
                return base.pricePerBaseUnit
            }
            return nil
        }
        if let defaultVariantID, let preferred = rows.first(where: { $0.variantID == defaultVariantID }) {
            return preferred.pricePerBaseUnit
        }
        if let base = rows.first(where: { $0.variantID == nil }) {
            return base.pricePerBaseUnit
        }
        return rows.reduce(0) { $0 + $1.pricePerBaseUnit } / Double(rows.count)
    }

    private static func resolveAverage(
        from rows: [StoreProductPrice],
        variantID: UUID?,
        defaultVariantID: UUID?
    ) -> Double? {
        if let variantID {
            let exact = rows.filter { $0.variantID == variantID }
            if !exact.isEmpty {
                return exact.reduce(0) { $0 + $1.pricePerBaseUnit } / Double(exact.count)
            }
            let base = rows.filter { $0.variantID == nil }
            if !base.isEmpty {
                return base.reduce(0) { $0 + $1.pricePerBaseUnit } / Double(base.count)
            }
            return nil
        }

        if let defaultVariantID {
            let preferred = rows.filter { $0.variantID == defaultVariantID }
            if !preferred.isEmpty {
                return preferred.reduce(0) { $0 + $1.pricePerBaseUnit } / Double(preferred.count)
            }
        }
        let base = rows.filter { $0.variantID == nil }
        if !base.isEmpty {
            return base.reduce(0) { $0 + $1.pricePerBaseUnit } / Double(base.count)
        }
        return rows.reduce(0) { $0 + $1.pricePerBaseUnit } / Double(rows.count)
    }
}
