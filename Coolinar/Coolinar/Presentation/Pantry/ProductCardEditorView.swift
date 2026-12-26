import SwiftUI

/// Единая карточка редактирования/добавления продукта в запасы
/// (используется и в `PantryView -> ProductDetailSheet`, и в `ProductPickerSheet`).
struct ProductCardEditorView: View {
    let product: Product
    let initialQuantityInBaseUnit: Double
    let initialPricePerBaseUnit: Double?
    let initialExpiresAt: Date?
    let primaryButtonTitle: String
    let showDeleteButton: Bool
    let onSave: (Double, MeasurementUnit, Double?, Date?) async -> Void
    let onDelete: (() async -> Void)?
    let onMarkSpoiled: (() async -> Void)?

    @State private var quantityValue: Double
    @State private var selectedUnit: MeasurementUnit
    @State private var standardUnitPriceText: String
    @State private var hasExpiration: Bool
    @State private var expirationDate: Date
    @State private var isShowingDeleteAlert = false

    init(
        product: Product,
        initialQuantityInBaseUnit: Double,
        initialPricePerBaseUnit: Double?,
        initialExpiresAt: Date?,
        primaryButtonTitle: String,
        showDeleteButton: Bool = false,
        onSave: @escaping (Double, MeasurementUnit, Double?, Date?) async -> Void,
        onDelete: (() async -> Void)? = nil,
        onMarkSpoiled: (() async -> Void)? = nil
    ) {
        self.product = product
        self.initialQuantityInBaseUnit = initialQuantityInBaseUnit
        self.initialPricePerBaseUnit = initialPricePerBaseUnit
        self.initialExpiresAt = initialExpiresAt
        self.primaryButtonTitle = primaryButtonTitle
        self.showDeleteButton = showDeleteButton
        self.onSave = onSave
        self.onDelete = onDelete
        self.onMarkSpoiled = onMarkSpoiled

        let displayUnit = Self.resolvedDisplayUnit(for: product)
        let convertedQty = UnitConverter.fromBaseUnit(
            quantity: initialQuantityInBaseUnit,
            baseUnit: product.baseUnit,
            to: displayUnit
        ) ?? initialQuantityInBaseUnit

        _quantityValue = State(initialValue: convertedQty)
        _selectedUnit = State(initialValue: displayUnit)

        if let pricePerBase = initialPricePerBaseUnit, pricePerBase > 0 {
            let standardFactor: Double = product.baseUnit == .piece ? 1 : 1000
            let priceForStandard = pricePerBase * standardFactor
            _standardUnitPriceText = State(initialValue: Self.formatDecimal(priceForStandard))
        } else {
            _standardUnitPriceText = State(initialValue: "")
        }

        _hasExpiration = State(initialValue: initialExpiresAt != nil)
        _expirationDate = State(
            initialValue: initialExpiresAt ?? (Calendar.current.date(byAdding: .day, value: 7, to: Date()) ?? Date())
        )
    }

    private static func availableUnits(for baseUnit: BaseUnit) -> [MeasurementUnit] {
        switch baseUnit {
        case .gram: return [.gram, .kilogram]
        case .milliliter: return [.milliliter, .liter]
        case .piece: return [.piece]
        }
    }

    private static func resolvedDisplayUnit(for product: Product) -> MeasurementUnit {
        let allowed = availableUnits(for: product.baseUnit)
        if allowed.contains(product.defaultDisplayUnit) {
            return product.defaultDisplayUnit
        }
        return allowed.first ?? .piece
    }

