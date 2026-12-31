import SwiftUI

struct PantryView: View {
    @Environment(\.coolinarAccent) private var sectionAccent
    @Environment(AppDependencies.self) private var dependencies
    @State private var viewModel: PantryViewModel
    @State private var isShowingPicker = false
    @State private var selectedItem: FridgeProductDisplayItem?

    init(dependencies: AppDependencies) {
        _viewModel = State(initialValue: PantryViewModel(dependencies: dependencies))
    }

    private var isAtRoot: Bool {
        selectedItem == nil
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
            .toolbarVisibility(isAtRoot ? .visible : .hidden, for: .tabBar)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        isShowingPicker = true
                    } label: {
                        CoolinarIconView(icon: .plus, size: CoolinarIconSize.toolbar)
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
                variantsByProductID: viewModel.variantsByProductID,
                stores: viewModel.stores,
                storePrices: viewModel.storePrices,
                preferredStoreID: viewModel.preferredStoreID,
                fridgeQuantityByProductID: viewModel.fridgeQuantityByProductID,
                frequentScoreByProductID: viewModel.frequentScoreByProductID,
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
                onSelect: { product, variantID, quantity, unit, pricePerBaseUnit, priceStoreID, expiresAt in
                    await viewModel.upsertFridgeItem(
                        product: product,
                        variantID: variantID,
                        quantity: quantity,
                        unit: unit,
                        pricePerBaseUnit: pricePerBaseUnit,
                        priceStoreID: priceStoreID,
                        expiresAt: expiresAt
                    )
                },
                onSavePriceOnly: { product, variantID, pricePerBaseUnit, priceStoreID in
                    await viewModel.saveManualPrice(
                        product: product,
                        variantID: variantID,
                        pricePerBaseUnit: pricePerBaseUnit,
                        priceStoreID: priceStoreID
                    )
                }
            )
        }
        .navigationDestination(item: $selectedItem) { item in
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
                onSave: { variantID, newQty, unit, pricePerBaseUnit, priceStoreID, expiresAt in
                    await viewModel.setExactQuantity(
                        for: item,
                        variantID: variantID,
                        newQuantity: newQty,
                        unit: unit,
                        pricePerBaseUnit: pricePerBaseUnit,
                        priceStoreID: priceStoreID,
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
            ContentUnavailableView {
                VStack(spacing: 12) {
                    CoolinarIconView(icon: .tabPantry, size: CoolinarIconSize.empty)
                        .foregroundStyle(.secondary)
                    Text("Холодильник пуст")
                }
            } description: {
                Text("Нажмите «+», чтобы добавить продукты, которые уже есть дома.")
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            List {
                if !viewModel.availableCategories.isEmpty || viewModel.expiringCount > 0 {
                    Section {
                        categoryFilterBar
                            .listRowInsets(EdgeInsets())
                            .listRowBackground(Color.clear)
                            .listRowSeparator(.hidden)
                    }
                    .listSectionMargins(.horizontal, 0)
                    .listSectionSeparator(.hidden)
                }

                if viewModel.groupedFridgeProducts.isEmpty {
                    Section {
                        ContentUnavailableView {
                            VStack(spacing: 12) {
                                CoolinarIconView(icon: .search, size: CoolinarIconSize.empty)
                                    .foregroundStyle(.secondary)
                                Text("Ничего не найдено")
                            }
                        } description: {
                            Text("Попробуйте изменить фильтр или поисковый запрос.")
                        }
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
                                                    .foregroundStyle(item.isExpired ? CoolinarTheme.destructive : CoolinarTheme.warning)
                                                    .padding(.horizontal, 6)
                                                    .padding(.vertical, 1)
                                                    .background(
                                                        (item.isExpired ? CoolinarTheme.destructive : CoolinarTheme.warning).opacity(0.14),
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
                                        Label("Закончилось", image: CoolinarIcon.checkmarkCircle.rawValue)
                                    }
                                    .tint(CoolinarTheme.positive)
                                }
                                .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                    Button {
                                        Task { await viewModel.removeFromFridge(item, allowUndo: true) }
                                    } label: {
                                        Label("Удалить", image: CoolinarIcon.trash.rawValue)
                                    }
                                    .tint(CoolinarTheme.destructive)

                                    Button {
                                        Task { await viewModel.markItemSpoiled(item, allowUndo: true) }
                                    } label: {
                                        Label("Испортилось", image: CoolinarIcon.warning.rawValue)
                                    }
                                    .tint(CoolinarTheme.warning)
                                }
                                .contextMenu {
                                    Button {
                                        Task { await viewModel.markItemFinished(item, allowUndo: true) }
                                    } label: {
                                        Label("Закончилось", image: CoolinarIcon.checkmarkCircle.rawValue)
                                    }

                                    Button {
                                        Task { await viewModel.markItemSpoiled(item, allowUndo: true) }
                                    } label: {
                                        Label("Испортилось", image: CoolinarIcon.warning.rawValue)
                                    }

                                    Divider()

                                    Button(role: .destructive) {
                                        Task { await viewModel.removeFromFridge(item, allowUndo: true) }
                                    } label: {
                                        Label("Удалить", image: CoolinarIcon.trash.rawValue)
                                    }
                                }
                            }
                        }
                        .id(group.category)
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
                        activeColor: CoolinarTheme.warning,
                        activeForeground: .white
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
            .padding(.vertical, 4)
        }
    }

    private func filterChip(
        title: String,
        isSelected: Bool,
        activeColor: Color? = nil,
        activeForeground: Color? = nil,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(isSelected ? .semibold : .regular))
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(
                    isSelected ? (activeColor ?? sectionAccent.accent) : Color(uiColor: .secondarySystemGroupedBackground),
                    in: Capsule()
                )
                .foregroundStyle(isSelected ? (activeForeground ?? sectionAccent.foreground) : .primary)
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
                        .foregroundStyle(CoolinarTheme.positive)
                        .lineLimit(1)
                }
            }

            Spacer(minLength: 4)

            if case .finished = banner.kind {
                if banner.addedToShopping {
                    Text("В покупках ✓")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(CoolinarTheme.positive)
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                        .accessibilityIdentifier("pantry.banner.addedToShoppingLabel")
                } else {
                    Button {
                        Task { await viewModel.addRemovedItemToShoppingList() }
                    } label: {
                        Text("В покупки")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(sectionAccent.foreground)
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(sectionAccent.accent, in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("pantry.banner.addToShoppingButton")
                }
            }

            Button("Отменить") {
                Task { await viewModel.undoLastRemoval() }
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.primary)
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
            .accessibilityIdentifier("pantry.banner.undoButton")

            Button {
                viewModel.dismissUndo()
            } label: {
                CoolinarIconView(icon: .close, size: CoolinarIconSize.control)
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
    let onSave: (UUID?, Double, MeasurementUnit, Double?, UUID?, Date?) async -> Void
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
            return [.height(min(measuredContentHeight + 156, 620)), .large]
        }
        return [.medium, .large]
    }

    var body: some View {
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
            onSave: { variantID, qty, unit, pricePerBase, priceStoreID, expiresAt in
                await onSave(variantID, qty, unit, pricePerBase, priceStoreID, expiresAt)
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
            onDeleteVariant: onDeleteVariant
        )
        .id(item.id)
        .animation(nil, value: item.id)
    }
}
