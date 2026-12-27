import Foundation
import SwiftData
import CryptoKit

/// Заполняет локальную БД базовым каталогом продуктов из `seed_products.csv` (идемпотентно)
/// и дозаполняет КБЖУ у уже существующих системных продуктов.
enum CatalogSeeder {
    static func seedIfNeeded(context: ModelContext) {
        let existingCount = (try? context.fetchCount(FetchDescriptor<ProductEntity>())) ?? 0
        if existingCount >= 50 {
            backfillNutritionIfNeeded(context: context)
            syncSystemCatalogFromCSVIfNeeded(context: context)
            seedDefaultVariantsIfNeeded(context: context)
            seedDefaultStoresAndPricesIfNeeded(context: context)
            return
        }

        // Очищаем старый минимальный сид, если он был до подключения seed_products.csv
        if existingCount > 0 {
            if let old = try? context.fetch(FetchDescriptor<ProductEntity>(predicate: #Predicate { $0.householdID == nil })) {
                for item in old { context.delete(item) }
            }
        }

        if let csvURL = Bundle.main.url(forResource: "seed_products", withExtension: "csv"),
           let content = try? String(contentsOf: csvURL, encoding: .utf8) {
            seedFromCSV(content, context: context)
        } else {
            seedFallback(context: context)
        }
        seedDefaultVariantsIfNeeded(context: context)
        seedDefaultStoresAndPricesIfNeeded(context: context)
    }

    private static let defaultStores: [Store] = [
        Store(id: UUID(uuidString: "50000000-0000-4000-8000-000000000001")!, slug: "edostavka", name: "Едоставка (Евроопт)", chain: "Евроопт", city: "Минск", updatedAt: Date(timeIntervalSince1970: 0)),
        Store(id: UUID(uuidString: "50000000-0000-4000-8000-000000000002")!, slug: "green", name: "Green", chain: "Green", city: "Минск", updatedAt: Date(timeIntervalSince1970: 0)),
        Store(id: UUID(uuidString: "50000000-0000-4000-8000-000000000003")!, slug: "sosedi", name: "Соседи", chain: "Соседи", city: "Минск", updatedAt: Date(timeIntervalSince1970: 0)),
        Store(id: UUID(uuidString: "50000000-0000-4000-8000-000000000004")!, slug: "gippo", name: "Гиппо", chain: "Гиппо", city: "Минск", updatedAt: Date(timeIntervalSince1970: 0)),
        Store(id: UUID(uuidString: "50000000-0000-4000-8000-000000000005")!, slug: "korona", name: "Корона", chain: "Корона", city: "Минск", updatedAt: Date(timeIntervalSince1970: 0)),
        Store(id: UUID(uuidString: "50000000-0000-4000-8000-000000000006")!, slug: "santa", name: "Санта", chain: "Санта", city: "Минск", updatedAt: Date(timeIntervalSince1970: 0)),
        Store(id: UUID(uuidString: "50000000-0000-4000-8000-000000000007")!, slug: "hit", name: "Хит!", chain: "Хит!", city: "Минск", updatedAt: Date(timeIntervalSince1970: 0)),
        Store(id: UUID(uuidString: "50000000-0000-4000-8000-000000000008")!, slug: "evroopt", name: "Евроопт", chain: "Евроопт", city: "Минск", updatedAt: Date(timeIntervalSince1970: 0)),
        Store(id: UUID(uuidString: "50000000-0000-4000-8000-000000000009")!, slug: "kopeechka", name: "Копеечка", chain: "Доброном", city: "Минск", updatedAt: Date(timeIntervalSince1970: 0)),
        Store(id: UUID(uuidString: "50000000-0000-4000-8000-000000000010")!, slug: "groshyk", name: "Грошык", chain: "Евроторг", city: "Минск", updatedAt: Date(timeIntervalSince1970: 0)),
        Store(id: UUID(uuidString: "50000000-0000-4000-8000-000000000011")!, slug: "svetofor", name: "Светофор", chain: "Светофор", city: "Минск", updatedAt: Date(timeIntervalSince1970: 0)),
        Store(id: UUID(uuidString: "50000000-0000-4000-8000-000000000012")!, slug: "seven_fridays", name: "7 пятниц", chain: "7 пятниц", city: "Минск", updatedAt: Date(timeIntervalSince1970: 0)),
        Store(id: UUID(uuidString: "50000000-0000-4000-8000-000000000013")!, slug: "mayak", name: "Маяк", chain: "Доброном", city: "Минск", updatedAt: Date(timeIntervalSince1970: 0)),
        Store(id: UUID(uuidString: "50000000-0000-4000-8000-000000000014")!, slug: "dobronom", name: "Доброном", chain: "Доброном", city: "Минск", updatedAt: Date(timeIntervalSince1970: 0)),
        Store(id: UUID(uuidString: "50000000-0000-4000-8000-000000000015")!, slug: "belmarket", name: "Белмаркет", chain: "Белмаркет", city: "Минск", updatedAt: Date(timeIntervalSince1970: 0)),
        Store(id: UUID(uuidString: "50000000-0000-4000-8000-000000000016")!, slug: "almi", name: "Алми", chain: "Алми", city: "Минск", updatedAt: Date(timeIntervalSince1970: 0)),
        Store(id: UUID(uuidString: "50000000-0000-4000-8000-000000000017")!, slug: "prostore", name: "Простор (ProStore)", chain: "ProStore", city: "Минск", updatedAt: Date(timeIntervalSince1970: 0)),
        Store(id: UUID(uuidString: "50000000-0000-4000-8000-000000000018")!, slug: "martinn", name: "Марцін", chain: "Марцін", city: "Минск", updatedAt: Date(timeIntervalSince1970: 0))
    ]

    private static func seedDefaultStoresAndPricesIfNeeded(context: ModelContext) {
        let existingStoreIDs = Set(((try? context.fetch(FetchDescriptor<StoreEntity>())) ?? []).map(\.id))
        var didChange = false
        for store in defaultStores where !existingStoreIDs.contains(store.id) {
            context.insert(StoreEntity(from: store))
            didChange = true
        }

        let existingPriceIDs = Set(
            ((try? context.fetch(FetchDescriptor<StoreProductPriceEntity>(predicate: #Predicate { $0.householdID == nil }))) ?? [])
                .map(\.id)
        )
        let existingProductIDs = Set(((try? context.fetch(FetchDescriptor<ProductEntity>())) ?? []).map(\.id))
        let existingVariantIDs = Set(((try? context.fetch(FetchDescriptor<ProductVariantEntity>())) ?? []).map(\.id))

        let storeBySlug = Dictionary(uniqueKeysWithValues: defaultStores.map { ($0.slug, $0.id) })

        // Цены указаны за стандартную единицу (1 кг / 1 л / 1 шт) в BYN; внутри конвертируются к базовой (г / мл / шт).
        // Намеренно НЕ сидируем цену для Apricot (Абрикос), чтобы сохранить детерминированный сценарий test04.
        struct PriceSeedSpec {
            let productEn: String
            let variantKey: String?
            let isPiece: Bool
            let pricesBySlug: [String: Double]
        }

        let specs: [PriceSeedSpec] = [
            // Молоко коровье по разновидностям (не смешиваются в одной средней цене)
            PriceSeedSpec(productEn: "Cow's milk", variantKey: "1.5", isPiece: false, pricesBySlug: [
                "hit": 1.99, "edostavka": 2.09, "sosedi": 2.15, "gippo": 2.19, "green": 2.39
            ]),
            PriceSeedSpec(productEn: "Cow's milk", variantKey: "2.5", isPiece: false, pricesBySlug: [
                "hit": 2.19, "edostavka": 2.29, "sosedi": 2.35, "gippo": 2.39, "green": 2.65
            ]),
            PriceSeedSpec(productEn: "Cow's milk", variantKey: "3.2", isPiece: false, pricesBySlug: [
                "hit": 2.39, "edostavka": 2.49, "sosedi": 2.59, "gippo": 2.55, "green": 2.89
            ]),
            PriceSeedSpec(productEn: "Cow's milk", variantKey: "lactose_free", isPiece: false, pricesBySlug: [
                "edostavka": 4.49, "gippo": 4.59, "sosedi": 4.69, "green": 4.99
            ]),
            // Творог
            PriceSeedSpec(productEn: "Cottage cheese", variantKey: "5", isPiece: false, pricesBySlug: [
                "hit": 9.90, "edostavka": 10.45, "sosedi": 10.80, "gippo": 10.60, "green": 11.90
            ]),
            PriceSeedSpec(productEn: "Cottage cheese", variantKey: "9", isPiece: false, pricesBySlug: [
                "hit": 10.90, "edostavka": 11.40, "sosedi": 11.80, "gippo": 11.65, "green": 12.90
            ]),
            // Сметана
            PriceSeedSpec(productEn: "Sour cream", variantKey: "15", isPiece: false, pricesBySlug: [
                "hit": 6.80, "edostavka": 7.15, "sosedi": 7.40, "gippo": 7.25, "green": 7.90
            ]),
            PriceSeedSpec(productEn: "Sour cream", variantKey: "20", isPiece: false, pricesBySlug: [
                "hit": 7.40, "edostavka": 7.80, "sosedi": 8.05, "gippo": 7.95, "green": 8.60
            ]),
            // Кефир
            PriceSeedSpec(productEn: "Kefir", variantKey: "2.5", isPiece: false, pricesBySlug: [
                "hit": 1.95, "edostavka": 2.09, "sosedi": 2.19, "gippo": 2.15, "green": 2.39
            ]),
            // Базовые продукты
            PriceSeedSpec(productEn: "Chicken breast fillet", variantKey: nil, isPiece: false, pricesBySlug: [
                "hit": 13.49, "edostavka": 13.99, "sosedi": 14.49, "gippo": 14.29, "green": 15.99
            ]),
            PriceSeedSpec(productEn: "Chicken egg", variantKey: nil, isPiece: true, pricesBySlug: [
                "hit": 0.35, "edostavka": 0.37, "sosedi": 0.39, "gippo": 0.38, "green": 0.43
            ]),
            PriceSeedSpec(productEn: "Apple", variantKey: nil, isPiece: false, pricesBySlug: [
                "hit": 3.49, "edostavka": 3.79, "sosedi": 3.99, "gippo": 3.89, "green": 4.59
            ]),
            PriceSeedSpec(productEn: "Banana", variantKey: nil, isPiece: false, pricesBySlug: [
                "hit": 4.99, "edostavka": 5.29, "sosedi": 5.49, "gippo": 5.39, "green": 5.99
            ]),
            PriceSeedSpec(productEn: "Potato", variantKey: nil, isPiece: false, pricesBySlug: [
                "hit": 1.29, "edostavka": 1.39, "sosedi": 1.49, "gippo": 1.45, "green": 1.79
            ]),
            PriceSeedSpec(productEn: "Carrot", variantKey: nil, isPiece: false, pricesBySlug: [
                "hit": 1.35, "edostavka": 1.49, "sosedi": 1.59, "gippo": 1.55, "green": 1.89
            ]),
            PriceSeedSpec(productEn: "Tomato", variantKey: nil, isPiece: false, pricesBySlug: [
                "hit": 6.49, "edostavka": 6.99, "sosedi": 7.29, "gippo": 7.19, "green": 8.49
            ]),
            PriceSeedSpec(productEn: "Cucumber", variantKey: nil, isPiece: false, pricesBySlug: [
                "hit": 5.49, "edostavka": 5.99, "sosedi": 6.29, "gippo": 6.19, "green": 7.19
            ]),
            PriceSeedSpec(productEn: "White bread", variantKey: nil, isPiece: true, pricesBySlug: [
                "hit": 1.79, "edostavka": 1.89, "sosedi": 1.99, "gippo": 1.95, "green": 2.29
            ]),
            PriceSeedSpec(productEn: "Buckwheat", variantKey: nil, isPiece: false, pricesBySlug: [
                "hit": 2.69, "edostavka": 2.89, "sosedi": 3.09, "gippo": 2.99, "green": 3.49
            ]),
            PriceSeedSpec(productEn: "Long-grain rice", variantKey: nil, isPiece: false, pricesBySlug: [
                "hit": 3.59, "edostavka": 3.89, "sosedi": 4.09, "gippo": 3.99, "green": 4.59
            ]),
            PriceSeedSpec(productEn: "Macaroni", variantKey: nil, isPiece: false, pricesBySlug: [
                "hit": 2.79, "edostavka": 2.99, "sosedi": 3.19, "gippo": 3.09, "green": 3.69
            ]),
            PriceSeedSpec(productEn: "White sugar", variantKey: nil, isPiece: false, pricesBySlug: [
                "hit": 2.55, "edostavka": 2.61, "sosedi": 2.65, "gippo": 2.63, "green": 2.75
            ])
        ]

        let seedDate = Date(timeIntervalSince1970: 0)
        for spec in specs {
            let productID = deterministicUUID(for: "seed:\(spec.productEn.lowercased())")
            guard existingProductIDs.contains(productID) else { continue }

            let variantID: UUID?
            if let key = spec.variantKey {
                let id = deterministicUUID(for: "seed-variant:\(spec.productEn.lowercased()):\(key)")
                guard existingVariantIDs.contains(id) else { continue }
                variantID = id
            } else {
                variantID = nil
            }

            let factor: Double = spec.isPiece ? 1.0 : 1000.0
            for (slug, standardPrice) in spec.pricesBySlug {
                guard let storeID = storeBySlug[slug] else { continue }
                let idKey = "seed-price:\(slug):\(spec.productEn.lowercased()):\(spec.variantKey ?? "base")"
                let priceID = deterministicUUID(for: idKey)
                guard !existingPriceIDs.contains(priceID) else { continue }

                let price = StoreProductPrice(
                    id: priceID,
                    householdID: nil,
                    storeID: storeID,
                    productID: productID,
                    variantID: variantID,
                    pricePerBaseUnit: standardPrice / factor,
                    samplePackPrice: standardPrice,
                    samplePackQtyBase: factor,
                    isPromo: false,
                    source: .seed,
                    fetchedAt: seedDate,
                    updatedAt: seedDate
                )
                context.insert(StoreProductPriceEntity(from: price))
                didChange = true
            }
        }

        if didChange {
            try? context.save()
        }
    }

    private static func seedDefaultVariantsIfNeeded(context: ModelContext) {
        let existingIDs = Set(
            ((try? context.fetch(FetchDescriptor<ProductVariantEntity>(predicate: #Predicate { $0.householdID == nil }))) ?? [])
                .map(\.id)
        )

        let specs: [(productEn: String, key: String, name: String, kcal: Double, p: Double, f: Double, c: Double)] = [
            // Молоко коровье
            ("Cow's milk", "1.5", "1.5%", 45, 3.0, 1.5, 4.8),
            ("Cow's milk", "2.5", "2.5%", 54, 2.9, 2.5, 4.8),
            ("Cow's milk", "3.2", "3.2%", 60, 3.0, 3.2, 4.7),
            ("Cow's milk", "lactose_free", "Безлактозное", 55, 2.9, 2.5, 4.8),
            // Творог
            ("Cottage cheese", "0", "0%", 79, 18.0, 0.2, 1.5),
            ("Cottage cheese", "5", "5%", 121, 17.0, 5.0, 1.8),
            ("Cottage cheese", "9", "9%", 159, 16.0, 9.0, 2.0),
            // Сметана
            ("Sour cream", "10", "10%", 119, 3.0, 10.0, 3.4),
            ("Sour cream", "15", "15%", 162, 2.9, 15.0, 3.3),
            ("Sour cream", "20", "20%", 206, 2.8, 20.0, 3.2),
            // Кефир
            ("Kefir", "1", "1%", 40, 3.0, 1.0, 4.0),
            ("Kefir", "2.5", "2.5%", 53, 3.0, 2.5, 4.0),
            ("Kefir", "3.2", "3.2%", 59, 2.9, 3.2, 4.0),
            // Сливки
            ("Cream", "10", "10%", 118, 2.7, 10.0, 4.0),
            ("Cream", "20", "20%", 207, 2.5, 20.0, 3.7),
            ("Cream", "33", "33%", 322, 2.2, 33.0, 3.2),
            // Соль
            ("Table salt", "table", "Поваренная", 0, 0, 0, 0),
            ("Table salt", "sea", "Морская", 0, 0, 0, 0),
            ("Table salt", "iodized", "Йодированная", 0, 0, 0, 0),
            // Рис
            ("Long-grain rice", "long_grain", "Длиннозерный", 365, 7.1, 0.7, 79.9),
            ("Long-grain rice", "round_grain", "Круглозерный", 358, 6.5, 0.5, 79.1),
            ("Long-grain rice", "basmati", "Басмати", 356, 7.5, 0.6, 78.0),
            ("Long-grain rice", "jasmine", "Жасмин", 352, 7.2, 0.5, 79.0),
            ("Long-grain rice", "brown", "Бурый", 362, 7.5, 2.7, 76.2),
            ("Long-grain rice", "arborio", "Арборио", 354, 6.8, 0.6, 79.5),
            // Мёд
            ("Flower honey", "flower", "Цветочный", 304, 0.3, 0, 82.4),
            ("Flower honey", "buckwheat", "Гречишный", 309, 0.5, 0, 81.3),
            ("Flower honey", "linden", "Липовый", 323, 0.4, 0, 81.5),
            // Вода питьевая
            ("Still drinking water", "still", "Негазированная", 0, 0, 0, 0),
            ("Still drinking water", "sparkling", "Газированная", 0, 0, 0, 0),
            ("Still drinking water", "mineral", "Минеральная", 0, 0, 0, 0),
            // Креветки
            ("King prawns", "small", "Мелкие", 85, 18.0, 1.0, 0.2),
            ("King prawns", "king", "Королевские", 87, 18.3, 1.1, 0.2),
            ("King prawns", "tiger", "Тигровые", 89, 19.2, 1.0, 0.2),
            ("King prawns", "frozen", "Замороженные", 83, 17.5, 1.0, 0.2),
            // Макароны
            ("Macaroni", "elbow", "Рожки", 350, 12.0, 1.5, 71.0),
            ("Macaroni", "penne", "Перья (Пенне)", 350, 12.0, 1.5, 71.0),
            ("Macaroni", "fusilli", "Спиральки (Фузилли)", 350, 12.0, 1.5, 71.0),
            ("Macaroni", "farfalle", "Бантики (Фарфалле)", 350, 12.0, 1.5, 71.0),
            // Сыр твёрдый
            ("Gouda", "rossiyskiy", "Российский", 364, 23.2, 29.5, 0),
            ("Gouda", "gouda", "Гауда", 356, 24.9, 27.4, 2.2),
            ("Gouda", "tilsiter", "Тильзитер", 340, 24.4, 26.0, 0),
            ("Gouda", "cheddar", "Чеддер", 403, 24.9, 33.1, 1.3),
            ("Gouda", "creamy", "Сливочный", 352, 23.0, 28.5, 0)
        ]

        let seedDate = Date(timeIntervalSince1970: 0)
        var didInsert = false
        for spec in specs {
            let productID = deterministicUUID(for: "seed:\(spec.productEn.lowercased())")
            let variantID = deterministicUUID(for: "seed-variant:\(spec.productEn.lowercased()):\(spec.key)")
            guard !existingIDs.contains(variantID) else { continue }
            let productExists = ((try? context.fetchCount(FetchDescriptor<ProductEntity>(predicate: #Predicate { $0.id == productID }))) ?? 0) > 0
            guard productExists else { continue }

            let variant = ProductVariant(
                id: variantID,
                householdID: nil,
                productID: productID,
                name: spec.name,
                caloriesPer100: spec.kcal,
                proteinPer100: spec.p,
                fatPer100: spec.f,
                carbsPer100: spec.c,
                updatedAt: seedDate
            )
            context.insert(ProductVariantEntity(from: variant))
            didInsert = true
        }

        if didInsert {
            try? context.save()
        }
    }

    private static func seedFromCSV(_ content: String, context: ModelContext) {
        let lines = content.components(separatedBy: .newlines).dropFirst()
        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            let cols = trimmed.components(separatedBy: ";")
            guard cols.count >= 7 else { continue }

            let nameRu = cols[0].trimmingCharacters(in: .whitespacesAndNewlines)
            let categoryRaw = cols[1].trimmingCharacters(in: .whitespacesAndNewlines)
            let unitRaw = cols[2].trimmingCharacters(in: .whitespacesAndNewlines)
            let toTaste = cols[3].trimmingCharacters(in: .whitespacesAndNewlines) == "1"
            let rawIcon = cols[4].trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "с", with: "c")
            let alwaysAvailable = cols[5].trimmingCharacters(in: .whitespacesAndNewlines) == "1"
            let nameEn = cols[6].trimmingCharacters(in: .whitespacesAndNewlines)

            let nutrition = parseNutritionColumns(cols)
            let (baseUnit, displayUnit, packageUnit) = mapCSVUnit(unitRaw)
            let iconKey = rawIcon.isEmpty
                ? nameEn.lowercased().replacingOccurrences(of: " ", with: "_")
                : rawIcon

            let product = Product(
                id: deterministicUUID(for: "seed:\(nameEn.lowercased())"),
                householdID: nil,
                name: nameRu,
                nameEn: nameEn,
                category: ProductCategory.fromCSV(categoryRaw),
                baseUnit: baseUnit,
                defaultDisplayUnit: displayUnit,
                iconName: iconKey,
                isDefaultToTaste: toTaste,
                isAlwaysAvailable: alwaysAvailable,
                caloriesPer100: nutrition.calories,
                proteinPer100: nutrition.protein,
                fatPer100: nutrition.fat,
                carbsPer100: nutrition.carbs,
                gramsPerPiece: nutrition.gramsPerPiece,
                gramsPerPackage: nutrition.gramsPerPackage,
                packageUnit: packageUnit
            )
            context.insert(ProductEntity(from: product))
        }
        try? context.save()
    }

    private static let systemCatalogSyncVersionKey = "coolinar.systemCatalogSyncVersion"
    private static let currentSystemCatalogSyncVersion = 4

    /// Идемпотентно синхронизирует системный каталог с обновлённым `seed_products.csv`
    /// на существующих установках: добавляет новые продукты, обновляет переименованные/перенесённые
    /// и мягко удаляет (`deletedAt`) исключённые позиции только если они нигде не используются.
    private static func syncSystemCatalogFromCSVIfNeeded(context: ModelContext) {
        let appliedVersion = UserDefaults.standard.integer(forKey: systemCatalogSyncVersionKey)
        guard appliedVersion < currentSystemCatalogSyncVersion else { return }

        guard let csvURL = Bundle.main.url(forResource: "seed_products", withExtension: "csv"),
              let content = try? String(contentsOf: csvURL, encoding: .utf8) else {
            return
        }

        let systemEntities = (try? context.fetch(
            FetchDescriptor<ProductEntity>(predicate: #Predicate { $0.householdID == nil })
        )) ?? []
        let entityByID = Dictionary(uniqueKeysWithValues: systemEntities.map { ($0.id, $0) })

        let lines = content.components(separatedBy: .newlines).dropFirst()
        var activeCSVProductIDs = Set<UUID>()
        var migratedPieceToGram: [UUID: (factor: Double, packageUnitRaw: String?)] = [:]
        var didChange = false
        let now = Date()

        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            let cols = trimmed.components(separatedBy: ";")
            guard cols.count >= 7 else { continue }

            let nameRu = cols[0].trimmingCharacters(in: .whitespacesAndNewlines)
            let categoryRaw = cols[1].trimmingCharacters(in: .whitespacesAndNewlines)
            let unitRaw = cols[2].trimmingCharacters(in: .whitespacesAndNewlines)
            let toTaste = cols[3].trimmingCharacters(in: .whitespacesAndNewlines) == "1"
            let rawIcon = cols[4].trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "с", with: "c")
            let alwaysAvailable = cols[5].trimmingCharacters(in: .whitespacesAndNewlines) == "1"
            let nameEn = cols[6].trimmingCharacters(in: .whitespacesAndNewlines)
            let nutrition = parseNutritionColumns(cols)
            let (baseUnit, displayUnit, packageUnit) = mapCSVUnit(unitRaw)
            let category = ProductCategory.fromCSV(categoryRaw)
            let iconKey = rawIcon.isEmpty
                ? nameEn.lowercased().replacingOccurrences(of: " ", with: "_")
                : rawIcon

            let id = deterministicUUID(for: "seed:\(nameEn.lowercased())")
            activeCSVProductIDs.insert(id)

            if let existing = entityByID[id] {
                if existing.baseUnitRaw == BaseUnit.piece.rawValue,
                   baseUnit == .gram,
                   let factor = nutrition.gramsPerPackage,
                   factor > 0 {
                    migratedPieceToGram[id] = (factor, packageUnit?.rawValue)
                }

                if existing.name != nameRu
                    || existing.categoryRaw != category.rawValue
                    || existing.baseUnitRaw != baseUnit.rawValue
                    || existing.defaultDisplayUnitRaw != displayUnit.rawValue
                    || existing.iconName != iconKey
                    || existing.isDefaultToTaste != toTaste
                    || existing.isAlwaysAvailable != alwaysAvailable
                    || existing.caloriesPer100 != nutrition.calories
                    || existing.proteinPer100 != nutrition.protein
                    || existing.fatPer100 != nutrition.fat
                    || existing.carbsPer100 != nutrition.carbs
                    || existing.gramsPerPiece != nutrition.gramsPerPiece
                    || existing.gramsPerPackage != nutrition.gramsPerPackage
                    || existing.packageUnitRaw != packageUnit?.rawValue
                    || existing.deletedAt != nil
                {
                    existing.name = nameRu
                    existing.nameEn = nameEn
                    existing.categoryRaw = category.rawValue
                    existing.baseUnitRaw = baseUnit.rawValue
                    existing.defaultDisplayUnitRaw = displayUnit.rawValue
                    existing.iconName = iconKey
                    existing.isDefaultToTaste = toTaste
                    existing.isAlwaysAvailable = alwaysAvailable
                    existing.caloriesPer100 = nutrition.calories
                    existing.proteinPer100 = nutrition.protein
                    existing.fatPer100 = nutrition.fat
                    existing.carbsPer100 = nutrition.carbs
                    existing.gramsPerPiece = nutrition.gramsPerPiece
                    existing.gramsPerPackage = nutrition.gramsPerPackage
                    existing.packageUnitRaw = packageUnit?.rawValue
                    existing.deletedAt = nil
                    existing.updatedAt = now
                    didChange = true
                }
            } else {
                let product = Product(
                    id: id,
                    householdID: nil,
                    name: nameRu,
                    nameEn: nameEn,
                    category: category,
                    baseUnit: baseUnit,
                    defaultDisplayUnit: displayUnit,
                    iconName: iconKey,
                    isDefaultToTaste: toTaste,
                    isAlwaysAvailable: alwaysAvailable,
                    caloriesPer100: nutrition.calories,
                    proteinPer100: nutrition.protein,
                    fatPer100: nutrition.fat,
                    carbsPer100: nutrition.carbs,
                    gramsPerPiece: nutrition.gramsPerPiece,
                    gramsPerPackage: nutrition.gramsPerPackage,
                    packageUnit: packageUnit,
                    updatedAt: now
                )
                context.insert(ProductEntity(from: product))
                didChange = true
            }
        }

        // Бережный пересчёт существующих остатков, покупок и цен при переходе `pcs → g` для тарных продуктов.
        // Рецепты не трогаем: «9 шт шпрот» автоматически начинает считаться как 9 × gramsPerPiece (108 г).
        if !migratedPieceToGram.isEmpty {
            if let fridge = try? context.fetch(FetchDescriptor<FridgeItemEntity>()) {
                for item in fridge {
                    guard let info = migratedPieceToGram[item.productID] else { continue }
                    item.quantityInBaseUnit *= info.factor
                    if let price = item.lastPricePerBaseUnit {
                        item.lastPricePerBaseUnit = price / info.factor
                    }
                    item.updatedAt = now
                    didChange = true
                }
            }
            if let shopping = try? context.fetch(FetchDescriptor<ShoppingListItemEntity>()) {
                for item in shopping {
                    guard let pid = item.productID, let info = migratedPieceToGram[pid] else { continue }
                    if let qty = item.quantityInBaseUnit {
                        item.quantityInBaseUnit = qty * info.factor
                    }
                    if item.displayUnitRaw == MeasurementUnit.piece.rawValue, let pkgRaw = info.packageUnitRaw {
                        item.displayUnitRaw = pkgRaw
                    }
                    item.updatedAt = now
                    didChange = true
                }
            }
            if let storePrices = try? context.fetch(FetchDescriptor<StoreProductPriceEntity>()) {
                for sp in storePrices {
                    guard let info = migratedPieceToGram[sp.productID] else { continue }
                    sp.pricePerBaseUnit /= info.factor
                    if let packQty = sp.samplePackQtyBase {
                        sp.samplePackQtyBase = packQty * info.factor
                    }
                    sp.updatedAt = now
                    didChange = true
                }
            }
        }

        var referencedIDs = Set<UUID>()
        if let fridge = try? context.fetch(FetchDescriptor<FridgeItemEntity>()) {
            for item in fridge { referencedIDs.insert(item.productID) }
        }
        if let recipes = try? context.fetch(FetchDescriptor<RecipeEntity>()) {
            let decoder = JSONDecoder()
            for recipe in recipes {
                if let ingredients = try? decoder.decode([RecipeIngredient].self, from: recipe.ingredientsData) {
                    for ing in ingredients { referencedIDs.insert(ing.productID) }
                }
            }
        }
        if let slots = try? context.fetch(FetchDescriptor<MealSlotEntity>()) {
            for slot in slots {
                if let pid = slot.productID { referencedIDs.insert(pid) }
            }
        }
        if let shopping = try? context.fetch(FetchDescriptor<ShoppingListItemEntity>()) {
            for item in shopping {
                if let pid = item.productID { referencedIDs.insert(pid) }
            }
        }
        if let purchases = try? context.fetch(FetchDescriptor<PurchaseRecordEntity>()) {
            for rec in purchases {
                if let pid = rec.productID { referencedIDs.insert(pid) }
            }
        }
        if let waste = try? context.fetch(FetchDescriptor<WasteRecordEntity>()) {
            for rec in waste {
                if let pid = rec.productID { referencedIDs.insert(pid) }
            }
        }

        for entity in systemEntities where !activeCSVProductIDs.contains(entity.id) {
            if entity.deletedAt == nil && !referencedIDs.contains(entity.id) {
                entity.deletedAt = now
                entity.updatedAt = now
                didChange = true
            }
        }

        if didChange {
            do {
                try context.save()
            } catch {
                return
            }
        }

        UserDefaults.standard.set(currentSystemCatalogSyncVersion, forKey: systemCatalogSyncVersionKey)
    }

    private static func backfillNutritionIfNeeded(context: ModelContext) {
        let missingDescriptor = FetchDescriptor<ProductEntity>(
            predicate: #Predicate { $0.householdID == nil && $0.caloriesPer100 == nil }
        )
        let missingCount = (try? context.fetchCount(missingDescriptor)) ?? 0
        guard missingCount > 0 else { return }

        guard let csvURL = Bundle.main.url(forResource: "seed_products", withExtension: "csv"),
              let content = try? String(contentsOf: csvURL, encoding: .utf8) else {
            return
        }

        let systemEntities = (try? context.fetch(
            FetchDescriptor<ProductEntity>(predicate: #Predicate { $0.householdID == nil })
        )) ?? []
        let entityByID = Dictionary(uniqueKeysWithValues: systemEntities.map { ($0.id, $0) })

        let lines = content.components(separatedBy: .newlines).dropFirst()
        var didUpdate = false
        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { continue }
            let cols = trimmed.components(separatedBy: ";")
            guard cols.count >= 12 else { continue }

            let nameEn = cols[6].trimmingCharacters(in: .whitespacesAndNewlines)
            let id = deterministicUUID(for: "seed:\(nameEn.lowercased())")
            guard let entity = entityByID[id] else { continue }

            let nutrition = parseNutritionColumns(cols)
            if entity.caloriesPer100 == nil && nutrition.calories != nil {
                entity.caloriesPer100 = nutrition.calories
                entity.proteinPer100 = nutrition.protein
                entity.fatPer100 = nutrition.fat
                entity.carbsPer100 = nutrition.carbs
                didUpdate = true
            }
            if entity.gramsPerPiece == nil && nutrition.gramsPerPiece != nil {
                entity.gramsPerPiece = nutrition.gramsPerPiece
                didUpdate = true
            }
        }

        if didUpdate {
            try? context.save()
        }
    }

    private static func parseNutritionColumns(_ cols: [String]) -> (
        calories: Double?,
        protein: Double?,
        fat: Double?,
        carbs: Double?,
        gramsPerPiece: Double?,
        gramsPerPackage: Double?
    ) {
        guard cols.count >= 12 else {
            return (nil, nil, nil, nil, nil, nil)
        }
        return (
            parseOptionalDouble(cols[7]),
            parseOptionalDouble(cols[8]),
            parseOptionalDouble(cols[9]),
            parseOptionalDouble(cols[10]),
            parseOptionalDouble(cols[11]),
            cols.count >= 13 ? parseOptionalDouble(cols[12]) : nil
        )
    }

    private static func parseOptionalDouble(_ raw: String) -> Double? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ",", with: ".")
        guard !trimmed.isEmpty else { return nil }
        return Double(trimmed)
    }

    private static func mapCSVUnit(_ raw: String) -> (BaseUnit, MeasurementUnit, MeasurementUnit?) {
        switch raw.lowercased() {
        case "г":
            return (.gram, .gram, nil)
        case "мл":
            return (.milliliter, .milliliter, nil)
        case "банка":
            return (.gram, .can, .can)
        case "уп":
            return (.gram, .pack, .pack)
        case "пучок":
            return (.gram, .bunch, .bunch)
        default: // шт
            return (.piece, .piece, nil)
        }
    }

    private static func deterministicUUID(for key: String) -> UUID {
        let digest = SHA256.hash(data: Data(key.utf8))
        var bytes = Array(digest.prefix(16))
        bytes[6] = (bytes[6] & 0x0F) | 0x40
        bytes[8] = (bytes[8] & 0x3F) | 0x80
        let uuid = uuid_t(
            bytes[0], bytes[1], bytes[2], bytes[3],
            bytes[4], bytes[5], bytes[6], bytes[7],
            bytes[8], bytes[9], bytes[10], bytes[11],
            bytes[12], bytes[13], bytes[14], bytes[15]
        )
        return UUID(uuid: uuid)
    }

    private static func seedFallback(context: ModelContext) {
        let apple = Product(
            name: "Яблоко",
            nameEn: "Apple",
            category: .fruits,
            baseUnit: .gram,
            defaultDisplayUnit: .gram,
            iconName: "apple",
            caloriesPer100: 52,
            proteinPer100: 0.3,
            fatPer100: 0.2,
            carbsPer100: 13.8
        )
        context.insert(ProductEntity(from: apple))
        try? context.save()
    }
}
