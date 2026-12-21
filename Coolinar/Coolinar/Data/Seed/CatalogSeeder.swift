import Foundation
import SwiftData
import CryptoKit

/// Заполняет локальную БД базовым каталогом продуктов из `seed_products.csv` (идемпотентно).
enum CatalogSeeder {
    static func seedIfNeeded(context: ModelContext) {
        let existingCount = (try? context.fetchCount(FetchDescriptor<ProductEntity>())) ?? 0
        guard existingCount < 50 else { return }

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
                isAlwaysAvailable: alwaysAvailable
            )
            context.insert(ProductEntity(from: product))
        }
        try? context.save()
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
        let apple = Product(name: "Яблоко", nameEn: "Apple", category: .fruits, baseUnit: .gram, defaultDisplayUnit: .gram, iconName: "apple")
        context.insert(ProductEntity(from: apple))
        try? context.save()
    }
}
