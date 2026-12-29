import SwiftUI

struct ProductPickerSheet: View {
    private enum CustomField: Hashable {
        case name, gramsPerPiece, price, calories, protein, fat, carbs
    }

    @Environment(\.dismiss) private var dismiss

    let products: [Product]
    let variantsByProductID: [UUID: [ProductVariant]]
    let stores: [Store]
    let storePrices: [StoreProductPrice]
    let preferredStoreID: UUID?
    let onCreateCustomProduct: (String, ProductCategory, BaseUnit, Double?, Double?, Double?, Double?, Double?) async -> Product?
    let onCreateVariant: (Product, String, String?, Double?, Double?, Double?, Double?) async -> ProductVariant?
    let onToggleDefaultVariant: (ProductVariant) async -> Void
    let onDeleteVariant: (ProductVariant) async -> Void
    let onSelect: (Product, UUID?, Double, MeasurementUnit, Double?, UUID?, Date?) async -> Void

    @State private var searchText = ""
    @State private var selectedCategory: ProductCategory?
    @State private var selectedProduct: Product?
    @State private var selectedInitialPricePerBaseUnit: Double?

    @State private var isCreatingCustom = false
    @State private var customName = ""
    @State private var customCategory: ProductCategory = .other
    @State private var customBaseUnit: BaseUnit = .gram
    @State private var customPriceText = ""
    @State private var customCaloriesText = ""
    @State private var customProteinText = ""
    @State private var customFatText = ""
    @State private var customCarbsText = ""
    @State private var customGramsPerPieceText = ""
    @FocusState private var focusedCustomField: CustomField?

    private var filteredProducts: [Product] {
        products.filter { product in
            let matchesCat = selectedCategory == nil || product.category == selectedCategory
            let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
            let matchesSearch = query.isEmpty ||
                product.name.matchesCoolinarSearch(query) ||
                (product.nameEn?.matchesCoolinarSearch(query) == true)
            return matchesCat && matchesSearch
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if let product = selectedProduct {
                    ProductCardEditorView(
                        product: product,
                        variants: variantsByProductID[product.id] ?? [],
                        stores: stores,
                        storePrices: storePrices,
                        preferredStoreID: preferredStoreID,
                        initialVariantID: nil,
                        initialQuantityInBaseUnit: {
                            if let gppkg = product.gramsPerPackage, gppkg > 0, product.packageUnit != nil {
                                return gppkg
                            }
                            return product.baseUnit == .piece ? 1 : 500
                        }(),
                        initialPricePerBaseUnit: selectedInitialPricePerBaseUnit,
                        initialExpiresAt: nil,
                        primaryButtonTitle: "Добавить в холодильник",
                        showDeleteButton: false,
                        onSave: { variantID, qty, unit, pricePerBase, priceStoreID, expiresAt in
                            await onSelect(product, variantID, qty, unit, pricePerBase, priceStoreID, expiresAt)
                            dismiss()
                        },
                        onCreateVariant: { name, brand, kcal, p, f, c in
                            await onCreateVariant(product, name, brand, kcal, p, f, c)
                        },
                        onToggleDefaultVariant: onToggleDefaultVariant,
                        onDeleteVariant: onDeleteVariant
                    )
                    .id(product.id)
                } else if isCreatingCustom {
                    customProductForm
                } else {
                    catalogList
                }
            }
            .navigationTitle(navigationTitle)
            .navigationBarTitleDisplayMode(.inline)
            .scrollDismissesKeyboard(.interactively)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(selectedProduct != nil || isCreatingCustom ? "Назад" : "Закрыть") {
                        if selectedProduct != nil {
                            selectedProduct = nil
                            selectedInitialPricePerBaseUnit = nil
                        } else if isCreatingCustom {
                            isCreatingCustom = false
                        } else {
                            dismiss()
                        }
                    }
                    .foregroundStyle(.primary)
                }

