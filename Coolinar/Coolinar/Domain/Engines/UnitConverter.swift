import Foundation

/// Чистый конвертер единиц измерения и форматер количеств.
public enum UnitConverter {

    /// Конвертирует количество из `unit` в базовую единицу продукта (`g`, `ml`, `pcs`).
    /// Для оценочных единиц (`tbsp`, `tsp`, `pinch`, `toTaste`) или несовместимых размерностей возвращает `nil`.
    public static func toBaseUnit(
        quantity: Double,
        from unit: MeasurementUnit,
        expectedBaseUnit: BaseUnit
    ) -> Double? {
        guard unit.isExact, let unitBase = unit.correspondingBaseUnit, unitBase == expectedBaseUnit else {
            return nil
        }

        switch unit {
        case .gram, .milliliter, .piece:
            return quantity
        case .kilogram, .liter:
            return quantity * 1000.0
        case .tablespoon, .teaspoon, .pinch, .toTaste:
            return nil
        }
    }

    /// Конвертирует количество из базовой единицы в целевую единицу отображения.
    public static func fromBaseUnit(
        quantity: Double,
        baseUnit: BaseUnit,
        to targetUnit: MeasurementUnit
    ) -> Double? {
        guard targetUnit.isExact, let unitBase = targetUnit.correspondingBaseUnit, unitBase == baseUnit else {
            return nil
        }

        switch targetUnit {
        case .gram, .milliliter, .piece:
            return quantity
        case .kilogram, .liter:
            return quantity / 1000.0
        case .tablespoon, .teaspoon, .pinch, .toTaste:
            return nil
        }
    }

    /// Форматирует количество в базовой единице в человекочитаемую строку (например, `1500 г` -> `1.5 кг`).
    public static func formatBaseQuantity(_ quantity: Double, baseUnit: BaseUnit) -> String {
        switch baseUnit {
        case .gram:
            if quantity >= 1000 {
                return "\(formatNumber(quantity / 1000.0)) кг"
            }
            return "\(formatNumber(quantity)) г"
        case .milliliter:
            if quantity >= 1000 {
                return "\(formatNumber(quantity / 1000.0)) л"
            }
            return "\(formatNumber(quantity)) мл"
        case .piece:
            return "\(formatNumber(quantity)) шт"
        }
    }

    private static func formatNumber(_ value: Double) -> String {
        let rounded = (value * 100).rounded() / 100
        if rounded.truncatingRemainder(dividingBy: 1) == 0 {
            return String(Int(rounded))
        }
        return String(format: "%.2g", rounded)
    }
}