    private func syncStateFromInputs() {
        let displayUnit = Self.resolvedDisplayUnit(for: product)
        let convertedQty = UnitConverter.fromBaseUnit(
            quantity: initialQuantityInBaseUnit,
            baseUnit: product.baseUnit,
            to: displayUnit
        ) ?? initialQuantityInBaseUnit

        selectedUnit = displayUnit
        quantityValue = convertedQty

        if let pricePerBase = initialPricePerBaseUnit, pricePerBase > 0 {
            let standardFactor: Double = product.baseUnit == .piece ? 1 : 1000
            standardUnitPriceText = Self.formatDecimal(pricePerBase * standardFactor)
        } else {
            standardUnitPriceText = ""
        }

        hasExpiration = initialExpiresAt != nil
        expirationDate = initialExpiresAt ?? (Calendar.current.date(byAdding: .day, value: 7, to: Date()) ?? Date())
    }

    private static func formatDecimal(_ value: Double) -> String {
        let rounded = (value * 100).rounded() / 100
        if rounded.truncatingRemainder(dividingBy: 1) == 0 {
            return String(Int(rounded))
        }
        return String(format: "%.2f", rounded)
    }

    private var availableUnits: [MeasurementUnit] {
        Self.availableUnits(for: product.baseUnit)
    }

    private var priceUnitLabel: String {
        switch product.baseUnit {
        case .gram: return "1 кг"
        case .milliliter: return "1 л"
        case .piece: return "1 шт"
        }
    }

    private var stepAmount: Double {
        switch selectedUnit {
        case .gram, .milliliter: return 50
        case .kilogram, .liter: return 0.25
        case .piece: return 1
        default: return 1
        }
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                // Заголовок с большой парящей SVG-иконкой
                VStack(spacing: 12) {
                    ProductIconView(
                        iconName: product.iconName,
                        category: product.category,
                        size: 96
                    )

                    Text(product.name)
                        .font(.title2.weight(.semibold))
                        .multilineTextAlignment(.center)

                    Text(product.category.localizedTitle)
                        .font(.subheadline)
                        .foregroundStyle(CoolinarTheme.olive)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 4)
                        .background(CoolinarTheme.olive.opacity(0.12), in: Capsule())
                }
                .padding(.top, 8)

                // Блок количества (- / + и выбор единицы)
                VStack(spacing: 16) {
                    Text("Остаток дома")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)

