import Foundation

public struct ParsedRecipeIngredient: Identifiable, Sendable, Equatable, Hashable {
    public let id: UUID
    public var rawLine: String
    public var parsedName: String
    public var quantity: Double
    public var unit: MeasurementUnit
    public var matchedProductID: UUID?
    public var matchedProductName: String?

    public init(
        id: UUID = UUID(),
        rawLine: String,
        parsedName: String,
        quantity: Double,
        unit: MeasurementUnit,
        matchedProductID: UUID? = nil,
        matchedProductName: String? = nil
    ) {
        self.id = id
        self.rawLine = rawLine
        self.parsedName = parsedName
        self.quantity = quantity
        self.unit = unit
        self.matchedProductID = matchedProductID
        self.matchedProductName = matchedProductName
    }
}

public struct ParsedRecipeDraft: Sendable, Equatable {
    public var title: String
    public var descriptionText: String
    public var servings: Int?
    public var prepTimeMinutes: Int?
    public var ingredients: [ParsedRecipeIngredient]
    public var steps: [String]

    public var isEmpty: Bool {
        title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        ingredients.isEmpty &&
        steps.isEmpty
    }

    public init(
        title: String = "",
        descriptionText: String = "",
        servings: Int? = nil,
        prepTimeMinutes: Int? = nil,
        ingredients: [ParsedRecipeIngredient] = [],
        steps: [String] = []
    ) {
        self.title = title
        self.descriptionText = descriptionText
        self.servings = servings
        self.prepTimeMinutes = prepTimeMinutes
        self.ingredients = ingredients
        self.steps = steps
    }
}

public enum RecipeTextParser {
    private enum SectionKind {
        case header
        case ingredients
        case steps
    }

    private enum ParsedUnitToken {
        case measurement(MeasurementUnit)
        case cup
    }

    private static let ingredientHeaders: [String] = [
        "ингредиенты", "продукты", "состав", "нам понадобится", "понадобится", "что нужно", "ingredients"
    ]

    private static let stepHeaders: [String] = [
        "способ приготовления", "рецепт приготовления", "приготовление", "шаги", "инструкция",
        "как готовить", "метод", "directions", "instructions", "steps", "method"
    ]

    private static let russianSuffixes: [String] = [
        "ого", "его", "ому", "ему", "ыми", "ими", "ами", "ями",
        "ов", "ев", "ей", "ий", "ый", "ой", "ая", "яя", "ое", "ее",
        "ые", "ие", "ам", "ям", "ах", "ях", "ом", "ем", "ою", "ею",
        "а", "я", "у", "ю", "ы", "и", "е", "о", "ь"
    ]

    private static let unicodeFractions: [Character: String] = [
        "½": "0.5",
        "¼": "0.25",
        "¾": "0.75",
        "⅓": "0.33",
        "⅔": "0.67",
        "⅛": "0.125"
    ]

