import SwiftUI

struct ProductPickerSheet: View {
    @Environment(\.dismiss) private var dismiss

    let products: [Product]
    let variantsByProductID: [UUID: [ProductVariant]]
    let stores: [Store]
    let storePrices: [StoreProductPrice]
    let preferredStoreID: UUID?
    let onCreateCustomProduct: (String, ProductCategory, BaseUnit, Double?, Double?, Double?, Double?, Double?) async -> Product?
    let onCreateVariant: (Product, String, String?, Double?, Double?, Double?, Double?) async -> ProductVariant?
    let onToggleDefaultVariant: (ProductVariant) async -> Void
    let onSelect: (Product, UUID?, Double, MeasurementUnit, Double?, Date?) async -> Void

    @State private var searchText = ""
    @State private var selectedCategory: ProductCategory?
    @State private var selectedProduct: Product?

    @State private var isCreatingCustom = false
    @State private var customName = ""
    @State private var customCategory: ProductCategory = .other
    @State private var customBaseUnit: BaseUnit = .gram
    @State private var customCaloriesText = ""
    @State private var customProteinText = ""
    @State private var customFatText = ""
    @State private var customCarbsText = ""
    @State private var customGramsPerPieceText = ""

    private var filteredProducts: [Product] {
        products.filter { product in
            let matchesCat = selectedCategory == nil || product.category == selectedCategory
            let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
            let matchesSearch = query.isEmpty ||
                product.name.localizedCaseInsensitiveContains(query) ||
                (product.nameEn?.localizedCaseInsensitiveContains(query) == true)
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
                        initialQuantityInBaseUnit: product.baseUnit == .piece ? 1 : 500,
                        initialPricePerBaseUnit: nil,
                        initialExpiresAt: nil,
                        primaryButtonTitle: "Добавить в холодильник",
                        showDeleteButton: false,
                        onSave: { variantID, qty, unit, pricePerBase, expiresAt in
                            await onSelect(product, variantID, qty, unit, pricePerBase, expiresAt)
                            dismiss()
                        },
                        onCreateVariant: { name, brand, kcal, p, f, c in
                            await onCreateVariant(product, name, brand, kcal, p, f, c)
                        },
                        onToggleDefaultVariant: onToggleDefaultVariant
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
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(selectedProduct != nil || isCreatingCustom ? "Назад" : "Закрыть") {
                        if selectedProduct != nil {
                            selectedProduct = nil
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
                            Image(systemName: "plus")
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
            }

            Section {
                ForEach(filteredProducts) { product in
                    Button {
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
                    isSelected ? CoolinarTheme.olive : Color(uiColor: .secondarySystemGroupedBackground),
                    in: Capsule()
                )
                .foregroundStyle(isSelected ? .white : .primary)
        }
        .buttonStyle(.plain)
    }

    private var customProductForm: some View {
        Form {
            Section("Название и категория") {
                TextField("Например: Авокадо", text: $customName)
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
                        Spacer()
                        TextField("г", text: $customGramsPerPieceText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 90)
                        Text("г")
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Section("КБЖУ на 100 \(customBaseUnit == .milliliter ? "мл" : "г") (необязательно)") {
                HStack {
                    Text("Калории")
                    Spacer()
                    TextField("ккал", text: $customCaloriesText)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .frame(width: 90)
                }
                HStack {
                    Text("Белки")
                    Spacer()
                    TextField("г", text: $customProteinText)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .frame(width: 90)
                }
                HStack {
                    Text("Жиры")
                    Spacer()
                    TextField("г", text: $customFatText)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .frame(width: 90)
                }
                HStack {
                    Text("Углеводы")
                    Spacer()
                    TextField("г", text: $customCarbsText)
                        .keyboardType(.decimalPad)
                        .multilineTextAlignment(.trailing)
                        .frame(width: 90)
                }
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
                            isCreatingCustom = false
                            selectedProduct = created
                        }
                    }
                } label: {
                    Text("Создать и выбрать")
                        .frame(maxWidth: .infinity)
                        .fontWeight(.semibold)
                        .foregroundStyle(.white)
                }
                .disabled(customName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .buttonStyle(.borderedProminent)
                .tint(CoolinarTheme.olive)
            }
        }
    }

    private static func parseOptionalDouble(_ raw: String) -> Double? {
        let normalized = raw.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ",", with: ".")
        guard !normalized.isEmpty, let value = Double(normalized), value >= 0 else { return nil }
        return value
    }
}
