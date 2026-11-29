import SwiftUI

struct ProductPickerSheet: View {
    @Environment(\.dismiss) private var dismiss

    let products: [Product]
    let onCreateCustomProduct: (String, ProductCategory, BaseUnit) async -> Product?
    let onSelect: (Product, Double, MeasurementUnit, Double?, Date?) async -> Void

    @State private var searchText = ""
    @State private var selectedCategory: ProductCategory?
    @State private var selectedProduct: Product?

    @State private var quantityText = "1"
    @State private var selectedUnit: MeasurementUnit = .kilogram
    @State private var totalPriceText = ""
    @State private var hasExpiration = false
    @State private var expirationDate = Calendar.current.date(byAdding: .day, value: 7, to: Date()) ?? Date()

    @State private var isCreatingCustom = false
    @State private var customName = ""
    @State private var customCategory: ProductCategory = .other
    @State private var customBaseUnit: BaseUnit = .gram

    private var filteredProducts: [Product] {
        products.filter { product in
            let matchesCat = selectedCategory == nil || product.category == selectedCategory
            let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
            let matchesSearch = query.isEmpty || product.name.localizedCaseInsensitiveContains(query)
            return matchesCat && matchesSearch
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if let product = selectedProduct {
                    quantityEntryForm(for: product)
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
                    ToolbarItem(placement: .primaryAction) {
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
        if let selectedProduct { return selectedProduct.name }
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
                        selectedUnit = product.defaultDisplayUnit
                        quantityText = product.defaultDisplayUnit == .gram || product.defaultDisplayUnit == .milliliter ? "500" : "1"
                        totalPriceText = ""
                        hasExpiration = false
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

    private func quantityEntryForm(for product: Product) -> some View {
        Form {
            Section("Количество") {
                HStack {
                    TextField("Количество", text: $quantityText)
                        .keyboardType(.decimalPad)
                    Picker("Единица", selection: $selectedUnit) {
                        ForEach(availableUnits(for: product.baseUnit), id: \.self) { unit in
                            Text(unit.localizedShortTitle).tag(unit)
                        }
                    }
                    .pickerStyle(.segmented)
                    .frame(maxWidth: 160)
                }
            }

            Section {
                HStack {
                    TextField("Сумма за это количество, ₽", text: $totalPriceText)
                        .keyboardType(.decimalPad)
                    Text("₽")
                        .foregroundStyle(.secondary)
                }
            } header: {
                Text("Стоимость (необязательно)")
            } footer: {
                Text("Цена сохранится для расчёта себестоимости блюд.")
            }

            Section("Срок годности") {
                Toggle("Указать срок годности", isOn: $hasExpiration)
                if hasExpiration {
                    DatePicker("Годен до", selection: $expirationDate, displayedComponents: .date)
                }
            }

            Section {
                Button {
                    let qty = Double(quantityText.replacingOccurrences(of: ",", with: ".")) ?? 0
                    let price = Double(totalPriceText.replacingOccurrences(of: ",", with: "."))
                    guard qty > 0 else { return }
                    Task {
                        await onSelect(product, qty, selectedUnit, price, hasExpiration ? expirationDate : nil)
                        dismiss()
                    }
                } label: {
                    Text("Добавить в холодильник")
                        .frame(maxWidth: .infinity)
                        .fontWeight(.semibold)
                        .foregroundStyle(.white)
                }
                .buttonStyle(.borderedProminent)
                .tint(CoolinarTheme.olive)
            }
        }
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
            }

            Section {
                Button {
                    Task {
                        if let created = await onCreateCustomProduct(customName, customCategory, customBaseUnit) {
                            selectedUnit = created.defaultDisplayUnit
                            quantityText = "1"
                            totalPriceText = ""
                            hasExpiration = false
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

    private func availableUnits(for baseUnit: BaseUnit) -> [MeasurementUnit] {
        switch baseUnit {
        case .gram: return [.gram, .kilogram]
        case .milliliter: return [.milliliter, .liter]
        case .piece: return [.piece]
        }
    }
}
