import Foundation

/// Базовая единица хранения остатков и расчёта цены.
public enum BaseUnit: String, Codable, Sendable, CaseIterable, Hashable {
    case gram = "g"
    case milliliter = "ml"
    case piece = "pcs"

    public var localizedShortTitle: String {
        switch self {
        case .gram: return "г"
        case .milliliter: return "мл"
        case .piece: return "шт"
        }
    }
}

/// Единица измерения, используемая в рецептах и интерфейсе.
public enum MeasurementUnit: String, Codable, Sendable, CaseIterable, Hashable {
    // Точные (конвертируемые)
    case gram = "g"
    case kilogram = "kg"
    case milliliter = "ml"
    case liter = "l"
    case piece = "pcs"

    // Тара / упаковки (конвертируемые в граммы через `gramsPerPackage`)
    case can = "can"
    case pack = "pack"
    case bunch = "bunch"

    // Ложки (конвертируемые в г/мл) и оценочные (не блокируют готовку)
    case tablespoon = "tbsp"
    case teaspoon = "tsp"
    case pinch = "pinch"
    case toTaste = "to_taste"

    public var isExact: Bool {
        switch self {
        case .gram, .kilogram, .milliliter, .liter, .piece, .can, .pack, .bunch, .tablespoon, .teaspoon:
            return true
        case .pinch, .toTaste:
            return false
        }
    }

    public var isSpoon: Bool {
        self == .tablespoon || self == .teaspoon
    }

    public var isPackage: Bool {
        self == .can || self == .pack || self == .bunch
    }

    public var correspondingBaseUnit: BaseUnit? {
        switch self {
        case .gram, .kilogram: return .gram
        case .milliliter, .liter: return .milliliter
        case .piece: return .piece
        case .can, .pack, .bunch, .tablespoon, .teaspoon, .pinch, .toTaste: return nil
        }
    }

    public var localizedShortTitle: String {
        switch self {
        case .gram: return "г"
        case .kilogram: return "кг"
        case .milliliter: return "мл"
        case .liter: return "л"
        case .piece: return "шт"
        case .can: return "бан."
        case .pack: return "уп."
        case .bunch: return "пуч."
        case .tablespoon: return "ст. л."
        case .teaspoon: return "ч. л."
        case .pinch: return "щеп."
        case .toTaste: return "по вкусу"
        }
    }
}
