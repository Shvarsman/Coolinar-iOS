import Foundation

public struct ParsedReceiptItem: Identifiable, Sendable, Equatable, Hashable {
    public let id: UUID
    public var rawLine: String
    public var rawAliasKey: String
    public var parsedName: String
    public var quantityInBaseUnit: Double
    public var displayUnit: MeasurementUnit
    public var totalPrice: Double
    public var matchedProductID: UUID?
    public var matchedVariantID: UUID?
    public var confidence: Double
    public var isIncluded: Bool

    public var pricePerBaseUnit: Double? {
        guard quantityInBaseUnit > 0, totalPrice > 0 else { return nil }
        return totalPrice / quantityInBaseUnit
    }

    public init(
        id: UUID = UUID(),
        rawLine: String,
        rawAliasKey: String = "",
        parsedName: String,
        quantityInBaseUnit: Double,
        displayUnit: MeasurementUnit = .piece,
        totalPrice: Double,
        matchedProductID: UUID? = nil,
        matchedVariantID: UUID? = nil,
        confidence: Double = 0,
        isIncluded: Bool = true
    ) {
        self.id = id
        self.rawLine = rawLine
        self.rawAliasKey = rawAliasKey
        self.parsedName = parsedName
        self.quantityInBaseUnit = max(0, quantityInBaseUnit)
        self.displayUnit = displayUnit
        self.totalPrice = max(0, totalPrice)
        self.matchedProductID = matchedProductID
        self.matchedVariantID = matchedVariantID
        self.confidence = confidence
        self.isIncluded = isIncluded
    }
}

public struct ParsedReceiptDraft: Sendable, Equatable {
    public var rawText: String
    public var detectedStoreID: UUID?
    public var detectedStoreName: String?
    public var detectedDate: Date?
    public var detectedTotal: Double?
    public var items: [ParsedReceiptItem]

    public var isEmpty: Bool {
        items.isEmpty
    }

    public init(
        rawText: String = "",
        detectedStoreID: UUID? = nil,
        detectedStoreName: String? = nil,
        detectedDate: Date? = nil,
        detectedTotal: Double? = nil,
        items: [ParsedReceiptItem] = []
    ) {
        self.rawText = rawText
        self.detectedStoreID = detectedStoreID
        self.detectedStoreName = detectedStoreName
        self.detectedDate = detectedDate
        self.detectedTotal = detectedTotal
        self.items = items
    }
}

public struct ReceiptCommitPlan: Sendable, Equatable {
    public let updatedFridgeItems: [FridgeItem]
    public let purchaseRecords: [PurchaseRecord]
    public let storePrices: [StoreProductPrice]
    public let updatedVariants: [ProductVariant]
}

/// Чистый доменный парсер бумажных чеков Беларуси (СККО / Евроопт / Green / Соседи / Гиппо / Корона / Санта / Хит!)
/// с автоопределением магазина, сопоставлением с `Product` и `ProductVariant`, и обучением алиасам.
public enum ReceiptTextParser {
    private static let storeKeywordMap: [(slug: String, keywords: [String])] = [
        // Сначала более специфичные бренды внутри одних и тех же юрлиц (Евроторг / Доброном)
        ("groshyk", ["грошык", "грошик"]),
        ("hit", ["хит стандарт", "хит экспресс", "хит!", "хит "]),
        ("edostavka", ["едоставка", "edostavka", "e dostavka"]),
        ("evroopt", ["евроопт", "евроторг"]),
        ("kopeechka", ["копеечка"]),
        ("mayak", ["маяк"]),
        ("dobronom", ["доброном"]),
        ("svetofor", ["светофор", "ленпродторг", "торгсервис"]),
        ("seven_fridays", ["7 пятниц", "семь пятниц", "юнистор"]),
        ("belmarket", ["белмаркет"]),
        ("almi", ["алми", "юнифуд"]),
        ("prostore", ["простор", "prostore"]),
        ("martinn", ["марцін", "мартин", "март инн"]),
        ("green", ["гринрозница", "green", "грин"]),
        ("sosedi", ["либретик", "соседи", "sosedi"]),
        ("gippo", ["белвиллесден", "гиппо", "gippo"]),
        ("korona", ["табак инвест", "табакинвест", "корона", "korona"]),
        ("santa", ["санта ритейл", "санта", "santa"])
    ]

