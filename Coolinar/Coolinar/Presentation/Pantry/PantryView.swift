import SwiftUI

struct PantryView: View {
    @State private var viewModel: PantryViewModel
    @State private var isShowingPicker = false
    @State private var selectedItem: FridgeProductDisplayItem?

    init(dependencies: AppDependencies) {
        _viewModel = State(initialValue: PantryViewModel(dependencies: dependencies))
    }

    var body: some View {
        VStack(spacing: 0) {
            Picker("Раздел запасов", selection: $viewModel.selectedSegment) {
                ForEach(PantrySegment.allCases) { segment in
                    Text(segment.rawValue).tag(segment)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal)
            .padding(.vertical, 8)

            Group {
                switch viewModel.selectedSegment {
                case .preparedDishes:
                    preparedDishesContent
                case .products:
                    productsContent
                }
            }
        }
        .background(CoolinarTheme.warmBackground)
        .navigationTitle("Запасы")
        .toolbar {
            if viewModel.selectedSegment == .products {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        isShowingPicker = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
        }
        .searchable(
            text: $viewModel.searchText,
            prompt: viewModel.selectedSegment == .products ? "Поиск продукта..." : "Поиск готовых блюд..."
        )
        .task {
            await viewModel.load()
        }
        .sheet(isPresented: $isShowingPicker) {
            ProductPickerSheet(
                products: viewModel.allProducts,
                onCreateCustomProduct: { name, category, baseUnit in
                    await viewModel.createCustomProduct(name: name, category: category, baseUnit: baseUnit)
                },
                onSelect: { product, quantity, unit, totalPrice in
                    await viewModel.upsertFridgeItem(
                        product: product,
                        quantity: quantity,
                        unit: unit,
                        totalPrice: totalPrice
                    )
                }
            )
        }
        .sheet(item: $selectedItem) { item in
            ProductDetailSheet(
                item: item,
                onSave: { newQty, unit, unitPrice in
                    await viewModel.setExactQuantity(
                        for: item,
                        newQuantity: newQty,
                        unit: unit,
                        unitPricePerDisplayUnit: unitPrice
                    )
                },
                onDelete: {
                    await viewModel.removeFromFridge(item)
                }
            )
        }
        .alert("Ошибка", isPresented: Binding(
            get: { viewModel.errorMessage != nil },
            set: { if !$0 { viewModel.errorMessage = nil } }
        )) {
            Button("ОК", role: .cancel) {}
        } message: {
            Text(viewModel.errorMessage ?? "")
        }
    }

    // MARK: - Готовые блюда

    @ViewBuilder
    private var preparedDishesContent: some View {
        if viewModel.preparedDishes.isEmpty {
            ContentUnavailableView(
                "Нет готовых блюд",
                systemImage: "takeoutbag.and.cup.and.straw",
                description: Text("Когда вы приготовите блюдо из рецепта или меню, оно появится здесь с остатком порций.")
            )
        } else {
            ScrollView {
                LazyVStack(spacing: 12) {
                    ForEach(viewModel.preparedDishes) { item in
                        PreparedDishCard(
                            item: item,
                            onConsume: { await viewModel.consumeOneServing(for: item) },
                            onAdd: { await viewModel.addOneServing(for: item) },
                            onFinish: { await viewModel.finishPreparedDish(item) }
                        )
                    }
                }
                .padding()
            }
        }
    }

    // MARK: - Продукты (компактный минималистичный список)

    @ViewBuilder
    private var productsContent: some View {
        VStack(spacing: 0) {
            categoryFilterBar

            if viewModel.groupedFridgeProducts.isEmpty {
                ContentUnavailableView(
                    "Холодильник пуст",
                    systemImage: "refrigerator",
                    description: Text("Нажмите «+», чтобы добавить продукты, которые уже есть дома.")
                )
            } else {
                List {
                    ForEach(viewModel.groupedFridgeProducts, id: \.category) { group in
                        Section(group.category.localizedTitle) {
                            ForEach(group.items) { item in
                                Button {
                                    selectedItem = item
                                } label: {
                                    HStack(spacing: 12) {
                                        ProductIconView(
                                            iconName: item.product.iconName,
                                            category: item.product.category,
                                            size: 32
                                        )
                                        Text(item.product.name)
                                            .font(.body)
                                            .foregroundStyle(.primary)
                                            .lineLimit(1)
                                        Spacer()
                                        Text(item.formattedQuantity)
                                            .font(.subheadline.weight(.medium))
                                            .foregroundStyle(.secondary)
                                    }
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .swipeActions(edge: .trailing) {
                                    Button(role: .destructive) {
                                        Task { await viewModel.removeFromFridge(item) }
                                    } label: {
                                        Label("Удалить", systemImage: "trash")
                                    }
                                }
                            }
                        }
                    }
                }
                .listStyle(.insetGrouped)
            }
        }
    }

    private var categoryFilterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                filterChip(title: "Все", category: nil)
                ForEach(ProductCategory.allCases, id: \.self) { category in
                    filterChip(title: category.localizedTitle, category: category)
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
        }
    }

    private func filterChip(title: String, category: ProductCategory?) -> some View {
        let isSelected = viewModel.selectedCategory == category
        return Button {
            viewModel.selectedCategory = category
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
}

// MARK: - Карточка готового блюда

private struct PreparedDishCard: View {
    let item: PreparedDishDisplayItem
    let onConsume: () async -> Void
    let onAdd: () async -> Void
    let onFinish: () async -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.recipeTitle)
                        .font(.headline)
                    Text("Приготовлено: \(item.dish.cookedAt.formatted(.relative(presentation: .named)))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Text("\(item.dish.remainingServings) из \(item.dish.cookedServings) порц.")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(CoolinarTheme.olive)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(CoolinarTheme.olive.opacity(0.14), in: Capsule())
            }

            HStack(spacing: 10) {
                Button {
                    Task { await onConsume() }
                } label: {
                    Label("Съел 1 порцию", systemImage: "fork.knife")
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(CoolinarTheme.olive)

                Button {
                    Task { await onAdd() }
                } label: {
                    Image(systemName: "plus")
                }
                .buttonStyle(.bordered)

                Button(role: .destructive) {
                    Task { await onFinish() }
                } label: {
                    Image(systemName: "checkmark.circle")
                }
                .buttonStyle(.bordered)
            }
        }
        .coolinarCardStyle()
    }
}

// MARK: - Карточка продукта (по тапу из списка)

private struct ProductDetailSheet: View {
    @Environment(\.dismiss) private var dismiss

    let item: FridgeProductDisplayItem
    let onSave: (Double, MeasurementUnit, Double?) async -> Void
    let onDelete: () async -> Void

    @State private var quantityValue: Double
    @State private var selectedUnit: MeasurementUnit
    @State private var unitPriceText: String

    init(
        item: FridgeProductDisplayItem,
        onSave: @escaping (Double, MeasurementUnit, Double?) async -> Void,
        onDelete: @escaping () async -> Void
    ) {
        self.item = item
        self.onSave = onSave
        self.onDelete = onDelete

        let displayUnit = item.product.defaultDisplayUnit
        let convertedQty = UnitConverter.fromBaseUnit(
            quantity: item.fridgeItem.quantityInBaseUnit,
            baseUnit: item.product.baseUnit,
            to: displayUnit
        ) ?? item.fridgeItem.quantityInBaseUnit

        _quantityValue = State(initialValue: convertedQty)
        _selectedUnit = State(initialValue: displayUnit)

        if let pricePerBase = item.fridgeItem.lastPricePerBaseUnit {
            let factor = UnitConverter.toBaseUnit(quantity: 1, from: displayUnit, expectedBaseUnit: item.product.baseUnit) ?? 1
            _unitPriceText = State(initialValue: String(Int((pricePerBase * factor).rounded())))
        } else {
            _unitPriceText = State(initialValue: "")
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
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    // Заголовок с большой парящей SVG-иконкой
                    VStack(spacing: 12) {
                        ProductIconView(
                            iconName: item.product.iconName,
                            category: item.product.category,
                            size: 96
                        )

                        Text(item.product.name)
                            .font(.title2.weight(.semibold))
                            .multilineTextAlignment(.center)

                        Text(item.product.category.localizedTitle)
                            .font(.subheadline)
                            .foregroundStyle(CoolinarTheme.olive)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 4)
                            .background(CoolinarTheme.olive.opacity(0.12), in: Capsule())
                    }
                    .padding(.top, 8)

                    // Блок управления количеством (- / + и выбор единицы)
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

                            VStack(spacing: 2) {
                                TextField("0", value: $quantityValue, format: .number.precision(.fractionLength(0...2)))
                                    .font(.system(size: 34, weight: .bold, design: .default))
                                    .multilineTextAlignment(.center)
                                    .keyboardType(.decimalPad)
                                    .frame(minWidth: 90)
                                Text(selectedUnit.localizedShortTitle)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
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
                        }

                        if availableUnits.count > 1 {
                            Picker("Единица", selection: $selectedUnit) {
                                ForEach(availableUnits, id: \.self) { unit in
                                    Text(unit.localizedShortTitle).tag(unit)
                                }
                            }
                            .pickerStyle(.segmented)
                            .onChange(of: selectedUnit) { oldUnit, newUnit in
                                if let inBase = UnitConverter.toBaseUnit(quantity: quantityValue, from: oldUnit, expectedBaseUnit: item.product.baseUnit),
                                   let converted = UnitConverter.fromBaseUnit(quantity: inBase, baseUnit: item.product.baseUnit, to: newUnit) {
                                    quantityValue = converted
                                }
                            }
                        }
                    }
                    .coolinarCardStyle()

                    // Блок цены
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Цена за 1 \(selectedUnit.localizedShortTitle)")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.secondary)

                        HStack {
                            TextField("Не указана", text: $unitPriceText)
                                .keyboardType(.decimalPad)
                                .font(.title3.weight(.medium))
                            Text("₽")
                                .font(.title3)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .coolinarCardStyle()

                    // Действия
                    VStack(spacing: 12) {
                        Button {
                            let price = Double(unitPriceText.replacingOccurrences(of: ",", with: "."))
                            Task {
                                await onSave(quantityValue, selectedUnit, price)
                                dismiss()
                            }
                        } label: {
                            Text("Сохранить")
                                .font(.body.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(CoolinarTheme.olive)

                        Button(role: .destructive) {
                            Task {
                                await onDelete()
                                dismiss()
                            }
                        } label: {
                            Text("Убрать из запасов")
                                .font(.subheadline.weight(.medium))
                        }
                        .padding(.top, 4)
                    }
                }
                .padding()
            }
            .background(CoolinarTheme.warmBackground)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Закрыть") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private var availableUnits: [MeasurementUnit] {
        switch item.product.baseUnit {
        case .gram: return [.gram, .kilogram]
        case .milliliter: return [.milliliter, .liter]
        case .piece: return [.piece]
        }
    }
}