                    HStack(spacing: 20) {
                        Button {
                            quantityValue = max(0, quantityValue - stepAmount)
                        } label: {
                            Image(systemName: "minus")
                                .font(.title3.weight(.semibold))
                                .frame(width: 48, height: 48)
                                .background(CoolinarTheme.olive.opacity(0.12), in: Circle())
                                .foregroundStyle(CoolinarTheme.olive)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("productCard.minusButton")

                        VStack(spacing: 2) {
                            TextField("0", value: $quantityValue, format: .number.precision(.fractionLength(0...2)))
                                .font(.system(size: 34, weight: .bold))
                                .multilineTextAlignment(.center)
                                .keyboardType(.decimalPad)
                                .frame(minWidth: 90)
                                .accessibilityIdentifier("productCard.quantityField")
                            Text(selectedUnit.localizedShortTitle)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .accessibilityIdentifier("productCard.unitLabel")
                        }

                        Button {
                            quantityValue += stepAmount
                        } label: {
                            Image(systemName: "plus")
                                .font(.title3.weight(.semibold))
                                .frame(width: 48, height: 48)
                                .background(CoolinarTheme.olive, in: Circle())
                                .foregroundStyle(.white)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("productCard.plusButton")
                    }

                    if availableUnits.count > 1 {
                        Picker("Единица", selection: $selectedUnit) {
                            ForEach(availableUnits, id: \.self) { unit in
                                Text(unit.localizedShortTitle).tag(unit)
                            }
                        }
                        .pickerStyle(.segmented)
                        .onChange(of: selectedUnit) { oldUnit, newUnit in
                            if let inBase = UnitConverter.toBaseUnit(quantity: quantityValue, from: oldUnit, expectedBaseUnit: product.baseUnit),
                               let converted = UnitConverter.fromBaseUnit(quantity: inBase, baseUnit: product.baseUnit, to: newUnit) {
                                quantityValue = converted
                            }
                        }
                    }
                }
                .coolinarCardStyle()

                // Блок срока годности
                VStack(alignment: .leading, spacing: 10) {
                    Toggle("Срок годности", isOn: $hasExpiration)
                        .font(.subheadline.weight(.medium))
                        .accessibilityIdentifier("productCard.expirationToggle")
                    if hasExpiration {
                        DatePicker("Годен до", selection: $expirationDate, displayedComponents: .date)
                    }
                }
                .coolinarCardStyle()

                // Блок цены за 1 кг / 1 л / 1 шт
                VStack(alignment: .leading, spacing: 8) {
                    Text("Цена за \(priceUnitLabel)")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)

                    HStack {
                        TextField("Не указана", text: $standardUnitPriceText)
                            .keyboardType(.decimalPad)
                            .font(.title3.weight(.medium))
                            .accessibilityIdentifier("productCard.priceField")
                        Text(CoolinarCurrency.currentSymbol)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                }
                .coolinarCardStyle()

                if product.hasNutrition {
                    NutritionSummaryCard(
                        title: product.baseUnit == .milliliter ? "КБЖУ на 100 мл" : "КБЖУ на 100 г",
                        macros: NutritionMacros(
                            calories: product.caloriesPer100 ?? 0,
                            protein: product.proteinPer100 ?? 0,
                            fat: product.fatPer100 ?? 0,
                            carbs: product.carbsPer100 ?? 0
                        ),
                        footerNote: product.baseUnit == .piece
                            ? product.gramsPerPiece.map { "Средний вес 1 шт ≈ \(Int($0.rounded())) г" }
                            : nil,
                        compact: true
                    )
                }

                // Кнопки действий
                VStack(spacing: 12) {
                    Button {
                        let pricePerStandard = Double(standardUnitPriceText.replacingOccurrences(of: ",", with: "."))
                        let pricePerBase: Double? = pricePerStandard.map { val in
                            product.baseUnit == .piece ? val : val / 1000.0
                        }
                        Task {
                            await onSave(quantityValue, selectedUnit, pricePerBase, hasExpiration ? expirationDate : nil)
                        }
                    } label: {
                        Text(primaryButtonTitle)
                            .font(.body.weight(.semibold))
                            .foregroundStyle(.white)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(CoolinarTheme.olive)
                    .accessibilityIdentifier("productCard.saveButton")

                    if showDeleteButton,
                       let onMarkSpoiled,
                       let expiresAt = initialExpiresAt,
                       Calendar.current.startOfDay(for: expiresAt) < Calendar.current.startOfDay(for: Date()) {
                        Button {
                            Task { await onMarkSpoiled() }
                        } label: {
                            Label("Срок истёк — списать как испорченное", systemImage: "exclamationmark.triangle.fill")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(CoolinarTheme.warmAmber, in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("productCard.spoiledBannerButton")
                    }

                    if showDeleteButton, let onDelete {
                        Button(role: .destructive) {
                            isShowingDeleteAlert = true
                        } label: {
                            Text("Убрать из запасов")
                                .font(.subheadline.weight(.medium))
                        }
                        .padding(.top, 4)
                        .accessibilityIdentifier("productCard.deleteButton")
                        .alert("Убрать «\(product.name)»?", isPresented: $isShowingDeleteAlert) {
                            Button("Убрать", role: .destructive) {
                                Task { await onDelete() }
                            }
                            if let onMarkSpoiled {
                                Button("Испортилось / выброшено", role: .destructive) {
                                    Task { await onMarkSpoiled() }
                                }
                            }
                            Button("Отмена", role: .cancel) {}
                        } message: {
                            Text("Если продукт испортился, его стоимость попадёт в потери бюджета.")
                        }
                    }
                }
            }
            .padding()
        }
        .background(CoolinarTheme.warmBackground)
        .onChange(of: product.id) { _, _ in
            syncStateFromInputs()
        }
    }
}
