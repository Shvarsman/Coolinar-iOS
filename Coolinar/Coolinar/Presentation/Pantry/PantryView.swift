import SwiftUI

struct PantryView: View {
    @Environment(AppDependencies.self) private var dependencies
    @State private var viewModel: PantryViewModel
    @State private var isShowingPicker = false
    @State private var isShowingReceiptScanner = false
    @State private var selectedItem: FridgeProductDisplayItem?

    init(dependencies: AppDependencies) {
        _viewModel = State(initialValue: PantryViewModel(dependencies: dependencies))
    }

    var body: some View {
        productsContent
            .overlay(alignment: .bottom) {
                if let banner = viewModel.lastRemovedBanner {
                    removalBanner(for: banner)
                }
            }
            .background(CoolinarTheme.warmBackground)
            .navigationTitle("Запасы")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    HStack(spacing: 12) {
                        Button {
                            isShowingReceiptScanner = true
                        } label: {
                            Image(systemName: "doc.text.viewfinder")
                        }
                        .accessibilityLabel("Сканировать чек")
                        .accessibilityIdentifier("pantry.scanReceiptButton")

                        Button {
                            isShowingPicker = true
                        } label: {
                            Image(systemName: "plus")
                        }
                        .accessibilityIdentifier("pantry.addButton")
                    }
                }
            }
            .searchable(text: $viewModel.searchText, prompt: "Поиск продукта...")
            .task {
                await viewModel.load()
            }
            .onChange(of: dependencies.syncEngine.remoteRevision) { _, _ in
                Task { await viewModel.load() }
            }
        .sheet(isPresented: $isShowingReceiptScanner) {
            ReceiptScannerSheet(dependencies: dependencies) {
                await viewModel.load()
            }
        }
        .sheet(isPresented: $isShowingPicker) {
            ProductPickerSheet(
                products: viewModel.allProducts,
                variantsByProductID: viewModel.variantsByProductID,
                stores: viewModel.stores,
                storePrices: viewModel.storePrices,
                preferredStoreID: viewModel.preferredStoreID,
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
                onCreateVariant: { product, name, brand, kcal, p, f, c in
                    await viewModel.createVariant(
                        for: product,
                        name: name,
                        brand: brand,
                        caloriesPer100: kcal,
                        proteinPer100: p,
                        fatPer100: f,
                        carbsPer100: c
                    )
                },
                onToggleDefaultVariant: { variant in
                    await viewModel.toggleDefaultVariant(variant)
                },
                onSelect: { product, variantID, quantity, unit, pricePerBaseUnit, expiresAt in
                    await viewModel.upsertFridgeItem(
                        product: product,
                        variantID: variantID,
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
                variants: viewModel.variantsByProductID[item.product.id] ?? [],
                stores: viewModel.stores,
                storePrices: viewModel.storePrices,
                preferredStoreID: viewModel.preferredStoreID,
                onCreateVariant: { name, brand, kcal, p, f, c in
                    await viewModel.createVariant(
                        for: item.product,
                        name: name,
                        brand: brand,
                        caloriesPer100: kcal,
                        proteinPer100: p,
                        fatPer100: f,
                        carbsPer100: c
                    )
                },
                onToggleDefaultVariant: { variant in
                    await viewModel.toggleDefaultVariant(variant)
                },
                onSave: { variantID, newQty, unit, pricePerBaseUnit, expiresAt in
                    await viewModel.setExactQuantity(
                        for: item,
                        variantID: variantID,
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
                                HStack(spacing: 10) {
                                    Button {
                                        selectedItem = item
                                    } label: {
                                        HStack(spacing: 10) {
                                            ProductIconView(
                                                iconName: item.product.iconName,
                                                category: item.product.category,
                                                size: 32
                                            )
                                            VStack(alignment: .leading, spacing: 2) {
                                                Text(item.displayName)
                                                    .font(.body)
                                                    .foregroundStyle(.primary)
                                                    .lineLimit(1)
                                                if let badge = item.expirationBadgeText {
                                                    Text(badge)
                                                        .font(.caption2.weight(.semibold))
                                                        .foregroundStyle(item.isExpired ? .red : CoolinarTheme.warmAmber)
                                                        .padding(.horizontal, 6)
                                                        .padding(.vertical, 1)
                                                        .background(
                                                            (item.isExpired ? Color.red : CoolinarTheme.warmAmber).opacity(0.14),
                                                            in: Capsule()
                                                        )
                                                }
                                            }
                                            Spacer(minLength: 4)
                                        }
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityIdentifier("pantry.row.\(item.displayName)")
                                    .accessibilityValue(item.formattedQuantity)

                                    HStack(spacing: 6) {
                                        Button {
                                            Task { await viewModel.adjustQuantity(for: item, direction: -1) }
                                        } label: {
                                            Image(systemName: "minus")
                                                .font(.caption.weight(.bold))
                                                .foregroundStyle(CoolinarTheme.olive)
                                                .frame(width: 28, height: 28)
                                                .background(CoolinarTheme.olive.opacity(0.12), in: Circle())
                                        }
                                        .buttonStyle(.borderless)
                                        .accessibilityLabel("Уменьшить \(item.displayName)")
                                        .accessibilityIdentifier("pantry.minus.\(item.displayName)")

                                        Text(item.formattedQuantity)
                                            .font(.subheadline.weight(.medium).monospacedDigit())
                                            .foregroundStyle(.secondary)
                                            .frame(minWidth: 46, alignment: .center)

                                        Button {
                                            Task { await viewModel.adjustQuantity(for: item, direction: 1) }
                                        } label: {
                                            Image(systemName: "plus")
                                                .font(.caption.weight(.bold))
                                                .foregroundStyle(.white)
                                                .frame(width: 28, height: 28)
                                                .background(CoolinarTheme.olive, in: Circle())
                                        }
                                        .buttonStyle(.borderless)
                                        .accessibilityLabel("Увеличить \(item.displayName)")
                                        .accessibilityIdentifier("pantry.plus.\(item.displayName)")
                                    }
                                }
                                .swipeActions(edge: .leading, allowsFullSwipe: true) {
                                    Button {
                                        Task { await viewModel.markItemFinished(item, allowUndo: true) }
                                    } label: {
                                        Label("Закончилось", systemImage: "checkmark.circle.fill")
                                    }
                                    .tint(CoolinarTheme.olive)
                                }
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
                                .contextMenu {
                                    Button {
                                        Task { await viewModel.markItemFinished(item, allowUndo: true) }
                                    } label: {
                                        Label("Закончилось", systemImage: "checkmark.circle.fill")
                                    }

                                    Button {
                                        Task { await viewModel.markItemSpoiled(item, allowUndo: true) }
                                    } label: {
                                        Label("Испортилось", systemImage: "exclamationmark.triangle.fill")
                                    }

                                    Divider()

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

    private func removalBanner(for banner: PantryRemovalBanner) -> some View {
        let title: String = switch banner.kind {
        case .finished: "Закончилось: \(banner.product.name)"
        case .spoiled: "Списано (порча): \(banner.product.name)"
        case .removed: "Удалено: \(banner.product.name)"
        }

        return HStack(spacing: 10) {
            Text(title)
                .font(.subheadline)
                .lineLimit(1)

            Spacer(minLength: 4)

            if case .finished = banner.kind {
                if banner.addedToShopping {
                    Text("В покупках ✓")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(CoolinarTheme.olive)
                        .accessibilityIdentifier("pantry.banner.addedToShoppingLabel")
                } else {
                    Button {
                        Task { await viewModel.addRemovedItemToShoppingList() }
                    } label: {
                        Label("В покупки", systemImage: "cart.badge.plus")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(CoolinarTheme.olive, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("pantry.banner.addToShoppingButton")
                }
            }

            Button("Отменить") {
                Task { await viewModel.undoLastRemoval() }
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(CoolinarTheme.olive)
            .accessibilityIdentifier("pantry.banner.undoButton")

            Button {
                viewModel.dismissUndo()
            } label: {
                Image(systemName: "xmark")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 14)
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
    let variants: [ProductVariant]
    let stores: [Store]
    let storePrices: [StoreProductPrice]
    let preferredStoreID: UUID?
    let onCreateVariant: (String, String?, Double?, Double?, Double?, Double?) async -> ProductVariant?
    let onToggleDefaultVariant: (ProductVariant) async -> Void
    let onSave: (UUID?, Double, MeasurementUnit, Double?, Date?) async -> Void
    let onDelete: () async -> Void
    let onMarkSpoiled: () async -> Void

    var body: some View {
        NavigationStack {
            ProductCardEditorView(
                product: item.product,
                variants: variants,
                stores: stores,
                storePrices: storePrices,
                preferredStoreID: preferredStoreID,
                initialVariantID: item.fridgeItem.variantID,
                initialQuantityInBaseUnit: item.fridgeItem.quantityInBaseUnit,
                initialPricePerBaseUnit: item.fridgeItem.lastPricePerBaseUnit,
                initialExpiresAt: item.fridgeItem.expiresAt,
                primaryButtonTitle: "Сохранить",
                showDeleteButton: true,
                onSave: { variantID, qty, unit, pricePerBase, expiresAt in
                    await onSave(variantID, qty, unit, pricePerBase, expiresAt)
                    dismiss()
                },
                onDelete: {
                    await onDelete()
                    dismiss()
                },
                onMarkSpoiled: {
                    await onMarkSpoiled()
                    dismiss()
                },
                onCreateVariant: onCreateVariant,
                onToggleDefaultVariant: onToggleDefaultVariant
            )
            .id(item.id)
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
