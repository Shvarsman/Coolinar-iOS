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
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        isShowingReceiptScanner = true
                    } label: {
                        Image(systemName: "doc.text.viewfinder")
                    }
                    .accessibilityLabel("Сканировать чек")
                    .accessibilityIdentifier("pantry.scanReceiptButton")
                }

                ToolbarItem(placement: .topBarTrailing) {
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
                onDeleteVariant: { variant in
                    await viewModel.deleteVariant(variant)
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
                onDeleteVariant: { variant in
                    await viewModel.deleteVariant(variant)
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
            VStack(spacing: 0) {
                if !viewModel.availableCategories.isEmpty || viewModel.expiringCount > 0 {
                    categoryFilterBar
                        .padding(.vertical, 6)
                }

                List {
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
                                                size: 34
                                            )
                                            VStack(alignment: .leading, spacing: 3) {
                                                Text(item.displayName)
                                                    .font(.body)
                                                    .foregroundStyle(.primary)
                                                    .lineLimit(2)
                                                    .fixedSize(horizontal: false, vertical: true)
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
                                            Spacer(minLength: 8)
                                            Text(item.formattedQuantity)
                                                .font(.subheadline.weight(.medium).monospacedDigit())
                                                .foregroundStyle(.secondary)
                                        }
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityIdentifier("pantry.row.\(item.displayName)")
                                    .accessibilityValue(item.formattedQuantity)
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
                                        .tint(.red)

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
            .padding(.horizontal, 16)
            .padding(.vertical, 2)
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

        return HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.subheadline)
                    .lineLimit(1)
                if let qtyNote = banner.shoppingQuantityNote, banner.addedToShopping {
                    Text("В покупках: \(qtyNote)")
                        .font(.caption2)
                        .foregroundStyle(CoolinarTheme.olive)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 4)

            if case .finished = banner.kind {
                if banner.addedToShopping {
                    Text("В покупках ✓")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(CoolinarTheme.olive)
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                        .accessibilityIdentifier("pantry.banner.addedToShoppingLabel")
                } else {
                    Button {
                        Task { await viewModel.addRemovedItemToShoppingList() }
                    } label: {
                        Text("В покупки")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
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
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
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
    let onDeleteVariant: (ProductVariant) async -> Void
    let onSave: (UUID?, Double, MeasurementUnit, Double?, Date?) async -> Void
    let onDelete: () async -> Void
    let onMarkSpoiled: () async -> Void

    @State private var measuredContentHeight: CGFloat = 0

    private var hasExtraSections: Bool {
        let hasPrices = storePrices.contains { $0.deletedAt == nil && $0.productID == item.product.id }
        return !variants.isEmpty || hasPrices || item.product.hasNutrition || item.fridgeItem.expiresAt != nil
    }

    private var adaptiveDetents: Set<PresentationDetent> {
        if hasExtraSections {
            return [.large]
        }
        if measuredContentHeight > 0 {
            return [.height(min(measuredContentHeight + 76, 560)), .large]
        }
        return [.medium, .large]
    }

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
                onToggleDefaultVariant: onToggleDefaultVariant,
                onDeleteVariant: onDeleteVariant,
                onContentHeightChange: { height in
                    if measuredContentHeight == 0 || abs(height - measuredContentHeight) > 8 {
                        measuredContentHeight = height
                    }
                }
            )
            .id(item.id)
            .animation(nil, value: item.id)
            .navigationBarTitleDisplayMode(.inline)
            .coolinarKeyboardDismissable()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Закрыть") { dismiss() }
                        .foregroundStyle(.primary)
                        .accessibilityIdentifier("productCard.closeButton")
                }
            }
        }
        .presentationDetents(adaptiveDetents)
    }
}
