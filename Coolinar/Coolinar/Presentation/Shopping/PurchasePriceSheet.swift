import SwiftUI

struct PurchasePriceSheet: View {
    @Environment(\.dismiss) private var dismiss

    let requirement: ShoppingRequirement
    let existingPending: PendingPurchase?
    let onConfirm: (Double, Double) -> Void

    @State private var quantityValue: Double
    @State private var selectedUnit: MeasurementUnit
    @State private var totalPriceText: String
    @FocusState private var isPriceFocused: Bool

    init(
        requirement: ShoppingRequirement,
        existingPending: PendingPurchase?,
        onConfirm: @escaping (Double, Double) -> Void
    ) {
        self.requirement = requirement
        self.existingPending = existingPending
        self.onConfirm = onConfirm

        let baseQty = existingPending?.quantityInBaseUnit ?? requirement.deficitInBaseUnit
        let displayUnit = requirement.product.defaultDisplayUnit
        let converted = UnitConverter.fromBaseUnit(
            quantity: baseQty,
            baseUnit: requirement.product.baseUnit,
            to: displayUnit,
            gramsPerPiece: requirement.product.gramsPerPiece,
            gramsPerPackage: requirement.product.gramsPerPackage
        ) ?? baseQty

        _quantityValue = State(initialValue: converted)
        _selectedUnit = State(initialValue: displayUnit)

        if let price = existingPending?.totalPrice, price > 0 {
            _totalPriceText = State(initialValue: Self.formatEditableAmount(price))
        } else if let est = requirement.estimatedTotalPrice, est > 0 {
            _totalPriceText = State(initialValue: Self.formatEditableAmount(est))
        } else {
            _totalPriceText = State(initialValue: "")
        }
    }

    private static func formatEditableAmount(_ value: Double) -> String {
        let rounded = (value * 100).rounded() / 100
        if rounded.truncatingRemainder(dividingBy: 1) == 0 {
            return String(Int(rounded))
        }
        return String(format: "%.2f", rounded)
    }

    private var availableUnits: [MeasurementUnit] {
        switch requirement.product.baseUnit {
        case .gram:
            if let pkg = requirement.product.packageUnit, (requirement.product.gramsPerPackage ?? 0) > 0 {
                return [pkg, .gram, .kilogram]
            }
            return [.gram, .kilogram]
        case .milliliter:
            return [.milliliter, .liter]
        case .piece:
            return [.piece]
        }
    }

    private var quantityInBaseUnit: Double {
        UnitConverter.toBaseUnit(
            quantity: quantityValue,
            from: selectedUnit,
            expectedBaseUnit: requirement.product.baseUnit,
            gramsPerPiece: requirement.product.gramsPerPiece,
            gramsPerPackage: requirement.product.gramsPerPackage
        ) ?? requirement.deficitInBaseUnit
    }

    private var parsedTotalPrice: Double {
        Double(totalPriceText.replacingOccurrences(of: ",", with: ".")) ?? 0
    }

    private var calculatedUnitPriceText: String? {
        guard parsedTotalPrice > 0, quantityInBaseUnit > 0 else { return nil }
        let perBase = parsedTotalPrice / quantityInBaseUnit
        let code = CoolinarCurrency.currentSymbol
        switch requirement.product.baseUnit {
        case .gram: return "~\(Int((perBase * 1000).rounded())) \(code)/кг"
        case .milliliter: return "~\(Int((perBase * 1000).rounded())) \(code)/л"
        case .piece: return "~\(Int(perBase.rounded())) \(code)/шт"
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    VStack(spacing: 8) {
                        ProductIconView(
                            iconName: requirement.product.iconName,
                            category: requirement.product.category,
                            size: 72
                        )
                        Text(requirement.displayName)
                            .font(.title3.weight(.semibold))
                    }
                    .padding(.top, 4)

                    VStack(spacing: 12) {
                        Text("Купленное количество")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.secondary)

                        HStack(spacing: 12) {
                            TextField("0", value: $quantityValue, format: .number.precision(.fractionLength(0...2)))
                                .font(.title.weight(.bold))
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.center)
                                .frame(maxWidth: 120)

                            if availableUnits.count > 1 {
                                Picker("Единица", selection: $selectedUnit) {
                                    ForEach(availableUnits, id: \.self) { unit in
                                        Text(unit.localizedShortTitle).tag(unit)
                                    }
                                }
                                .pickerStyle(.segmented)
                                .frame(maxWidth: 140)
                                .onChange(of: selectedUnit) { oldUnit, newUnit in
                                    if let base = UnitConverter.toBaseUnit(
                                        quantity: quantityValue,
                                        from: oldUnit,
                                        expectedBaseUnit: requirement.product.baseUnit,
                                        gramsPerPiece: requirement.product.gramsPerPiece,
                                        gramsPerPackage: requirement.product.gramsPerPackage
                                    ),
                                       let converted = UnitConverter.fromBaseUnit(
                                        quantity: base,
                                        baseUnit: requirement.product.baseUnit,
                                        to: newUnit,
                                        gramsPerPiece: requirement.product.gramsPerPiece,
                                        gramsPerPackage: requirement.product.gramsPerPackage
                                       ) {
                                        quantityValue = (converted * 100).rounded() / 100
                                    }
                                }
                            } else {
                                Text(selectedUnit.localizedShortTitle)
                                    .font(.title3)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .coolinarCardStyle()

                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Сумма по чеку")
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(.secondary)
                            Spacer()
                            if let unitText = calculatedUnitPriceText {
                                Text(unitText)
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(.secondary)
                            }
                        }

                        HStack {
                            TextField("0", text: $totalPriceText)
                                .keyboardType(.decimalPad)
                                .font(.title2.weight(.semibold))
                                .focused($isPriceFocused)
                                .accessibilityIdentifier("purchase.priceField")
                            Text(CoolinarCurrency.currentSymbol)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.secondary)
                        }
                    }
                    .coolinarCardStyle()

                    Button {
                        onConfirm(quantityInBaseUnit, parsedTotalPrice)
                        dismiss()
                    } label: {
                        Text("Отметить купленным")
                            .font(.body.weight(.semibold))
                            .foregroundStyle(CoolinarTheme.accentForeground)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(CoolinarTheme.accent)
                    .accessibilityIdentifier("purchase.confirmButton")
                }
                .padding()
            }
            .scrollDismissesKeyboard(.interactively)
            .background(CoolinarTheme.warmBackground)
            .navigationTitle("Покупка")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Готово") {
                        isPriceFocused = false
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