                if selectedProduct == nil && !isCreatingCustom {
                    DefaultToolbarItem(kind: .search, placement: .bottomBar)
                    ToolbarSpacer(.flexible, placement: .bottomBar)
                    ToolbarItem(placement: .bottomBar) {
                        Button {
                            customName = searchText
                            isCreatingCustom = true
                        } label: {
                            CoolinarIconView(icon: .plus, size: 18)
                        }
                        .accessibilityLabel("Создать свой продукт")
                    }
                }
            }
        }
    }

    private var navigationTitle: String {
        if selectedProduct != nil { return "" }
        if isCreatingCustom { return "Новый продукт" }
        return "Добавить в запасы"
    }

    private var catalogList: some View {
        List {
            Section {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        categoryChip(title: "Все", category: nil)
                        ForEach(ProductCategory.allCases, id: \.self) { category in
                            categoryChip(title: category.localizedTitle, category: category)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 4)
                }
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
            }
            .listSectionMargins(.horizontal, 0)
            .listSectionSeparator(.hidden)

            Section {
                ForEach(filteredProducts) { product in
                    Button {
                        selectedInitialPricePerBaseUnit = nil
                        selectedProduct = product
                    } label: {
                        HStack(spacing: 12) {
                            ProductIconView(iconName: product.iconName, category: product.category, size: 34)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(product.name)
                                    .font(.body)
                                    .foregroundStyle(.primary)
                                Text(product.category.localizedTitle)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text(product.baseUnit.localizedShortTitle)
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(.secondary)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("picker.product.\(product.name)")
                }
            }
        }
        .listStyle(.insetGrouped)
        .listSectionSpacing(8)
        .contentMargins(.top, 4, for: .scrollContent)
        .searchable(text: $searchText, prompt: "Поиск по каталогу")
    }

    private func categoryChip(title: String, category: ProductCategory?) -> some View {
        let isSelected = selectedCategory == category
        return Button {
            selectedCategory = category
        } label: {
            Text(title)
                .font(.subheadline.weight(isSelected ? .semibold : .regular))
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(
                    isSelected ? CoolinarTheme.accent : Color(uiColor: .secondarySystemGroupedBackground),
                    in: Capsule()
                )
                .foregroundStyle(isSelected ? CoolinarTheme.accentForeground : .primary)
        }
        .buttonStyle(.plain)
    }

    private var customProductForm: some View {
        let standardUnitLabel = StorePriceEngine.standardUnitLabel(for: customBaseUnit)
        return Form {
            Section("Название и категория") {
                TextField("Например: Авокадо", text: $customName)
                    .focused($focusedCustomField, equals: .name)
                Picker("Категория", selection: $customCategory) {
                    ForEach(ProductCategory.allCases, id: \.self) { cat in
                        Text(cat.localizedTitle).tag(cat)
                    }
                }
            }

            Section("В чём измеряется") {
                Picker("Базовая единица", selection: $customBaseUnit) {
                    ForEach(BaseUnit.allCases, id: \.self) { unit in
                        Text(unit.localizedShortTitle).tag(unit)
                    }
                }
                .pickerStyle(.segmented)

                if customBaseUnit == .piece {
                    HStack {
                        Text("Средний вес 1 шт")
                        TextField("г", text: $customGramsPerPieceText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .focused($focusedCustomField, equals: .gramsPerPiece)
                            .frame(maxWidth: .infinity, alignment: .trailing)
                        Text("г")
                            .foregroundStyle(.secondary)
                    }
                    .contentShape(Rectangle())
                    .onTapGesture {
                        focusedCustomField = .gramsPerPiece
                    }
                }

                HStack {
                    Text("Цена за 1 \(standardUnitLabel)")
                    TextField("Необязательно", text: $customPriceText)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .focused($focusedCustomField, equals: .price)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                    Text(CoolinarCurrency.currentSymbol)
                        .foregroundStyle(.secondary)
                }
                .contentShape(Rectangle())
                .onTapGesture {
                    focusedCustomField = .price
                }
            }

            Section("КБЖУ на 100 \(customBaseUnit == .milliliter ? "мл" : "г") (необязательно)") {
                customMacroRow(title: "Калории", placeholder: "ккал", text: $customCaloriesText, field: .calories)
                customMacroRow(title: "Белки", placeholder: "г", text: $customProteinText, field: .protein, labelColor: CoolinarTheme.macroProtein)
                customMacroRow(title: "Жиры", placeholder: "г", text: $customFatText, field: .fat, labelColor: CoolinarTheme.macroFat)
                customMacroRow(title: "Углеводы", placeholder: "г", text: $customCarbsText, field: .carbs, labelColor: CoolinarTheme.macroCarbs)
            }

            Section {
                Button {
                    Task {
                        if let created = await onCreateCustomProduct(
                            customName,
                            customCategory,
                            customBaseUnit,
                            Self.parseOptionalDouble(customCaloriesText),
                            Self.parseOptionalDouble(customProteinText),
                            Self.parseOptionalDouble(customFatText),
                            Self.parseOptionalDouble(customCarbsText),
                            customBaseUnit == .piece ? Self.parseOptionalDouble(customGramsPerPieceText) : nil
                        ) {
                            let parsedStandardPrice = Self.parseOptionalDouble(customPriceText)
                            selectedInitialPricePerBaseUnit = parsedStandardPrice.map {
                                created.baseUnit == .piece ? $0 : $0 / 1000.0
                            }
                            isCreatingCustom = false
                            selectedProduct = created
                        }
                    }
                } label: {
                    Text("Создать и выбрать")
                        .frame(maxWidth: .infinity)
                        .fontWeight(.semibold)
                        .foregroundStyle(CoolinarTheme.accentForeground)
                }
                .disabled(customName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .buttonStyle(.borderedProminent)
                .tint(CoolinarTheme.accent)
            }
        }
        .coolinarKeyboardDismissable()
    }

    private func customMacroRow(title: String, placeholder: String, text: Binding<String>, field: CustomField, labelColor: Color = .primary) -> some View {
        HStack {
            Text(title)
                .foregroundStyle(labelColor)
            TextField(placeholder, text: text)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .focused($focusedCustomField, equals: field)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .contentShape(Rectangle())
        .onTapGesture {
            focusedCustomField = field
        }
    }

    private static func parseOptionalDouble(_ raw: String) -> Double? {
        let normalized = raw.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ",", with: ".")
        guard !normalized.isEmpty, let value = Double(normalized), value >= 0 else { return nil }
        return value
    }
}