    public static func parse(_ rawText: String, products: [Product]) -> ParsedRecipeDraft {
        let normalized = rawText
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        let lines = normalized
            .split(separator: "\n", omittingEmptySubsequences: false)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        guard !lines.isEmpty else {
            return ParsedRecipeDraft()
        }

        let activeProducts = products.filter { $0.deletedAt == nil }

        var title = ""
        var descriptionLines: [String] = []
        var servings: Int?
        var prepTimeMinutes: Int?
        var ingredientLines: [String] = []
        var stepLines: [String] = []

        let hasExplicitSections = lines.contains { detectSection($0) != nil }

        if hasExplicitSections {
            var currentSection: SectionKind = .header
            for line in lines {
                if let section = detectSection(line) {
                    currentSection = section
                    continue
                }
                switch currentSection {
                case .header:
                    if let parsedServings = extractServings(from: line) {
                        servings = servings ?? parsedServings
                        if isMetadataOnlyLine(line) { continue }
                    }
                    if let parsedMinutes = extractPrepTimeMinutes(from: line) {
                        prepTimeMinutes = prepTimeMinutes ?? parsedMinutes
                        if isMetadataOnlyLine(line) { continue }
                    }
                    if title.isEmpty {
                        title = cleanTitle(line)
                    } else if !isMetadataOnlyLine(line) {
                        descriptionLines.append(line)
                    }
                case .ingredients:
                    if let parsedServings = extractServings(from: line), isMetadataOnlyLine(line) {
                        servings = servings ?? parsedServings
                        continue
                    }
                    if let parsedMinutes = extractPrepTimeMinutes(from: line), isMetadataOnlyLine(line) {
                        prepTimeMinutes = prepTimeMinutes ?? parsedMinutes
                        continue
                    }
                    ingredientLines.append(line)
                case .steps:
                    stepLines.append(line)
                }
            }
        } else {
            var seenIngredients = false
            for (index, line) in lines.enumerated() {
                if let parsedServings = extractServings(from: line), isMetadataOnlyLine(line) {
                    servings = servings ?? parsedServings
                    continue
                }
                if let parsedMinutes = extractPrepTimeMinutes(from: line), isMetadataOnlyLine(line) {
                    prepTimeMinutes = prepTimeMinutes ?? parsedMinutes
                    continue
                }
                if index == 0 && !looksLikeIngredientLine(line) && !looksLikeStepLine(line) {
                    title = cleanTitle(line)
                    continue
                }
                if looksLikeStepLine(line) {
                    stepLines.append(line)
                    continue
                }
                if looksLikeIngredientLine(line) && stepLines.isEmpty {
                    seenIngredients = true
                    ingredientLines.append(line)
                    continue
                }
                if seenIngredients || !stepLines.isEmpty {
                    if line.count >= 18 || line.contains(".") {
                        stepLines.append(line)
                    } else if stepLines.isEmpty {
                        ingredientLines.append(line)
                    } else {
                        stepLines.append(line)
                    }
                } else if title.isEmpty {
                    title = cleanTitle(line)
                } else {
                    descriptionLines.append(line)
                }
            }
        }

        let parsedIngredients = ingredientLines.compactMap { line -> ParsedRecipeIngredient? in
            parseIngredientLine(line, products: activeProducts)
        }
        let parsedSteps = stepLines.compactMap { line -> String? in
            let cleaned = stripStepPrefix(line)
            return cleaned.isEmpty ? nil : cleaned
        }

        return ParsedRecipeDraft(
            title: title,
            descriptionText: descriptionLines.joined(separator: "\n"),
            servings: servings,
            prepTimeMinutes: prepTimeMinutes,
            ingredients: parsedIngredients,
            steps: parsedSteps
        )
    }

    public static func matchProduct(name: String, in products: [Product]) -> Product? {
        let queryNorm = normalizeText(name)
        guard !queryNorm.isEmpty else { return nil }
        let queryTokens = tokenizeAndStem(queryNorm)
        guard !queryTokens.isEmpty else { return nil }

        let activeProducts = products.filter { $0.deletedAt == nil }
        var bestProduct: Product?
        var bestScore: Double = 0
        var bestTokenCount = Int.max

        for product in activeProducts {
            var candidates: [String] = [product.name]
            if let nameEn = product.nameEn, !nameEn.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                candidates.append(nameEn)
            }

            for candidate in candidates {
                let prodNorm = normalizeText(candidate)
                guard !prodNorm.isEmpty else { continue }
                let prodTokens = tokenizeAndStem(prodNorm)
                guard !prodTokens.isEmpty else { continue }

                let score: Double
                if queryNorm == prodNorm {
                    score = 100
                } else if queryTokens == prodTokens {
                    score = 90
                } else {
                    let querySet = Set(queryTokens)
                    let prodSet = Set(prodTokens)
                    if querySet.isSubset(of: prodSet) {
                        score = 75
                    } else if prodSet.isSubset(of: querySet) {
                        score = 70
                    } else {
                        let intersectionCount = querySet.intersection(prodSet).count
                        let ratio = Double(intersectionCount) / Double(max(querySet.count, prodSet.count))
                        if ratio >= 0.6 {
                            score = 50 + (ratio - 0.6) * 37.5
                        } else {
                            score = 0
                        }
                    }
                }

                if score >= 50 {
                    if score > bestScore || (score == bestScore && prodTokens.count < bestTokenCount) {
                        bestScore = score
                        bestProduct = product
                        bestTokenCount = prodTokens.count
                    }
                }
            }
        }

