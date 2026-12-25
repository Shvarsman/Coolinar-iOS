import SwiftUI

struct PantryView: View {
    @Environment(AppDependencies.self) private var dependencies
    @State private var viewModel: PantryViewModel
    @State private var isShowingPicker = false
    @State private var selectedItem: FridgeProductDisplayItem?

    init(dependencies: AppDependencies) {
        _viewModel = State(initialValue: PantryViewModel(dependencies: dependencies))
    }

    var body: some View {
        productsContent
            .overlay(alignment: .bottom) {
                if let removed = viewModel.lastRemovedItem {
                    undoToast(name: removed.name, isWaste: removed.wasteRecordID != nil)
                }
            }
            .background(CoolinarTheme.warmBackground)
            .navigationTitle("Запасы")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        isShowingPicker = true
                    } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityIdentifier("pantry.addButton")
                }
            }
            .searchable(text: $viewModel.searchText, prompt: "Поиск продукта...")
            .task {
                await viewModel.load()
            }
            .onChange(of: dependencies.syncEngine.remoteRevision) { _, _ in
                Task { await viewModel.load() }
            }
        .sheet(isPresented: $isShowingPicker) {
            ProductPickerSheet(
                products: viewModel.allProducts,
                onCreateCustomProduct: { name, category, baseUnit, kcal, protein, fat, carbs, gramsPerPiece in
                    await viewModel.createCustomProduct(
                        name: name,
                        category: category,
                        baseUnit: baseUnit,
                        caloriesPer100: kcal,
                        proteinPer100: protein,
                        fatPer100: fat,
                        carbsPer100: carbs,
                        gramsPerPiece: gramsPerPiece
                    )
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
                },
                onMarkSpoiled: {
                    await viewModel.markItemSpoiled(item, allowUndo: false)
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

    // MARK: - Продукты (компактный минималистичный список)

    @ViewBuilder
    private var productsContent: some View {
        if viewModel.fridgeProducts.isEmpty {
            ContentUnavailableView(
                "Холодильник пуст",
                systemImage: "refrigerator",
                description: Text("Нажмите «+», чтобы добавить продукты, которые уже есть дома.")
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            List {
                if !viewModel.availableCategories.isEmpty || viewModel.expiringCount > 0 {
                    Section {
                        categoryFilterBar
                            .listRowInsets(EdgeInsets())
                            .listRowBackground(Color.clear)
                    }
                }

                if viewModel.groupedFridgeProducts.isEmpty {
                    Section {
                        ContentUnavailableView(
                            "Ничего не найдено",
                            systemImage: "magnifyingglass",
                            description: Text("Попробуйте изменить фильтр или поисковый запрос.")
                        )
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 24)
                        .listRowBackground(Color.clear)
                    }
                } else {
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
                                .accessibilityIdentifier("pantry.row.\(item.product.name)")
                                .accessibilityValue(item.formattedQuantity)
                                .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                    Button(role: .destructive) {
                                        Task { await viewModel.removeFromFridge(item, allowUndo: true) }
                                    } label: {
                                        Label("Удалить", systemImage: "trash")
                                    }

                                    Button {
                                        Task { await viewModel.markItemSpoiled(item, allowUndo: true) }
                                    } label: {
                                        Label("Испортилось", systemImage: "exclamationmark.triangle.fill")
                                    }
                                    .tint(CoolinarTheme.warmAmber)
                                }
                            }
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .listSectionSpacing(8)
            .contentMargins(.top, 4, for: .scrollContent)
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
            .padding(.horizontal, 4)
            .padding(.vertical, 4)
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

    private func undoToast(name: String, isWaste: Bool) -> some View {
        HStack(spacing: 12) {
            Text(isWaste ? "Списано (порча): \(name)" : "Удалено: \(name)")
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

// MARK: - Карточка продукта (по тапу из списка)

private struct ProductDetailSheet: View {
    @Environment(\.dismiss) private var dismiss

    let item: FridgeProductDisplayItem
    let onSave: (Double, MeasurementUnit, Double?, Date?) async -> Void
    let onDelete: () async -> Void
    let onMarkSpoiled: () async -> Void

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
                },
                onMarkSpoiled: {
                    await onMarkSpoiled()
                    dismiss()
                }
            )
            .id(item.product.id)
            .animation(nil, value: item.id)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Закрыть") { dismiss() }
                        .foregroundStyle(.primary)
                        .accessibilityIdentifier("productCard.closeButton")
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