    private static let ignoredLineKeywords: [String] = [
        "итого", "всего", "к оплате", "оплата", "сумма ндс", "ндс", "безналичн", "наличн",
        "карт", "банковск", "сдача", "скидка", "экономия", "акция", "кассир", "смена",
        "чек №", "чек#", "чек ", "унп", "у н п", "скко", "рнм", "знм", "фн", "фпд", "эклз",
        "дата", "время", "спасибо", "добро пожаловать", "ооо", "оао", "зао", "чтуп", "одот",
        "ул.", "пр.", "пр-т", "г. минск", "г.минск", "минск", "беларусь", "республика",
        "телефон", "тел.", "сайт", "www.", "http", "terminal", "терминал", "mastercard",
        "visa", "белкарт", "auth", "код авт", "rrn", "aid", "tvr", "одобрено"
    ]

    private static let abbreviationReplacements: [(pattern: String, replacement: String)] = [
        (#"\bмол\.?\b"#, "молоко"),
        (#"\bсмет\.?\b"#, "сметана"),
        (#"\bкарт\.?\b"#, "картофель"),
        (#"\bябл\.?\b"#, "яблоко"),
        (#"\bбан\.?\b"#, "банан"),
        (#"\bогур\.?\b"#, "огурец"),
        (#"\bпомид\.?\b"#, "помидор"),
        (#"\bтом\.?\b"#, "помидор"),
        (#"\bкур\.?\s*филе\b"#, "куриное филе"),
        (#"\bфиле\s+кур\.?\b"#, "куриное филе"),
        (#"\bяйца\s*с[012]\b"#, "яйцо куриное"),
        (#"\bяйцо\s*с[012]\b"#, "яйцо куриное"),
        (#"\bтвор\.?\b"#, "творог"),
        (#"\bкеф\.?\b"#, "кефир")
    ]

    private static let russianSuffixes: [String] = [
        "ого", "его", "ому", "ему", "ыми", "ими", "ами", "ями",
        "ов", "ев", "ей", "ий", "ый", "ой", "ая", "яя", "ое", "ее",
        "ые", "ие", "ам", "ям", "ах", "ях", "ом", "ем", "ою", "ею",
        "а", "я", "у", "ю", "ы", "и", "е", "о", "ь"
    ]

    public static func normalizeAliasKey(_ text: String) -> String {
        let folded = text
            .lowercased()
            .replacingOccurrences(of: "ё", with: "е")
            .replacingOccurrences(of: ",", with: ".")
        var result = ""
        var previousWasSpace = true
        for scalar in folded.unicodeScalars {
            if CharacterSet.alphanumerics.contains(scalar) || scalar == "%" || scalar == "." {
                result.unicodeScalars.append(scalar)
                previousWasSpace = false
            } else if !previousWasSpace {
                result.append(" ")
                previousWasSpace = true
            }
        }
        return result.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    public static func detectStore(from rawText: String, stores: [Store]) -> Store? {
        let headerText = rawText
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .split(separator: "\n")
            .prefix(12)
            .joined(separator: " ")
            .lowercased()
            .replacingOccurrences(of: "ё", with: "е")
            .replacingOccurrences(of: "-", with: " ")

        let activeStores = stores.filter(\.isActive)
        let bySlug = Dictionary(uniqueKeysWithValues: activeStores.map { ($0.slug.lowercased(), $0) })

        for entry in storeKeywordMap {
            if entry.keywords.contains(where: { headerText.contains($0) }),
               let store = bySlug[entry.slug] {
                return store
            }
        }

        // Специальная проверка слова «хит» как отдельного слова в шапке чека
        if headerText.range(of: #"\bхит\b"#, options: .regularExpression) != nil,
           let store = bySlug["hit"] {
            return store
        }

        for store in activeStores {
            let nameNorm = store.name.lowercased().replacingOccurrences(of: "ё", with: "е")
            let chainNorm = store.chain.lowercased().replacingOccurrences(of: "ё", with: "е")
            if (!chainNorm.isEmpty && headerText.contains(chainNorm)) || (!nameNorm.isEmpty && headerText.contains(nameNorm)) {
                return store
            }
        }
        return nil
    }

    public static func parse(
        _ rawText: String,
        products: [Product],
        variants: [ProductVariant] = [],
        stores: [Store] = []
    ) -> ParsedReceiptDraft {
        let normalizedText = rawText
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        let lines = normalizedText
            .split(separator: "\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        guard !lines.isEmpty else {
            return ParsedReceiptDraft(rawText: rawText)
        }

        let activeProducts = products.filter { $0.deletedAt == nil }
        let activeVariants = variants.filter { $0.deletedAt == nil }
        let detectedStore = detectStore(from: normalizedText, stores: stores)
        let detectedDate = extractDate(from: lines)
        let detectedTotal = extractReceiptTotal(from: lines)

        var items: [ParsedReceiptItem] = []
        var index = 0

        while index < lines.count {
            let line = lines[index]

            if shouldIgnoreLine(line) {
                index += 1
                continue
            }

            // Пропускаем отдельную строку-множитель, если она не привязана к предыдущему товару
            if parseQuantityPriceDetailLine(line) != nil {
                index += 1
                continue
            }

            // Двухстрочный формат чека СККО: строка названия + следующая строка "2 x 2.15 = 4.30" / "0.750 кг x 3.80 = 2.85"
            if index + 1 < lines.count,
               let detail = parseQuantityPriceDetailLine(lines[index + 1]) {
                let rawCombined = "\(line) | \(lines[index + 1])"
                let item = buildParsedItem(
                    rawLine: rawCombined,
                    nameCandidate: line,
                    multiplier: detail.quantity,
                    detailUnit: detail.unit,
                    totalPrice: detail.totalPrice,
                    products: activeProducts,
                    variants: activeVariants
                )
                if let item {
                    items.append(item)
                }
                index += 2
                continue
            }

            // Однострочный формат: "Молоко 2.5% 1000 мл 1.85" или "Яблоко 0.5 кг 1.90"
            if let single = parseSingleLineItem(line) {
                let item = buildParsedItem(
                    rawLine: line,
                    nameCandidate: single.namePart,
                    multiplier: single.explicitQty,
                    detailUnit: single.explicitUnit,
                    totalPrice: single.totalPrice,
                    products: activeProducts,
                    variants: activeVariants
                )
                if let item {
                    items.append(item)
                }
            }

            index += 1
        }

        return ParsedReceiptDraft(
            rawText: rawText,
            detectedStoreID: detectedStore?.id,
            detectedStoreName: detectedStore?.name,
            detectedDate: detectedDate,
            detectedTotal: detectedTotal,
            items: items
        )
    }

    public static func buildCommitPlan(
        householdID: UUID,
        storeID: UUID?,
        receiptDate: Date,
        items: [ParsedReceiptItem],
        productsByID: [UUID: Product],
        variantsByID: [UUID: ProductVariant],
        existingFridgeItems: [FridgeItem],
        now: Date = Date()
    ) -> ReceiptCommitPlan {
        var fridgeByKey: [FridgeVariantKey: FridgeItem] = Dictionary(
            existingFridgeItems
                .filter { $0.deletedAt == nil }
                .map { (FridgeVariantKey(productID: $0.productID, variantID: $0.variantID), $0) },
            uniquingKeysWith: { first, second in first.updatedAt >= second.updatedAt ? first : second }
        )
        var updatedFridgeByKey: [FridgeVariantKey: FridgeItem] = [:]
        var purchaseRecords: [PurchaseRecord] = []
        var storePricesByKey: [FridgeVariantKey: StoreProductPrice] = [:]
        var updatedVariantsByID: [UUID: ProductVariant] = [:]

        for item in items where item.isIncluded && item.quantityInBaseUnit > 0 {
            guard let productID = item.matchedProductID,
                  let product = productsByID[productID],
                  product.deletedAt == nil else {
                continue
            }

            let key = FridgeVariantKey(productID: product.id, variantID: item.matchedVariantID)
            let existing = fridgeByKey[key]
            let result = CostAndDeductionEngine.completePurchase(
                householdID: householdID,
                product: product,
                purchasedQuantityInBaseUnit: item.quantityInBaseUnit,
                totalPrice: item.totalPrice,
                existingFridgeItem: existing,
                variantID: item.matchedVariantID,
                purchasedAt: receiptDate
            )
            fridgeByKey[key] = result.updatedFridgeItem
            updatedFridgeByKey[key] = result.updatedFridgeItem
            purchaseRecords.append(result.purchaseRecord)

            if let storeID, item.totalPrice > 0 {
                let unitPrice = item.totalPrice / item.quantityInBaseUnit
                let priceEntry = StoreProductPrice(
                    householdID: householdID,
                    storeID: storeID,
                    productID: product.id,
                    variantID: item.matchedVariantID,
                    pricePerBaseUnit: unitPrice,
                    sampleSkuName: item.parsedName,
                    samplePackPrice: item.totalPrice,
                    samplePackQtyBase: item.quantityInBaseUnit,
                    isPromo: false,
                    source: .receipt,
                    fetchedAt: receiptDate,
                    updatedAt: now
                )
                storePricesByKey[key] = priceEntry
            }

            if let variantID = item.matchedVariantID {
                let variant = updatedVariantsByID[variantID] ?? variantsByID[variantID]
                let alias = item.rawAliasKey.trimmingCharacters(in: .whitespacesAndNewlines)
                if var mutableVariant = variant,
                   !alias.isEmpty,
                   !mutableVariant.aliases.contains(where: { normalizeAliasKey($0) == alias }) {
                    mutableVariant.aliases.append(alias)
                    mutableVariant.updatedAt = now
                    updatedVariantsByID[variantID] = mutableVariant
                }
            }
        }

        return ReceiptCommitPlan(
            updatedFridgeItems: Array(updatedFridgeByKey.values),
            purchaseRecords: purchaseRecords,
            storePrices: Array(storePricesByKey.values),
            updatedVariants: Array(updatedVariantsByID.values)
        )
    }

    // MARK: - Line Parsing

    private struct QuantityPriceDetail {
        let quantity: Double
        let unit: MeasurementUnit?
        let totalPrice: Double
    }

    private struct SingleLineParsed {
        let namePart: String
        let explicitQty: Double?
        let explicitUnit: MeasurementUnit?
        let totalPrice: Double
    }

    private static func shouldIgnoreLine(_ line: String) -> Bool {
        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.count < 3 { return true }
        // Разделители "---", "***", "==="
        if trimmed.range(of: #"^[\-\*=_.:/\\\s]+$"#, options: .regularExpression) != nil {
            return true
        }
        // Чистые штрихкоды (8–14 цифр)
        if trimmed.range(of: #"^\d{8,14}$"#, options: .regularExpression) != nil {
            return true
        }
        let lower = trimmed.lowercased().replacingOccurrences(of: "ё", with: "е")
        if ignoredLineKeywords.contains(where: { lower.contains($0) }) {
            return true
        }
        return false
    }

    private static func parseQuantityPriceDetailLine(_ line: String) -> QuantityPriceDetail? {
        let cleaned = line
            .replacingOccurrences(of: "×", with: "x")
            .replacingOccurrences(of: "х", with: "x")
            .replacingOccurrences(of: "Х", with: "x")
            .replacingOccurrences(of: "*", with: "x")
            .replacingOccurrences(of: ",", with: ".")

        // Примеры: "0.750 кг x 3.80 = 2.85", "2 x 2.15 = 4.30", "2 x 2.15 4.30"
        let pattern = #"^\s*(\d+(?:\.\d+)?)\s*(кг|г|гр|мл|л|шт|kg|g|ml|l|pcs)?\.?\s*x\s*(\d+(?:\.\d+)?)(?:\s*=\s*|\s+)(\d+(?:\.\d{1,2})?)\s*(?:byn|руб|р\.?)?\s*$"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
            return nil
        }
        let ns = cleaned as NSString
        guard let match = regex.firstMatch(in: cleaned, range: NSRange(location: 0, length: ns.length)) else {
            return nil
        }
        guard let qty = Double(ns.substring(with: match.range(at: 1))),
              let total = Double(ns.substring(with: match.range(at: 4))),
              qty > 0, total > 0 else {
            return nil
        }
        let unit: MeasurementUnit?
        if match.range(at: 2).location != NSNotFound {
            unit = mapUnit(ns.substring(with: match.range(at: 2)))
        } else {
            unit = nil
        }
        return QuantityPriceDetail(quantity: qty, unit: unit, totalPrice: total)
    }

    private static func parseSingleLineItem(_ line: String) -> SingleLineParsed? {
        let cleaned = line.replacingOccurrences(of: ",", with: ".")
        // В конце должна стоять цена (например: "1.85" или "1.85 BYN" или "=1.85")
        let pricePattern = #"(?:=|\s+)(\d+(?:\.\d{1,2})?)\s*(?:byn|руб|р\.?)?\s*$"#
        guard let priceRegex = try? NSRegularExpression(pattern: pricePattern, options: [.caseInsensitive]) else {
            return nil
        }
        let ns = cleaned as NSString
        guard let priceMatch = priceRegex.firstMatch(in: cleaned, range: NSRange(location: 0, length: ns.length)),
              let totalPrice = Double(ns.substring(with: priceMatch.range(at: 1))),
              totalPrice > 0 else {
            return nil
        }

        let beforePrice = ns.substring(to: priceMatch.range.location).trimmingCharacters(in: .whitespacesAndNewlines)
        guard beforePrice.range(of: #"[A-Za-zА-Яа-яЁё]{2,}"#, options: .regularExpression) != nil else {
            return nil
        }

        // Проверяем, не заканчивается ли часть до цены количеством, например "Молоко 2.5% 1000 мл"
        let trailingPack = extractPackFromText(beforePrice)
        return SingleLineParsed(
            namePart: beforePrice,
            explicitQty: trailingPack?.quantity,
            explicitUnit: trailingPack?.unit,
            totalPrice: totalPrice
        )
    }

    private static func buildParsedItem(
        rawLine: String,
        nameCandidate: String,
        multiplier: Double?,
        detailUnit: MeasurementUnit?,
        totalPrice: Double,
        products: [Product],
        variants: [ProductVariant]
    ) -> ParsedReceiptItem? {
        let cleanedName = nameCandidate
            .replacingOccurrences(of: #"^\s*\d+[\.\)]\s*"#, with: "", options: .regularExpression)
            .trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "-–—:,;")))
        guard cleanedName.count >= 2 else { return nil }

        let aliasKey = normalizeAliasKey(cleanedName)
        let match = matchProductAndVariant(
            name: cleanedName,
            aliasKey: aliasKey,
            products: products,
            variants: variants
        )

        let packInName = extractPackFromText(cleanedName)
        let baseUnit = match.product?.baseUnit ?? detailUnit?.expectedBaseUnit ?? packInName?.unit.expectedBaseUnit ?? .piece

        let resolved: (baseQty: Double, displayUnit: MeasurementUnit) = resolveQuantity(
            multiplier: multiplier,
            detailUnit: detailUnit,
            packInName: packInName,
            expectedBaseUnit: baseUnit
        )

        return ParsedReceiptItem(
            rawLine: rawLine,
            rawAliasKey: aliasKey,
            parsedName: cleanedName,
            quantityInBaseUnit: resolved.baseQty,
            displayUnit: resolved.displayUnit,
            totalPrice: totalPrice,
            matchedProductID: match.product?.id,
            matchedVariantID: match.variant?.id,
            confidence: match.confidence,
            isIncluded: match.product != nil || totalPrice > 0
        )
    }

    private static func resolveQuantity(
        multiplier: Double?,
        detailUnit: MeasurementUnit?,
        packInName: (quantity: Double, unit: MeasurementUnit)?,
        expectedBaseUnit: BaseUnit
    ) -> (baseQty: Double, displayUnit: MeasurementUnit) {
        // 1. Явная весовая/объёмная строка множителя: "0.750 кг x 3.80 = 2.85"
        if let multiplier, let detailUnit,
           let baseQty = UnitConverter.toBaseUnit(quantity: multiplier, from: detailUnit, expectedBaseUnit: expectedBaseUnit) {
            return (baseQty, detailUnit)
        }

        // 2. Упаковка в названии (например: "900 мл" или "0.5 кг") × количество штук из строки "2 x 2.15 = 4.30"
        if let packInName,
           let unitPackBase = UnitConverter.toBaseUnit(quantity: packInName.quantity, from: packInName.unit, expectedBaseUnit: expectedBaseUnit) {
            let count = max(1.0, multiplier ?? 1.0)
            // Если однострочный формат продублировал explicitQty == packInName.quantity, не умножаем дважды
            if let multiplier, detailUnit == packInName.unit && abs(multiplier - packInName.quantity) < 0.0001 {
                return (unitPackBase, packInName.unit)
            }
            return (unitPackBase * count, packInName.unit)
        }

        // 3. Просто число из строки множителя (например "2 x 1.50 = 3.00")
        if let multiplier, multiplier > 0 {
            if expectedBaseUnit == .piece {
                return (multiplier, .piece)
            }
            // Если продукт весовой/объёмный, но в строке указан вес без единицы ("0.750 x 3.80")
            if multiplier < 10 && multiplier.truncatingRemainder(dividingBy: 1) != 0 {
                let unit: MeasurementUnit = expectedBaseUnit == .milliliter ? .liter : .kilogram
                return (multiplier * 1000.0, unit)
            }
            return (expectedBaseUnit == .milliliter ? multiplier * 1000.0 : multiplier * 1000.0,
                    expectedBaseUnit == .milliliter ? .liter : .kilogram)
        }

        switch expectedBaseUnit {
        case .gram: return (1000, .kilogram)
        case .milliliter: return (1000, .liter)
        case .piece: return (1, .piece)
        }
    }

    private static func extractPackFromText(_ text: String) -> (quantity: Double, unit: MeasurementUnit)? {
        let normalized = text.replacingOccurrences(of: ",", with: ".")
        let pattern = #"(\d+(?:\.\d+)?)\s*(кг|гр|г|мл|л|шт|kg|gr|g|ml|l|pcs)\b"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
            return nil
        }
        let ns = normalized as NSString
        let matches = regex.matches(in: normalized, range: NSRange(location: 0, length: ns.length))
        guard let match = matches.last,
              let qty = Double(ns.substring(with: match.range(at: 1))),
              qty > 0,
              let unit = mapUnit(ns.substring(with: match.range(at: 2))) else {
            return nil
        }
        return (qty, unit)
    }

    private static func mapUnit(_ raw: String) -> MeasurementUnit? {
        switch raw.lowercased().replacingOccurrences(of: ".", with: "") {
        case "г", "гр", "g", "gr": return .gram
        case "кг", "kg": return .kilogram
        case "мл", "ml": return .milliliter
        case "л", "l": return .liter
        case "шт", "pcs": return .piece
        default: return nil
        }
    }

    // MARK: - Date & Total Extraction

    private static func extractDate(from lines: [String]) -> Date? {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "dd.MM.yyyy"

        let pattern = #"\b(\d{2}\.\d{2}\.\d{4})\b"#
        for line in lines {
            if let range = line.range(of: pattern, options: .regularExpression) {
                if let date = formatter.date(from: String(line[range])) {
                    return date
                }
            }
        }
        return nil
    }

    private static func extractReceiptTotal(from lines: [String]) -> Double? {
        for line in lines.reversed() {
            let lower = line.lowercased()
            if lower.contains("итого") || lower.contains("к оплате") || lower.contains("всего") {
                let cleaned = line.replacingOccurrences(of: ",", with: ".")
                if let range = cleaned.range(of: #"(\d+(?:\.\d{1,2})?)\s*(?:byn|руб|р\.?)?\s*$"#, options: [.regularExpression, .caseInsensitive]) {
                    let numeric = String(cleaned[range])
                        .replacingOccurrences(of: #"[^\d.]"#, with: "", options: .regularExpression)
                    if let val = Double(numeric), val > 0 {
                        return val
                    }
                }
            }
        }
        return nil
    }

    // MARK: - Product & Variant Matching

    private static func matchProductAndVariant(
        name: String,
        aliasKey: String,
        products: [Product],
        variants: [ProductVariant]
    ) -> (product: Product?, variant: ProductVariant?, confidence: Double) {
        let productsByID = Dictionary(uniqueKeysWithValues: products.map { ($0.id, $0) })

        // 1. Точное совпадение по сохранённым алиасам разновидности (100% автоузнавание)
        if !aliasKey.isEmpty {
            for variant in variants {
                if variant.aliases.contains(where: { normalizeAliasKey($0) == aliasKey }),
                   let product = productsByID[variant.productID] {
                    return (product, variant, 1.0)
                }
            }
        }

        // 2. Нормализация + раскрытие сокращений чеков + стемминг
        var expanded = name
            .lowercased()
            .replacingOccurrences(of: "ё", with: "е")
            .replacingOccurrences(of: ",", with: ".")
        for rule in abbreviationReplacements {
            expanded = expanded.replacingOccurrences(
                of: rule.pattern,
                with: rule.replacement,
                options: .regularExpression
            )
        }
        let cleanedTokens = tokenizeAndStem(expanded)
        guard !cleanedTokens.isEmpty else {
            return (nil, nil, 0)
        }
        let tokenSet = Set(cleanedTokens)

        var bestProduct: Product?
        var bestScore: Double = 0

        for product in products {
            let pTokens = tokenizeAndStem(product.name)
            guard !pTokens.isEmpty else { continue }
            let overlap = pTokens.filter { tokenSet.contains($0) }.count
            guard overlap > 0 else { continue }

            var score = Double(overlap) / Double(pTokens.count)
            // Бонус за полное совпадение всех слов продукта
            if overlap == pTokens.count {
                score += 0.25
            }
            // Бонус если первое слово продукта совпало
            if tokenSet.contains(pTokens[0]) {
                score += 0.1
            }
            // Штраф за длинные названия, если совпало только 1 слово из 2+
            if overlap < pTokens.count && pTokens.count >= 2 {
                score -= 0.15
            }
            // Короткое точное название (например, «Молоко коровье» при запросе «молоко 2.5%»)
            if product.name.lowercased().hasPrefix("молоко коровье") && tokenSet.contains(stemRussian("молоко")) {
                let isPlantMilk = ["кокосов", "миндальн", "соев", "овсян"].contains { stem in
                    cleanedTokens.contains { $0.hasPrefix(stem) }
                }
                if !isPlantMilk {
                    score = max(score, 0.95)
                }
            }

            if score > bestScore {
                bestScore = score
                bestProduct = product
            }
        }

        guard let product = bestProduct, bestScore >= 0.45 else {
            return (nil, nil, 0)
        }

        let productVariants = variants.filter { $0.productID == product.id }
        let matchedVariant = matchVariant(in: expanded, variants: productVariants)
        let confidence = min(0.95, max(0.5, bestScore / 1.35))
        return (product, matchedVariant, confidence)
    }

    private static func matchVariant(in expandedLowerText: String, variants: [ProductVariant]) -> ProductVariant? {
        guard !variants.isEmpty else { return nil }

        // Проверяем жирность / безлактозное
        if expandedLowerText.contains("безлактоз") {
            if let match = variants.first(where: { $0.name.lowercased().contains("безлактоз") }) {
                return match
            }
        }

        if let pctRange = expandedLowerText.range(of: #"\d+(?:\.\d+)?\s*%"#, options: .regularExpression) {
            let pctDigits = String(expandedLowerText[pctRange])
                .replacingOccurrences(of: " ", with: "")
                .replacingOccurrences(of: "%", with: "")
            if let match = variants.first(where: {
                $0.name.replacingOccurrences(of: ",", with: ".").replacingOccurrences(of: "%", with: "").trimmingCharacters(in: .whitespaces) == pctDigits
            }) {
                return match
            }
        }

        for variant in variants {
            let vName = variant.name.lowercased().replacingOccurrences(of: ",", with: ".")
            if vName.count >= 2 && expandedLowerText.contains(vName) {
                return variant
            }
            if let brand = variant.brand?.lowercased(), brand.count >= 3 && expandedLowerText.contains(brand) {
                return variant
            }
        }

        return variants.first(where: \.isDefaultChoice)
    }

    private static func tokenizeAndStem(_ text: String) -> [String] {
        let letters = text.lowercased().replacingOccurrences(of: "ё", with: "е").unicodeScalars.map { scalar -> Character in
            CharacterSet.letters.contains(scalar) ? Character(scalar) : " "
        }
        return String(letters)
            .split(whereSeparator: { $0.isWhitespace })
            .map { stemRussian(String($0)) }
            .filter { $0.count >= 2 }
    }

    private static func stemRussian(_ token: String) -> String {
        guard token.count >= 4 else { return token }
        var stemmed = token
        for suffix in russianSuffixes {
            if token.hasSuffix(suffix) && token.count - suffix.count >= 3 {
                stemmed = String(token.dropLast(suffix.count))
                break
            }
        }
        if stemmed.count >= 4 && stemmed.hasSuffix("ец") {
            stemmed = String(stemmed.dropLast(2)) + "ц"
        }
        return stemmed
    }
}

private extension MeasurementUnit {
    var expectedBaseUnit: BaseUnit {
        switch self {
        case .gram, .kilogram: return .gram
        case .milliliter, .liter: return .milliliter
        case .piece: return .piece
        case .can, .pack, .bunch, .tablespoon, .teaspoon, .pinch, .toTaste: return .gram
        }
    }
}