        return bestProduct
    }

    // MARK: - Section & Metadata Helpers

    private static func detectSection(_ line: String) -> SectionKind? {
        let stripped = line
            .trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: ":-–—•*#")))
            .filter { $0.isLetter || $0.isWhitespace }
            .lowercased()
            .trimmingCharacters(in: .whitespacesAndNewlines)

        guard !stripped.isEmpty, stripped.count <= 32 else { return nil }

        if ingredientHeaders.contains(stripped) {
            return .ingredients
        }
        if stepHeaders.contains(stripped) {
            return .steps
        }
        return nil
    }

    private static func cleanTitle(_ line: String) -> String {
        var result = line.trimmingCharacters(in: .whitespacesAndNewlines)
        result = result.replacingOccurrences(of: #"^#+\s*"#, with: "", options: .regularExpression)
        result = result.replacingOccurrences(of: #"^(?i)(рецепт|recipe)\s*:\s*"#, with: "", options: .regularExpression)
        result = result.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "\"«»“”")))
        return result
    }

    private static func isMetadataOnlyLine(_ line: String) -> Bool {
        let lower = line.lowercased()
        let hasMetaKeyword = lower.contains("порц") || lower.contains("serv") || lower.contains("время") || lower.contains("time")
        if hasMetaKeyword && line.count <= 48 {
            return true
        }
        let durationOnlyPattern = #"^(\d+\s*(ч|час|часа|часов|h|hr|hrs|hour|hours)\s*)?(\d+\s*(мин|минут|минуты|m|min|mins|minute|minutes))?$"#
        let trimmed = lower.trimmingCharacters(in: .whitespacesAndNewlines)
        return !trimmed.isEmpty && trimmed.range(of: durationOnlyPattern, options: .regularExpression) != nil
    }

    private static func extractServings(from line: String) -> Int? {
        let patterns = [
            #"(?i)(\d{1,2})\s*порц"#,
            #"(?i)порци[ийя]?\s*[:\-–—]?\s*(\d{1,2})"#,
            #"(?i)servings?\s*[:\-–—]?\s*(\d{1,2})"#,
            #"(?i)(\d{1,2})\s*servings?"#
        ]
        for pattern in patterns {
            if let match = firstCapture(in: line, pattern: pattern),
               let value = Int(match), (1...20).contains(value) {
                return value
            }
        }
        return nil
    }

    private static func extractPrepTimeMinutes(from line: String) -> Int? {
        let lower = line.lowercased()
        let hasTimeHint = lower.contains("время") || lower.contains("time") || isMetadataOnlyLine(line)
        guard hasTimeHint else { return nil }

        var total = 0
        if let hStr = firstCapture(in: lower, pattern: #"(\d{1,2})\s*(?:ч(?:ас(?:а|ов)?)?|h(?:r|rs|our|ours)?)\b"#),
           let hours = Int(hStr) {
            total += hours * 60
        }
        if let mStr = firstCapture(in: lower, pattern: #"(\d{1,3})\s*(?:мин(?:ут[аы]?)?|m(?:in|ins|inute|inutes)?)\b"#),
           let mins = Int(mStr) {
            total += mins
        }
        return total > 0 ? total : nil
    }

    private static func looksLikeStepLine(_ line: String) -> Bool {
        let patterns = [
            #"^\d+[\.\)]\s+"#,
            #"^(?i)(шаг|step)\s*\d+[\.:\)\-–—]?\s+"#
        ]
        return patterns.contains { line.range(of: $0, options: .regularExpression) != nil }
    }

    private static func looksLikeIngredientLine(_ line: String) -> Bool {
        let cleaned = stripBullet(replaceUnicodeFractions(line))
        let lower = cleaned.lowercased()
        if lower.contains("по вкусу") || lower.contains("to taste") || lower.contains("щепот") || lower.contains("pinch") {
            return true
        }
        let unitTokenPattern = #"(?<![а-яa-z])(кг|г|гр|мл|л|шт|бан(?:к[аиуе]|ок|очк[аиу]|очек|\.)?|уп(?:аковк[аиу]|аковок|\.)?|пач(?:к[аиу]|ек)|пуч(?:ок|ка|ков|к[аи]|\.)?|веточ(?:к[аиу]|ек)|ломтик(?:а|ов)?|кусоч(?:ек|ка|ков)|зубч(?:ик(?:а|ов)?|к[аи])?|ст\.?\s*л\.?|ч\.?\s*л\.?|стак(?:ан|ана|анов)?|kg|g|gr|grams?|ml|l|pcs?|pc|cans?|jars?|packs?|packages?|bunch(?:es)?|tbsp|tsp|cups?)(?![а-яa-z])"#
        if lower.range(of: #"[\-–—:]\s*\d"#, options: .regularExpression) != nil {
            return true
        }
        if lower.range(of: #"^\d"#, options: .regularExpression) != nil && lower.range(of: unitTokenPattern, options: .regularExpression) != nil {
            return true
        }
        if lower.range(of: #"\d[\d,\./]*\s*"# + unitTokenPattern, options: .regularExpression) != nil {
            return true
        }
        return false
    }

    // MARK: - Ingredient Line Parsing

    private static func parseIngredientLine(_ rawLine: String, products: [Product]) -> ParsedRecipeIngredient? {
        let line = replaceUnicodeFractions(stripBullet(rawLine)).trimmingCharacters(in: .whitespacesAndNewlines)
        guard !line.isEmpty else { return nil }

        // 1. "по вкусу" / "to taste"
        if let range = line.range(of: #"(?i)[\s\-–—:,]*(по\s+вкусу|to\s+taste)\.?$"#, options: .regularExpression) {
            let name = cleanIngredientName(String(line[..<range.lowerBound]))
            guard !name.isEmpty else { return nil }
            let matched = matchProduct(name: name, in: products)
            return ParsedRecipeIngredient(
                rawLine: rawLine,
                parsedName: name,
                quantity: 1,
                unit: .toTaste,
                matchedProductID: matched?.id,
                matchedProductName: matched?.name
            )
        }

        // 2. "щепотка соли" / "соль — щепотка"
        if let range = line.range(of: #"(?i)^(щепотк[аиу]?|pinch\s+of|pinch)\s+"#, options: .regularExpression) {
            let name = cleanIngredientName(String(line[range.upperBound...]))
            guard !name.isEmpty else { return nil }
            let matched = matchProduct(name: name, in: products)
            return ParsedRecipeIngredient(
                rawLine: rawLine,
                parsedName: name,
                quantity: 1,
                unit: .pinch,
                matchedProductID: matched?.id,
                matchedProductName: matched?.name
            )
        }
        if let range = line.range(of: #"(?i)[\s\-–—:,]*(щепотк[аиу]?|pinch)\.?$"#, options: .regularExpression) {
            let name = cleanIngredientName(String(line[..<range.lowerBound]))
            guard !name.isEmpty else { return nil }
            let matched = matchProduct(name: name, in: products)
            return ParsedRecipeIngredient(
                rawLine: rawLine,
                parsedName: name,
                quantity: 1,
                unit: .pinch,
                matchedProductID: matched?.id,
                matchedProductName: matched?.name
            )
        }

        // 3. Разделитель "Название — количество [ед.]"
        if let sepMatch = line.range(of: #"\s+[—–\-]\s+|:\s+"#, options: .regularExpression) {
            let left = String(line[..<sepMatch.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
            let right = String(line[sepMatch.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
            if let (qty, unitToken) = parseQuantityAndUnit(right, expectLeading: true) {
                let name = cleanIngredientName(left)
                if !name.isEmpty {
                    return buildIngredient(rawLine: rawLine, name: name, quantity: qty, unitToken: unitToken, products: products)
                }
            }
        }

        // 4. Формат в начале строки: "300 г куриного филе", "1/2 ч. л. соли", "2 яйца"
        if let (qty, unitToken, rest) = parseLeadingQuantityUnitAndName(line) {
            let name = cleanIngredientName(rest)
            if !name.isEmpty {
                return buildIngredient(rawLine: rawLine, name: name, quantity: qty, unitToken: unitToken, products: products)
            }
        }

        // 5. Формат в конце строки без тире: "Куриное филе 300 г"
        if let (namePart, qty, unitToken) = parseTrailingQuantityAndUnit(line) {
            let name = cleanIngredientName(namePart)
            if !name.isEmpty {
                return buildIngredient(rawLine: rawLine, name: name, quantity: qty, unitToken: unitToken, products: products)
            }
        }

        // 6. Только название продукта
        let fallbackName = cleanIngredientName(line)
        guard !fallbackName.isEmpty else { return nil }
        let matched = matchProduct(name: fallbackName, in: products)
        let defaultUnit: MeasurementUnit = matched.map { MeasurementUnit(rawValue: $0.baseUnit.rawValue) ?? .piece } ?? .piece
        let defaultQty: Double = defaultUnit == .piece ? 1 : 100
        return ParsedRecipeIngredient(
            rawLine: rawLine,
            parsedName: fallbackName,
            quantity: defaultQty,
            unit: matched?.isDefaultToTaste == true ? .toTaste : defaultUnit,
            matchedProductID: matched?.id,
            matchedProductName: matched?.name
        )
    }

    private static func buildIngredient(
        rawLine: String,
        name: String,
        quantity: Double,
        unitToken: ParsedUnitToken?,
        products: [Product]
    ) -> ParsedRecipeIngredient {
        let matched = matchProduct(name: name, in: products)
        var resolvedQty = max(0.01, quantity)
        var resolvedUnit: MeasurementUnit

        if let unitToken {
            switch unitToken {
            case .cup:
                resolvedQty *= 200
                resolvedUnit = (matched?.baseUnit == .gram) ? .gram : .milliliter
            case .measurement(let unit):
                resolvedUnit = unit
            }
        } else {
            resolvedUnit = matched?.baseUnit == .gram ? .gram : (matched?.baseUnit == .milliliter ? .milliliter : .piece)
        }

        // Согласование единицы с найденным продуктом
        if let matched, resolvedUnit.isExact {
            if let expected = resolvedUnit.correspondingBaseUnit, expected != matched.baseUnit {
                switch (resolvedUnit, matched.baseUnit) {
                case (.gram, .milliliter):
                    resolvedUnit = .milliliter
                case (.milliliter, .gram):
                    resolvedUnit = .gram
                case (.kilogram, .milliliter):
                    resolvedUnit = .liter
                case (.liter, .gram):
                    resolvedUnit = .kilogram
                case (.piece, .gram):
                    // Сохраняем штуки как `.piece` — конвертация в граммы и КБЖУ идёт сквозь весь домен через `gramsPerPiece`
                    break
                default:
                    break
                }
            }
        }

        return ParsedRecipeIngredient(
            rawLine: rawLine,
            parsedName: name,
            quantity: resolvedQty,
            unit: resolvedUnit,
            matchedProductID: matched?.id,
            matchedProductName: matched?.name
        )
    }

    private static let quantityPattern = #"(\d+(?:[.,]\d+)?/\d+|\d+\s*/\s*\d+|\d+(?:[.,]\d+)?)(?:\s*[\-–—]\s*\d+(?:[.,]\d+)?)?"#
    private static let unitRegexPattern = #"(ст\.?\s*л\.?|ч\.?\s*л\.?|tablespoons?|teaspoons?|tbsp\.?|tsp\.?|стак(?:ан|ана|анов)?|cups?|килограмм(?:а|ов)?|грамм(?:а|ов)?|миллилитр(?:а|ов)?|литр(?:а|ов)?|бан(?:к[аиуе]|ок|очк[аиу]|очек)?|уп(?:аковк[аиу]|аковок|\.)?|пач(?:к[аиу]|ек)|пуч(?:ок|ка|ков|к[аи]|\.)?|веточ(?:к[аиу]|ек)|ломтик(?:а|ов)?|кусоч(?:ек|ка|ков)|зубч(?:ик(?:а|ов)?|к[аи])?|штук(?:а|и)?|щепотк[аиу]?|кг\.?|гр\.?|г\.?|мл\.?|л\.?|шт\.?|kg\.?|grams?|gr\.?|g\.?|ml\.?|liters?|litres?|l\.?|cans?|jars?|packs?|packages?|bunch(?:es)?|pieces?|pcs?\.?|pinch)"#

    private static func parseQuantityAndUnit(_ text: String, expectLeading: Bool) -> (Double, ParsedUnitToken?)? {
        let pattern = expectLeading
            ? #"^\s*"# + quantityPattern + #"(?:\s*"# + unitRegexPattern + #")?"#
            : quantityPattern + #"(?:\s*"# + unitRegexPattern + #")?\s*$"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return nil }
        let ns = text as NSString
        guard let match = regex.firstMatch(in: text, range: NSRange(location: 0, length: ns.length)) else { return nil }

        let qtyRaw = ns.substring(with: match.range(at: 1))
        guard let qty = parseNumber(qtyRaw) else { return nil }

        var unitToken: ParsedUnitToken?
        if match.range(at: 2).location != NSNotFound {
            let unitRaw = ns.substring(with: match.range(at: 2))
            unitToken = mapUnitToken(unitRaw)
        }
        return (qty, unitToken)
    }

    private static func parseLeadingQuantityUnitAndName(_ text: String) -> (Double, ParsedUnitToken?, String)? {
        let pattern = #"^\s*"# + quantityPattern + #"(?:\s*"# + unitRegexPattern + #")?\s+(.+)$"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return nil }
        let ns = text as NSString
        guard let match = regex.firstMatch(in: text, range: NSRange(location: 0, length: ns.length)) else { return nil }

        let qtyRaw = ns.substring(with: match.range(at: 1))
        guard let qty = parseNumber(qtyRaw) else { return nil }

        var unitToken: ParsedUnitToken?
        if match.range(at: 2).location != NSNotFound {
            let unitRaw = ns.substring(with: match.range(at: 2))
            unitToken = mapUnitToken(unitRaw)
        }
        let rest = ns.substring(with: match.range(at: 3)).trimmingCharacters(in: .whitespacesAndNewlines)
        return (qty, unitToken, rest)
    }

    private static func parseTrailingQuantityAndUnit(_ text: String) -> (String, Double, ParsedUnitToken?)? {
        let pattern = #"^(.+?)\s+"# + quantityPattern + #"(?:\s*"# + unitRegexPattern + #")?\.?$"#
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return nil }
        let ns = text as NSString
        guard let match = regex.firstMatch(in: text, range: NSRange(location: 0, length: ns.length)) else { return nil }

        let namePart = ns.substring(with: match.range(at: 1)).trimmingCharacters(in: .whitespacesAndNewlines)
        let qtyRaw = ns.substring(with: match.range(at: 2))
        guard let qty = parseNumber(qtyRaw) else { return nil }

        var unitToken: ParsedUnitToken?
        if match.range(at: 3).location != NSNotFound {
            let unitRaw = ns.substring(with: match.range(at: 3))
            unitToken = mapUnitToken(unitRaw)
        }
        return (namePart, qty, unitToken)
    }

    private static func parseNumber(_ raw: String) -> Double? {
        let cleaned = raw
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: ",", with: ".")
        if cleaned.contains("/") {
            let parts = cleaned.split(separator: "/")
            guard parts.count == 2,
                  let num = Double(parts[0]),
                  let den = Double(parts[1]),
                  den > 0 else {
                return nil
            }
            return num / den
        }
        return Double(cleaned)
    }

    private static func mapUnitToken(_ raw: String) -> ParsedUnitToken? {
        let compact = raw
            .lowercased()
            .replacingOccurrences(of: ".", with: "")
            .replacingOccurrences(of: " ", with: "")

        switch compact {
        case "г", "гр", "грамм", "грамма", "граммов", "g", "gr", "gram", "grams":
            return .measurement(.gram)
        case "кг", "килограмм", "килограмма", "килограммов", "kg":
            return .measurement(.kilogram)
        case "мл", "миллилитр", "миллилитра", "миллилитров", "ml":
            return .measurement(.milliliter)
        case "л", "литр", "литра", "литров", "l", "liter", "liters", "litre", "litres":
            return .measurement(.liter)
        case "шт", "штука", "штуки", "штук", "зубчик", "зубчика", "зубчиков", "зубч", "зуб", "зубка", "зубки", "веточка", "веточки", "веточку", "веточек", "ломтик", "ломтика", "ломтиков", "кусочек", "кусочка", "кусочков", "pc", "pcs", "piece", "pieces":
            return .measurement(.piece)
        case "бан", "банка", "банки", "банку", "банке", "банок", "баночка", "баночки", "баночку", "баночек", "can", "cans", "jar", "jars":
            return .measurement(.can)
        case "уп", "упаковка", "упаковки", "упаковку", "упаковок", "пачка", "пачки", "пачку", "пачек", "pack", "packs", "package", "packages":
            return .measurement(.pack)
        case "пуч", "пучок", "пучка", "пучков", "пучки", "bunch", "bunches":
            return .measurement(.bunch)
        case "стл", "tbsp", "tablespoon", "tablespoons":
            return .measurement(.tablespoon)
        case "чл", "tsp", "teaspoon", "teaspoons":
            return .measurement(.teaspoon)
        case "щепотка", "щепотки", "щепотку", "pinch":
            return .measurement(.pinch)
        case "стакан", "стакана", "стаканов", "cup", "cups":
            return .cup
        default:
            return nil
        }
    }

    // MARK: - String Cleaning & Stemming

    private static func replaceUnicodeFractions(_ text: String) -> String {
        var result = ""
        for ch in text {
            if let replacement = unicodeFractions[ch] {
                result += replacement + " "
            } else {
                result.append(ch)
            }
        }
        return result
    }

    private static func stripBullet(_ line: String) -> String {
        var result = line.trimmingCharacters(in: .whitespacesAndNewlines)
        result = result.replacingOccurrences(
            of: #"^(?:[-•–—*·✅☑▪▸]+|\d+[\.\)])\s*"#,
            with: "",
            options: .regularExpression
        )
        return result.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func stripStepPrefix(_ line: String) -> String {
        var result = line.trimmingCharacters(in: .whitespacesAndNewlines)
        result = result.replacingOccurrences(
            of: #"^(?:(?i)(?:шаг|step)\s*\d+[\.:\)\-–—]?\s*|\d+[\.\)]\s*|[-•–—*·]+\s*)"#,
            with: "",
            options: .regularExpression
        )
        return result.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func cleanIngredientName(_ name: String) -> String {
        var result = name.replacingOccurrences(of: #"\s*\([^)]*\)"#, with: "", options: .regularExpression)
        result = result.trimmingCharacters(in: CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: ".,;:-–—")))
        return result
    }

    private static func normalizeText(_ text: String) -> String {
        let withoutParens = text.replacingOccurrences(of: #"\([^)]*\)"#, with: " ", options: .regularExpression)
        let folded = withoutParens
            .lowercased()
            .replacingOccurrences(of: "ё", with: "е")
        let lettersAndSpaces = folded.unicodeScalars.map { scalar -> Character in
            CharacterSet.alphanumerics.contains(scalar) ? Character(scalar) : " "
        }
        return String(lettersAndSpaces)
            .split(whereSeparator: { $0.isWhitespace })
            .joined(separator: " ")
    }

    private static func tokenizeAndStem(_ normalized: String) -> [String] {
        normalized
            .split(separator: " ")
            .map { stemRussian(String($0)) }
            .filter { !$0.isEmpty }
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
        // Беглая «е» перед «ц» (перец ↔ перца, огурец ↔ огурца)
        if stemmed.count >= 4 && stemmed.hasSuffix("ец") {
            stemmed = String(stemmed.dropLast(2)) + "ц"
        }
        return stemmed
    }

    private static func firstCapture(in text: String, pattern: String) -> String? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: []) else { return nil }
        let ns = text as NSString
        guard let match = regex.firstMatch(in: text, range: NSRange(location: 0, length: ns.length)),
              match.numberOfRanges > 1,
              match.range(at: 1).location != NSNotFound else {
            return nil
        }
        return ns.substring(with: match.range(at: 1))
    }
}
