import Foundation

/// Чистый конвертер единиц измерения и форматер количеств.
public enum UnitConverter {
    /// Приблизительный эквивалент 1 столовой и 1 чайной ложки в граммах/миллилитрах.
    public static let baseUnitsPerTablespoon: Double = 15.0
    public static let baseUnitsPerTeaspoon: Double = 5.0

    /// Конвертирует количество из `unit` в базовую единицу продукта (`g`, `ml`, `pcs`).
    /// Ложки (`tbsp`, `tsp`) конвертируются в `g`/`ml` (1 ст. л. = 15, 1 ч. л. = 5); для `pcs` возвращают `nil`.
    /// При передаче `gramsPerPiece > 0` поддерживает конвертацию `pcs ↔ g/kg`.
    /// При передаче `gramsPerPackage > 0` поддерживает конвертацию тары (`can`, `pack`, `bunch`) в `g`.
    /// Для оценочных единиц (`pinch`, `toTaste`) или несовместимых размерностей возвращает `nil`.
    public static func toBaseUnit(
        quantity: Double,
        from unit: MeasurementUnit,
        expectedBaseUnit: BaseUnit,
        gramsPerPiece: Double? = nil,
        gramsPerPackage: Double? = nil
    ) -> Double? {
        switch unit {
        case .tablespoon:
            guard expectedBaseUnit == .gram || expectedBaseUnit == .milliliter else { return nil }
            return quantity * baseUnitsPerTablespoon
        case .teaspoon:
            guard expectedBaseUnit == .gram || expectedBaseUnit == .milliliter else { return nil }
            return quantity * baseUnitsPerTeaspoon
        case .can, .pack, .bunch:
            guard expectedBaseUnit == .gram, let gppkg = gramsPerPackage, gppkg > 0 else { return nil }
            return quantity * gppkg
        case .pinch, .toTaste:
            return nil
        case .piece:
            if expectedBaseUnit == .piece { return quantity }
            if expectedBaseUnit == .gram, let gpp = gramsPerPiece, gpp > 0 {
                return quantity * gpp
            }
            return nil
        case .gram:
            if expectedBaseUnit == .gram { return quantity }
            if expectedBaseUnit == .piece, let gpp = gramsPerPiece, gpp > 0 {
                return quantity / gpp
            }
            return nil
        case .kilogram:
            if expectedBaseUnit == .gram { return quantity * 1000.0 }
            if expectedBaseUnit == .piece, let gpp = gramsPerPiece, gpp > 0 {
                return (quantity * 1000.0) / gpp
            }
            return nil
        case .milliliter:
            guard expectedBaseUnit == .milliliter else { return nil }
            return quantity
        case .liter:
            guard expectedBaseUnit == .milliliter else { return nil }
            return quantity * 1000.0
        }
    }

