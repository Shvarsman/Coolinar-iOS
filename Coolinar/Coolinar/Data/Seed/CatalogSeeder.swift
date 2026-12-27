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
            ("Cream", "33", "33%", 322, 2.2, 33.0, 3.2)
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
            let (baseUnit, displayUnit) = mapCSVUnit(unitRaw)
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
                gramsPerPiece: nutrition.gramsPerPiece
            )
            context.insert(ProductEntity(from: product))
        }
        try? context.save()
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
        gramsPerPiece: Double?
    ) {
        guard cols.count >= 12 else {
            return (nil, nil, nil, nil, nil)
        }
        return (
            parseOptionalDouble(cols[7]),
            parseOptionalDouble(cols[8]),
            parseOptionalDouble(cols[9]),
            parseOptionalDouble(cols[10]),
            parseOptionalDouble(cols[11])
        )
    }

    private static func parseOptionalDouble(_ raw: String) -> Double? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ",", with: ".")
        guard !trimmed.isEmpty else { return nil }
        return Double(trimmed)
    }

    private static func mapCSVUnit(_ raw: String) -> (BaseUnit, MeasurementUnit) {
        switch raw.lowercased() {
        case "г":
            return (.gram, .gram)
        case "мл":
            return (.milliliter, .milliliter)
        default: // шт, пучок, уп, банка
            return (.piece, .piece)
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
