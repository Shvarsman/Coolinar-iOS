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
        .overlay(alignment: .bottom) {
            if let removed = viewModel.lastRemovedItem, viewModel.selectedSegment == .products {
                undoToast(name: removed.name)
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
                onSelect: { product, quantity, unit, pricePerBaseUnit, expiresAt in
                    await viewModel.upsertFridgeItem(
                        product: product,
                        quantity: quantity,
                        unit: unit,
                        pricePerBaseUnit: pricePerBaseUnit,
                        expiresAt: expiresAt
                    )
                }
            )
        }
        .sheet(item: $selectedItem) { item in
            ProductDetailSheet(
                item: item,
                onSave: { newQty, unit, pricePerBaseUnit, expiresAt in
                    await viewModel.setExactQuantity(
                        for: item,
                        newQuantity: newQty,
                        unit: unit,
                        pricePerBaseUnit: pricePerBaseUnit,
                        expiresAt: expiresAt
                    )
                },
                onDelete: {
                    await viewModel.removeFromFridge(item, allowUndo: false)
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
            if !viewModel.availableCategories.isEmpty || viewModel.expiringCount > 0 {
                categoryFilterBar
            }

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
                                        if let badge = item.expirationBadgeText {
                                            Text(badge)
                                                .font(.caption2.weight(.semibold))
                                                .foregroundStyle(item.isExpired ? .red : CoolinarTheme.warmAmber)
                                                .padding(.horizontal, 6)
                                                .padding(.vertical, 2)
                                                .background(
                                                    (item.isExpired ? Color.red : CoolinarTheme.warmAmber).opacity(0.14),
                                                    in: Capsule()
                                                )
                                        }
                                        Text(item.formattedQuantity)
                                            .font(.subheadline.weight(.medium))
                                            .foregroundStyle(.secondary)
                                    }
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .swipeActions(edge: .trailing) {
                                    Button(role: .destructive) {
                                        Task { await viewModel.removeFromFridge(item, allowUndo: true) }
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
                filterChip(title: "Все", isSelected: viewModel.selectedCategory == nil && !viewModel.onlyExpiringSoon) {
                    viewModel.selectedCategory = nil
                    viewModel.onlyExpiringSoon = false
                }

                if viewModel.expiringCount > 0 {
                    filterChip(
                        title: "Скоро испортится (\(viewModel.expiringCount))",
                        isSelected: viewModel.onlyExpiringSoon,
                        activeColor: CoolinarTheme.warmAmber
                    ) {
                        viewModel.onlyExpiringSoon.toggle()
                    }
                }

                ForEach(viewModel.availableCategories, id: \.self) { category in
                    filterChip(title: category.localizedTitle, isSelected: viewModel.selectedCategory == category) {
                        viewModel.selectedCategory = category
                    }
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
        }
    }

    private func filterChip(
        title: String,
        isSelected: Bool,
        activeColor: Color = CoolinarTheme.olive,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(isSelected ? .semibold : .regular))
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(
                    isSelected ? activeColor : Color(uiColor: .secondarySystemGroupedBackground),
                    in: Capsule()
                )
                .foregroundStyle(isSelected ? .white : .primary)
        }
        .buttonStyle(.plain)
    }

    private func undoToast(name: String) -> some View {
        HStack(spacing: 12) {
            Text("Удалено: \(name)")
                .font(.subheadline)
                .lineLimit(1)
            Spacer()
            Button("Отменить") {
                Task { await viewModel.undoLastRemoval() }
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(CoolinarTheme.olive)

            Button {
                viewModel.dismissUndo()
            } label: {
                Image(systemName: "xmark")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .padding(.horizontal)
        .padding(.bottom, 12)
        .transition(.move(edge: .bottom).combined(with: .opacity))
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
    let onSave: (Double, MeasurementUnit, Double?, Date?) async -> Void
    let onDelete: () async -> Void

    var body: some View {
        NavigationStack {
            ProductCardEditorView(
                product: item.product,
                initialQuantityInBaseUnit: item.fridgeItem.quantityInBaseUnit,
                initialPricePerBaseUnit: item.fridgeItem.lastPricePerBaseUnit,
                initialExpiresAt: item.fridgeItem.expiresAt,
                primaryButtonTitle: "Сохранить",
                showDeleteButton: true,
                onSave: { qty, unit, pricePerBase, expiresAt in
                    await onSave(qty, unit, pricePerBase, expiresAt)
                    dismiss()
                },
                onDelete: {
                    await onDelete()
                    dismiss()
                }
            )
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Закрыть") { dismiss() }
                        .foregroundStyle(.primary)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