    /// Конвертирует количество из базовой единицы в целевую единицу отображения.
    /// При передаче `gramsPerPiece > 0` поддерживает `g ↔ pcs/kg`.
    /// При передаче `gramsPerPackage > 0` поддерживает `g ↔ can/pack/bunch`.
    public static func fromBaseUnit(
        quantity: Double,
        baseUnit: BaseUnit,
        to targetUnit: MeasurementUnit,
        gramsPerPiece: Double? = nil,
        gramsPerPackage: Double? = nil
    ) -> Double? {
        switch targetUnit {
        case .tablespoon:
            guard baseUnit == .gram || baseUnit == .milliliter else { return nil }
            return quantity / baseUnitsPerTablespoon
        case .teaspoon:
            guard baseUnit == .gram || baseUnit == .milliliter else { return nil }
            return quantity / baseUnitsPerTeaspoon
        case .can, .pack, .bunch:
            guard baseUnit == .gram, let gppkg = gramsPerPackage, gppkg > 0 else { return nil }
            return quantity / gppkg
        case .pinch, .toTaste:
            return nil
        case .piece:
            if baseUnit == .piece { return quantity }
            if baseUnit == .gram, let gpp = gramsPerPiece, gpp > 0 {
                return quantity / gpp
            }
            return nil
        case .gram:
            if baseUnit == .gram { return quantity }
            if baseUnit == .piece, let gpp = gramsPerPiece, gpp > 0 {
                return quantity * gpp
            }
            return nil
        case .kilogram:
            if baseUnit == .gram { return quantity / 1000.0 }
            if baseUnit == .piece, let gpp = gramsPerPiece, gpp > 0 {
                return (quantity * gpp) / 1000.0
            }
            return nil
        case .milliliter:
            guard baseUnit == .milliliter else { return nil }
            return quantity
        case .liter:
            guard baseUnit == .milliliter else { return nil }
            return quantity / 1000.0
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

    /// Форматирует количество ингредиента рецепта (для ложек, тары и `шт` у весовых продуктов добавляет эквивалент,
    /// например `2 ст. л. (30 г)`, `1 бан. (160 г)` или `5 шт (750 г)`).
    public static func formatIngredientQuantity(
        quantity: Double,
        unit: MeasurementUnit,
        baseUnit: BaseUnit,
        gramsPerPiece: Double? = nil,
        gramsPerPackage: Double? = nil
    ) -> String {
        guard unit.isExact else {
            return unit.localizedShortTitle
        }
        if unit.isPackage {
            let pkgText = "\(formatNumber(quantity)) \(unit.localizedShortTitle)"
            if let baseQty = toBaseUnit(
                quantity: quantity,
                from: unit,
                expectedBaseUnit: baseUnit,
                gramsPerPiece: gramsPerPiece,
                gramsPerPackage: gramsPerPackage
            ) {
                return "\(pkgText) (\(formatBaseQuantity(baseQty, baseUnit: baseUnit)))"
            }
            return pkgText
        }
        if unit.isSpoon {
            let spoonText = "\(formatNumber(quantity)) \(unit.localizedShortTitle)"
            if let baseQty = toBaseUnit(
                quantity: quantity,
                from: unit,
                expectedBaseUnit: baseUnit,
                gramsPerPiece: gramsPerPiece,
                gramsPerPackage: gramsPerPackage
            ) {
                return "\(spoonText) (\(formatBaseQuantity(baseQty, baseUnit: baseUnit)))"
            }
            return spoonText
        }
        if unit == .piece && baseUnit == .gram {
            let pieceText = "\(formatNumber(quantity)) \(unit.localizedShortTitle)"
            if let baseQty = toBaseUnit(
                quantity: quantity,
                from: .piece,
                expectedBaseUnit: .gram,
                gramsPerPiece: gramsPerPiece,
                gramsPerPackage: gramsPerPackage
            ) {
                return "\(pieceText) (\(formatBaseQuantity(baseQty, baseUnit: .gram)))"
            }
            return pieceText
        }
        if (unit == .gram || unit == .kilogram) && baseUnit == .piece {
            let grams = unit == .kilogram ? quantity * 1000.0 : quantity
            return formatBaseQuantity(grams, baseUnit: .gram)
        }
        if let baseQty = toBaseUnit(
            quantity: quantity,
            from: unit,
            expectedBaseUnit: baseUnit,
            gramsPerPiece: gramsPerPiece,
            gramsPerPackage: gramsPerPackage
        ) {
            return formatBaseQuantity(baseQty, baseUnit: baseUnit)
        }
        return "\(formatNumber(quantity)) \(unit.localizedShortTitle)"
    }

    public static func formatNumber(_ value: Double) -> String {
        let rounded = (value * 100).rounded() / 100
        if rounded.truncatingRemainder(dividingBy: 1) == 0 {
            return String(Int(rounded))
        }
        var formatted = String(format: "%.2f", rounded)
        while formatted.hasSuffix("0") {
            formatted.removeLast()
        }
        if formatted.hasSuffix(".") {
            formatted.removeLast()
        }
        return formatted
    }
}
