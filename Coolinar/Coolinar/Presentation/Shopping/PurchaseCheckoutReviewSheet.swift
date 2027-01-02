import SwiftUI

struct PurchaseCheckoutReviewSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.coolinarAccent) private var sectionAccent

    let stores: [Store]
    let storePrices: [StoreProductPrice]
    let onConfirmCommit: ([CheckoutDraftItem], UUID?) async -> Void

    @State private var items: [CheckoutDraftItem]
    @State private var selectedStoreID: UUID?
    @State private var editingItem: CheckoutDraftItem?
    @State private var isCommitting = false

    init(
        initialItems: [CheckoutDraftItem],
        stores: [Store],
        storePrices: [StoreProductPrice],
        initialStoreID: UUID?,
        onConfirmCommit: @escaping ([CheckoutDraftItem], UUID?) async -> Void
    ) {
        self.stores = stores
        self.storePrices = storePrices
        self.onConfirmCommit = onConfirmCommit
        _items = State(initialValue: initialItems)
        _selectedStoreID = State(initialValue: initialStoreID)
    }

    private var catalogItems: [CheckoutDraftItem] {
        items.filter { $0.product != nil }
    }

    private var textOnlyItems: [CheckoutDraftItem] {
        items.filter { $0.product == nil }
    }

    private var totalPricedAmount: Double {
        catalogItems.reduce(0) { $0 + max(0, $1.totalPrice) }
    }

    private var pricedCount: Int {
        catalogItems.filter { $0.totalPrice > 0 }.count
    }

    private var missingPriceCount: Int {
        catalogItems.count - pricedCount
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    summaryCard

                    if !catalogItems.isEmpty {
                        VStack(alignment: .leading, spacing: 0) {
                            Text("Товары в запасы (\(catalogItems.count))")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                                .textCase(.uppercase)
                                .padding(.horizontal, 16)
                                .padding(.bottom, 8)

                            VStack(spacing: 0) {
                                ForEach(Array(catalogItems.enumerated()), id: \.element.id) { idx, item in
                                    catalogItemRow(item)
                                    if idx < catalogItems.count - 1 {
                                        Divider()
                                            .padding(.leading, 64)
                                    }
                                }
                            }
                            .background(CoolinarTheme.cardSurface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                        }
                    }

                    if !textOnlyItems.isEmpty {
                        VStack(alignment: .leading, spacing: 0) {
                            Text("Текстовые позиции (\(textOnlyItems.count))")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                                .textCase(.uppercase)
                                .padding(.horizontal, 16)
                                .padding(.bottom, 8)

                            VStack(spacing: 0) {
                                ForEach(Array(textOnlyItems.enumerated()), id: \.element.id) { idx, item in
                                    HStack(spacing: 12) {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(item.displayName)
                                                .font(.body)
                                                .foregroundStyle(.primary)
                                            Text("Уберётся из списка покупок")
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                        }
                                        Spacer()
                                    }
                                    .padding(.horizontal, 16)
                                    .padding(.vertical, 12)

                                    if idx < textOnlyItems.count - 1 {
                                        Divider()
                                            .padding(.leading, 16)
                                    }
                                }
                            }
                            .background(CoolinarTheme.cardSurface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
                        }
                    }
                }
                .padding()
                .padding(.bottom, 16)
            }
            .background(CoolinarTheme.warmBackground)
            .navigationTitle("Проверка покупки")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") {
                        dismiss()
                    }
                    .foregroundStyle(.primary)
                }
            }
            .safeAreaInset(edge: .bottom) {
                Button {
                    guard !isCommitting else { return }
                    isCommitting = true
                    Task {
                        await onConfirmCommit(items, selectedStoreID)
                        dismiss()
                    }
                } label: {
                    Text("Перенести в запасы (\(catalogItems.count))")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(sectionAccent.foreground)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(sectionAccent.accent, in: Capsule())
                        .shadow(color: Color.black.opacity(0.12), radius: 8, y: 4)
                }
                .buttonStyle(.plain)
                .disabled(isCommitting || items.isEmpty)
                .accessibilityIdentifier("checkout.confirmCommitButton")
                .padding(.horizontal)
                .padding(.top, 8)
                .padding(.bottom, 8)
                .background(
                    LinearGradient(
                        colors: [
                            CoolinarTheme.warmBackground.opacity(0),
                            CoolinarTheme.warmBackground.opacity(0.95),
                            CoolinarTheme.warmBackground
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .allowsHitTesting(false)
                )
            }
            .sheet(item: $editingItem) { target in
                CheckoutItemEditSheet(
                    item: target,
                    selectedStore: selectedStoreID.flatMap { id in stores.first(where: { $0.id == id }) },
                    storePrices: storePrices
                ) { updatedQtyInBase, updatedTotalPrice in
                    if let index = items.firstIndex(where: { $0.id == target.id }) {
                        items[index].quantityInBaseUnit = updatedQtyInBase
                        items[index].totalPrice = updatedTotalPrice
                    }
                }
                .id(target.id)
            }
        }
    }

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            if !stores.isEmpty {
                HStack {
                    CoolinarLabel("Магазин", icon: .store, size: CoolinarIconSize.control, spacing: 8)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Picker("Магазин", selection: $selectedStoreID) {
                        Text("Не указывать").tag(UUID?.none)
                        ForEach(stores.filter(\.isActive)) { store in
                            Text(store.name).tag(UUID?.some(store.id))
                        }
                    }
                    .tint(sectionAccent.accent)
                    .accessibilityIdentifier("checkout.storePicker")
                }

                Divider()
            }

            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Позиций: \(items.count)")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.primary)
                    if missingPriceCount > 0 && catalogItems.count > 0 {
                        Text("Без цены: \(missingPriceCount) шт")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Spacer()

                if totalPricedAmount > 0 {
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(StorePriceEngine.formatAmount(totalPricedAmount))
                            .font(.title3.weight(.bold).monospacedDigit())
                            .foregroundStyle(.primary)
                        Text(missingPriceCount > 0 ? "по \(pricedCount) с ценой" : "итого по чеку")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                } else {
                    Text("Сумма не указана")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .coolinarCardStyle()
    }

    private func catalogItemRow(_ item: CheckoutDraftItem) -> some View {
        guard let product = item.product else { return AnyView(EmptyView()) }

        return AnyView(
            HStack(spacing: 12) {
                ProductIconView(
                    iconName: product.iconName,
                    category: product.category,
                    size: 36
                )

                VStack(alignment: .leading, spacing: 3) {
                    Text(item.displayName)
                        .font(.body.weight(.medium))
                        .foregroundStyle(.primary)
                        .lineLimit(2)

                    HStack(spacing: 8) {
                        Text(UnitConverter.formatBaseQuantity(item.quantityInBaseUnit, baseUnit: product.baseUnit))
                            .font(.caption.weight(.medium))
                            .foregroundStyle(.secondary)

                        Text("·")
                            .font(.caption)
                            .foregroundStyle(.tertiary)

                        if item.totalPrice > 0 {
                            Text(StorePriceEngine.formatAmount(item.totalPrice))
                                .font(.caption.weight(.semibold).monospacedDigit())
                                .foregroundStyle(CoolinarTheme.positive)
                        } else {
                            Text("Цена не указана")
                                .font(.caption)
                                .foregroundStyle(.tertiary)
                        }
                    }
                }

                Spacer(minLength: 8)

                Button {
                    editingItem = item
                } label: {
                    CoolinarIconView(icon: .edit, size: CoolinarIconSize.control)
                        .foregroundStyle(sectionAccent.accent)
                        .frame(width: 34, height: 34)
                        .background(sectionAccent.soft, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Изменить \(item.displayName)")
                .accessibilityIdentifier("checkout.edit.\(item.displayName)")
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .contentShape(Rectangle())
            .onTapGesture {
                editingItem = item
            }
        )
    }
}

private struct CheckoutItemEditSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.coolinarAccent) private var sectionAccent

    let item: CheckoutDraftItem
    let selectedStore: Store?
    let storePrices: [StoreProductPrice]
    let onSave: (Double, Double) -> Void

    @State private var quantityValue: Double
    @State private var selectedUnit: MeasurementUnit
    @State private var totalPriceText: String
    @FocusState private var isPriceFocused: Bool

    init(
        item: CheckoutDraftItem,
        selectedStore: Store?,
        storePrices: [StoreProductPrice],
        onSave: @escaping (Double, Double) -> Void
    ) {
        self.item = item
        self.selectedStore = selectedStore
        self.storePrices = storePrices
        self.onSave = onSave

        let product = item.product
        let displayUnit = product?.defaultDisplayUnit ?? .piece
        let converted: Double
        if let product {
            converted = UnitConverter.fromBaseUnit(
                quantity: item.quantityInBaseUnit,
                baseUnit: product.baseUnit,
                to: displayUnit,
                gramsPerPiece: product.gramsPerPiece,
                gramsPerPackage: product.gramsPerPackage
            ) ?? item.quantityInBaseUnit
        } else {
            converted = item.quantityInBaseUnit
        }

        _quantityValue = State(initialValue: converted)
        _selectedUnit = State(initialValue: displayUnit)
        if item.totalPrice > 0 {
            _totalPriceText = State(initialValue: Self.formatEditableAmount(item.totalPrice))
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

    private var product: Product? {
        item.product
    }

    private var availableUnits: [MeasurementUnit] {
        guard let product else { return [.piece] }
        switch product.baseUnit {
        case .gram:
            if let pkg = product.packageUnit, (product.gramsPerPackage ?? 0) > 0 {
                return [pkg, .gram, .kilogram]
            }
            return [.gram, .kilogram]
        case .milliliter:
            return [.milliliter, .liter]
        case .piece:
            return [.piece]
        }
    }

    private var stepAmount: Double {
        switch selectedUnit {
        case .gram, .milliliter: return 50
        case .kilogram, .liter: return 0.25
        case .can, .pack, .bunch: return 0.5
        case .piece: return 1
        default: return 1
        }
    }

    private var quantityInBaseUnit: Double {
        guard let product else { return quantityValue }
        return UnitConverter.toBaseUnit(
            quantity: quantityValue,
            from: selectedUnit,
            expectedBaseUnit: product.baseUnit,
            gramsPerPiece: product.gramsPerPiece,
            gramsPerPackage: product.gramsPerPackage
        ) ?? item.quantityInBaseUnit
    }

    private var parsedTotalPrice: Double {
        Double(totalPriceText.replacingOccurrences(of: ",", with: ".")) ?? 0
    }

    private var calculatedUnitPrice: Double? {
        guard parsedTotalPrice > 0, quantityInBaseUnit > 0 else { return nil }
        return parsedTotalPrice / quantityInBaseUnit
    }

    private var storePriceUpdateHint: String? {
        guard let product,
              let store = selectedStore,
              let newUnitPrice = calculatedUnitPrice else {
            return nil
        }
        let existing = StorePriceEngine.resolveExactStoreUnitPrice(
            productID: product.id,
            variantID: item.variant?.id,
            storeID: store.id,
            storePrices: storePrices
        )
        if let existing {
            guard abs(existing - newUnitPrice) > 0.00001 else { return nil }
            let oldText = StorePriceEngine.formatStandardValue(existing, baseUnit: product.baseUnit)
            let newText = StorePriceEngine.formatStandardPrice(newUnitPrice, baseUnit: product.baseUnit)
            return "Обновит цену в «\(store.name)»: \(oldText) → \(newText)"
        }
        return "Сохранит цену для «\(store.name)»"
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                VStack(spacing: 14) {
                    Text("Количество")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)

                    HStack(spacing: 20) {
                        Button {
                            quantityValue = max(0, ((quantityValue - stepAmount) * 100).rounded() / 100)
                        } label: {
                            CoolinarIconView(icon: .minus, size: CoolinarIconSize.control)
                                .frame(width: 44, height: 44)
                                .background(CoolinarTheme.neutralSoft, in: Circle())
                                .foregroundStyle(.primary)
                        }
                        .buttonStyle(.plain)

                        VStack(spacing: 2) {
                            TextField("0", value: $quantityValue, format: .number.precision(.fractionLength(0...2)))
                                .font(.system(size: 32, weight: .bold, design: .rounded).monospacedDigit())
                                .multilineTextAlignment(.center)
                                .keyboardType(.decimalPad)
                                .frame(minWidth: 88)
                            Text(selectedUnit.localizedShortTitle)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }

                        Button {
                            quantityValue = ((quantityValue + stepAmount) * 100).rounded() / 100
                        } label: {
                            CoolinarIconView(icon: .plus, size: CoolinarIconSize.control)
                                .frame(width: 44, height: 44)
                                .background(sectionAccent.accent, in: Circle())
                                .foregroundStyle(sectionAccent.foreground)
                        }
                        .buttonStyle(.plain)
                    }

                    if availableUnits.count > 1, let product {
                        Picker("Единица", selection: $selectedUnit) {
                            ForEach(availableUnits, id: \.self) { unit in
                                Text(unit.localizedShortTitle).tag(unit)
                            }
                        }
                        .pickerStyle(.segmented)
                        .onChange(of: selectedUnit) { oldUnit, newUnit in
                            if let inBase = UnitConverter.toBaseUnit(
                                quantity: quantityValue,
                                from: oldUnit,
                                expectedBaseUnit: product.baseUnit,
                                gramsPerPiece: product.gramsPerPiece,
                                gramsPerPackage: product.gramsPerPackage
                            ),
                               let converted = UnitConverter.fromBaseUnit(
                                quantity: inBase,
                                baseUnit: product.baseUnit,
                                to: newUnit,
                                gramsPerPiece: product.gramsPerPiece,
                                gramsPerPackage: product.gramsPerPackage
                               ) {
                                quantityValue = (converted * 100).rounded() / 100
                            }
                        }
                    }
                }
                .coolinarCardStyle()

                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Сумма за всё")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.secondary)
                        Spacer()
                        if let product, let perBase = calculatedUnitPrice {
                            Text("~\(StorePriceEngine.formatStandardPrice(perBase, baseUnit: product.baseUnit))")
                                .font(.caption.weight(.medium).monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                    }

                    HStack {
                        TextField("0", text: $totalPriceText)
                            .font(.title2.weight(.bold).monospacedDigit())
                            .keyboardType(.decimalPad)
                            .focused($isPriceFocused)
                            .accessibilityIdentifier("purchase.priceField")
                        Text(CoolinarCurrency.currentSymbol)
                            .font(.headline)
                            .foregroundStyle(.secondary)
                    }

                    if let hint = storePriceUpdateHint {
                        Text(hint)
                            .font(.caption)
                            .foregroundStyle(sectionAccent.accent)
                    }
                }
                .coolinarCardStyle()

                Spacer(minLength: 0)

                Button {
                    onSave(max(0.01, quantityInBaseUnit), max(0, parsedTotalPrice))
                    dismiss()
                } label: {
                    Text("Готово")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(sectionAccent.foreground)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(sectionAccent.accent, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("purchase.confirmButton")
            }
            .padding()
            .background(CoolinarTheme.warmBackground)
            .navigationTitle(item.displayName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") {
                        dismiss()
                    }
                    .foregroundStyle(.primary)
                }

                if isPriceFocused {
                    ToolbarItemGroup(placement: .keyboard) {
                        Spacer()
                        Button("Готово") {
                            isPriceFocused = false
                            CoolinarKeyboard.dismiss()
                        }
                        .fontWeight(.semibold)
                    }
                }
            }
        }
        .presentationDetents([.medium])
    }
}
