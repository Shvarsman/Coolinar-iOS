import SwiftUI

struct ShoppingListView: View {
    @Environment(\.coolinarAccent) private var sectionAccent
    @Environment(AppDependencies.self) private var dependencies
    @State private var viewModel: ShoppingListViewModel
    @State private var activeRequirement: ShoppingRequirement?
    @State private var isShowingAddManual = false
    @State private var isShowingReceiptScanner = false
    @State private var shareSheetPayload: SharePayloadItem?

    init(dependencies: AppDependencies) {
        _viewModel = State(initialValue: ShoppingListViewModel(dependencies: dependencies))
    }

    var body: some View {
        Group {
            if isCompletelyEmpty {
                ContentUnavailableView {
                    VStack(spacing: 12) {
                        CoolinarIconView(icon: .tabCart, size: CoolinarIconSize.empty)
                            .foregroundStyle(.secondary)
                        Text("Список покупок пуст")
                    }
                } description: {
                    Text("Когда вы запланируете блюда в меню, недостающие продукты появятся здесь автоматически.")
                }
            } else {
                List {
                    if !uncheckedCategoryGroups.isEmpty {
                        Section {
                            HStack(alignment: .firstTextBaseline, spacing: 6) {
                                Text("Нужно купить")
                                    .font(.headline)
                                    .foregroundStyle(.primary)
                                Text("(\(uncheckedTotalCount))")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                Spacer()
                                if let total = viewModel.uncheckedAllEstimatedTotal, total > 0 {
                                    Text("План: ~\(StorePriceEngine.formatAmount(total))")
                                        .font(.caption.weight(.medium))
                                        .foregroundStyle(.secondary)
                                        .accessibilityIdentifier("shopping.estimatedTotalLabel")
                                } else if viewModel.uncheckedAllHaveMissingPrices {
                                    Text("Нет цены у части товаров")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .accessibilityIdentifier("shopping.missingPricesLabel")
                                }
                            }
                            .listRowInsets(EdgeInsets(top: 6, leading: 4, bottom: 0, trailing: 4))
                            .listRowBackground(Color.clear)
                        }

                        ForEach(uncheckedCategoryGroups, id: \.category) { group in
                            Section(group.category.localizedTitle) {
                                ForEach(group.entries) { entry in
                                    switch entry {
                                    case .requirement(let req):
                                        requirementRow(req)
                                    case .manual(let item):
                                        manualRow(item)
                                    }
                                }
                            }
                        }
                    }

                    if !viewModel.calculation.tasteReminders.isEmpty {
                        Section("Проверить дома (по вкусу)") {
                            ForEach(viewModel.calculation.tasteReminders) { reminder in
                                HStack(spacing: 12) {
                                    ProductIconView(
                                        iconName: reminder.product.iconName,
                                        category: reminder.product.category,
                                        size: 28
                                    )
                                    Text(reminder.product.name)
                                        .foregroundStyle(.secondary)
                                    Spacer()
                                    Text(reminder.unit.localizedShortTitle)
                                        .font(.caption)
                                        .foregroundStyle(.tertiary)
                                }
                            }
                        }
                    }

                    if !checkedRequirementsList.isEmpty || !checkedManualItemsList.isEmpty {
                        Section {
                            ForEach(checkedRequirementsList) { req in
                                requirementRow(req)
                            }
                            ForEach(checkedManualItemsList) { item in
                                manualRow(item)
                            }
                        } header: {
                            HStack {
                                Text("Куплено (\(viewModel.checkedCount))")
                                Spacer()
                                Button {
                                    Task { await viewModel.commitCheckedPurchases() }
                                } label: {
                                    CoolinarLabel(
                                        viewModel.hasCheckedCatalogProducts ? "В запасы" : "Убрать",
                                        icon: viewModel.hasCheckedCatalogProducts ? .arrowRightCircle : .trash,
                                        size: CoolinarIconSize.inline,
                                        spacing: 5
                                    )
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(sectionAccent.foreground)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(sectionAccent.accent, in: Capsule())
                                }
                                .buttonStyle(.plain)
                                .textCase(nil)
                                .accessibilityIdentifier("shopping.commitButton")
                            }
                        }
                    }
                }
                .listStyle(.insetGrouped)
                .animation(.snappy, value: viewModel.checkedCount)
            }
        }
        .background(CoolinarTheme.warmBackground)
        .navigationTitle("Покупки")
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                Menu {
                    Button {
                        Task { await viewModel.selectPreferredStore(nil) }
                    } label: {
                        if viewModel.settings.preferredStoreID == nil {
                            Label("Средняя по всем", image: CoolinarIcon.checkmark.rawValue)
                        } else {
                            Text("Средняя по всем")
                        }
                    }

                    if !viewModel.stores.isEmpty {
                        Divider()
                        ForEach(viewModel.stores) { store in
                            Button {
                                Task { await viewModel.selectPreferredStore(store.id) }
                            } label: {
                                if viewModel.settings.preferredStoreID == store.id {
                                    Label(store.name, image: CoolinarIcon.checkmark.rawValue)
                                } else {
                                    Text(store.name)
                                }
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 4) {
                        CoolinarIconView(icon: .store, size: CoolinarIconSize.control)
                        Text(viewModel.preferredStore?.name ?? "Все магазины")
                            .lineLimit(1)
                    }
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.primary)
                }
                .accessibilityIdentifier("shopping.storeMenu")
            }

            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Section("Без цен") {
                        Button {
                            let text = ShareFormatter.formatShoppingText(
                                payload: currentShoppingSharePayload,
                                includePrices: false
                            )
                            shareSheetPayload = SharePayloadItem(items: [text])
                        } label: {
                            Label("Текст (без цен)", image: CoolinarIcon.docText.rawValue)
                        }
                        .accessibilityIdentifier("shopping.shareTextNoPricesButton")

                        Button {
                            if let url = SharePDFRenderer.renderShoppingListPDF(
                                payload: currentShoppingSharePayload,
                                includePrices: false
                            ) {
                                shareSheetPayload = SharePayloadItem(items: [url])
                            }
                        } label: {
                            Label("PDF с иконками (без цен)", image: CoolinarIcon.docPDF.rawValue)
                        }
                        .accessibilityIdentifier("shopping.sharePDFNoPricesButton")
                    }

                    Section("С ценами") {
                        Button {
                            let text = ShareFormatter.formatShoppingText(
                                payload: currentShoppingSharePayload,
                                includePrices: true
                            )
                            shareSheetPayload = SharePayloadItem(items: [text])
                        } label: {
                            Label("Текст (с ценами)", image: CoolinarIcon.docText.rawValue)
                        }
                        .accessibilityIdentifier("shopping.shareTextWithPricesButton")

                        Button {
                            if let url = SharePDFRenderer.renderShoppingListPDF(
                                payload: currentShoppingSharePayload,
                                includePrices: true
                            ) {
                                shareSheetPayload = SharePayloadItem(items: [url])
                            }
                        } label: {
                            Label("PDF с иконками (с ценами)", image: CoolinarIcon.docPDF.rawValue)
                        }
                        .accessibilityIdentifier("shopping.sharePDFWithPricesButton")
                    }
                } label: {
                    CoolinarIconView(icon: .share, size: CoolinarIconSize.toolbar)
                }
                .disabled(currentShoppingSharePayload.isEmpty)
                .accessibilityLabel("Поделиться списком")
                .accessibilityIdentifier("shopping.shareMenu")
            }

            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    isShowingReceiptScanner = true
                } label: {
                    CoolinarIconView(icon: .scan, size: CoolinarIconSize.toolbar)
                        .foregroundStyle(.primary)
                }
                .accessibilityLabel("Сканировать чек")
                .accessibilityIdentifier("shopping.scanReceiptButton")
            }

            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    isShowingAddManual = true
                } label: {
                    CoolinarIconView(icon: .plus, size: CoolinarIconSize.toolbar)
                }
            }
        }
        .task {
            await viewModel.load()
        }
        .onChange(of: dependencies.syncEngine.remoteRevision) { _, _ in
            Task { await viewModel.load() }
        }
        .sheet(item: $activeRequirement) { req in
            PurchasePriceSheet(
                requirement: req,
                existingPending: viewModel.checkedRequirements[req.id],
                stores: viewModel.stores,
                storePrices: viewModel.storePrices,
                initialStoreID: viewModel.settings.preferredStoreID
            ) { qtyInBase, totalPrice, storeID in
                viewModel.markRequirementPurchased(
                    product: req.product,
                    variantID: req.variant?.id,
                    quantityInBaseUnit: qtyInBase,
                    totalPrice: totalPrice,
                    storeID: storeID
                )
            }
            .id(req.id)
        }
        .sheet(isPresented: $isShowingAddManual) {
            ShoppingProductPickerSheet(
                products: viewModel.allProducts,
                fridgeQuantityByProductID: viewModel.fridgeQuantityByProductID,
                frequentScoreByProductID: viewModel.frequentScoreByProductID,
                onAddProduct: { product, qty, unit in
                    await viewModel.addManualProduct(product: product, quantity: qty, unit: unit)
                },
                onAddCustomText: { name in
                    await viewModel.addManualItem(name: name)
                }
            )
        }
        .sheet(isPresented: $isShowingReceiptScanner) {
            ReceiptScannerSheet(dependencies: dependencies) {
                await viewModel.load()
            }
        }
        .sheet(item: $shareSheetPayload) { payload in
            ActivityShareSheet(items: payload.items)
        }
    }

    private var currentShoppingSharePayload: ShoppingSharePayload {
        var manualPrices: [UUID: Double] = [:]
        for item in viewModel.calculation.manualItems where !item.isPurchased {
            if let price = viewModel.estimatedPrice(for: item) {
                manualPrices[item.id] = price
            }
        }
        return ShareFormatter.buildShoppingSharePayload(
            requirements: viewModel.calculation.requirements,
            manualItems: viewModel.calculation.manualItems,
            tasteReminders: viewModel.calculation.tasteReminders,
            checkedRequirementIDs: Set(viewModel.checkedRequirements.keys),
            productsByID: viewModel.productsByID,
            manualEstimatedPrices: manualPrices,
            storeName: viewModel.preferredStore?.name
        )
    }

    private var isCompletelyEmpty: Bool {
        viewModel.calculation.requirements.isEmpty &&
        viewModel.calculation.manualItems.isEmpty &&
        viewModel.calculation.tasteReminders.isEmpty
    }

    private var uncheckedRequirements: [ShoppingRequirement] {
        viewModel.calculation.requirements.filter { viewModel.checkedRequirements[$0.id] == nil }
    }

    private var checkedRequirementsList: [ShoppingRequirement] {
        viewModel.calculation.requirements.filter { viewModel.checkedRequirements[$0.id] != nil }
    }

    private var uncheckedManualItems: [ShoppingListItem] {
        viewModel.calculation.manualItems.filter { !$0.isPurchased }
    }

    private var uncheckedTotalCount: Int {
        uncheckedRequirements.count + uncheckedManualItems.count
    }

    private enum ShoppingRowEntry: Identifiable {
        case requirement(ShoppingRequirement)
        case manual(ShoppingListItem)

        var id: String {
            switch self {
            case .requirement(let req): return "req-\(req.id.uuidString)"
            case .manual(let item): return "man-\(item.id.uuidString)"
            }
        }
    }

    private var uncheckedCategoryGroups: [(category: ProductCategory, entries: [ShoppingRowEntry])] {
        var bucket: [ProductCategory: [(title: String, entry: ShoppingRowEntry)]] = [:]

        for req in uncheckedRequirements {
            bucket[req.product.category, default: []].append((req.displayName, .requirement(req)))
        }
        for item in uncheckedManualItems {
            let product = item.productID.flatMap { viewModel.productsByID[$0] }
            let category = product?.category ?? .other
            let title = product?.name ?? item.customName ?? "Позиция"
            bucket[category, default: []].append((title, .manual(item)))
        }

        return ProductCategory.allCases.compactMap { category in
            guard let list = bucket[category], !list.isEmpty else { return nil }
            let sorted = list
                .sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
                .map(\.entry)
            return (category: category, entries: sorted)
        }
    }

    private var checkedManualItemsList: [ShoppingListItem] {
        viewModel.calculation.manualItems.filter { $0.isPurchased }
    }

    private func requirementRow(_ req: ShoppingRequirement) -> some View {
        let pending = viewModel.checkedRequirements[req.id]
        let isChecked = pending != nil

        return HStack(spacing: 12) {
            Button {
                if isChecked {
                    viewModel.uncheckRequirement(id: req.id)
                } else {
                    activeRequirement = req
                }
            } label: {
                CoolinarIconView(icon: isChecked ? .checkmarkCircle : .circle, size: CoolinarIconSize.toolbar)
                    .font(.title3)
                    .foregroundStyle(isChecked ? CoolinarTheme.positive : .secondary)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("shopping.check.\(req.displayName)")

            ProductIconView(iconName: req.product.iconName, category: req.product.category, size: 32)

            VStack(alignment: .leading, spacing: 2) {
                Text(req.displayName)
                    .font(.body)
                    .strikethrough(isChecked)
                    .foregroundStyle(isChecked ? .secondary : .primary)

                if let pending, pending.totalPrice > 0 {
                    Text("Куплено за \(StorePriceEngine.formatAmount(pending.totalPrice))")
                        .font(.caption)
                        .foregroundStyle(CoolinarTheme.positive)
                } else if let est = req.estimatedTotalPrice, est > 0 {
                    Text(priceHintText(for: est))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .accessibilityIdentifier("shopping.itemPrice.\(req.displayName)")
                }
            }

            Spacer()

            Text(UnitConverter.formatBaseQuantity(pending?.quantityInBaseUnit ?? req.deficitInBaseUnit, baseUnit: req.product.baseUnit))
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)

            if isChecked {
                Button {
                    activeRequirement = req
                } label: {
                    CoolinarIconView(icon: .edit, size: CoolinarIconSize.control)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture {
            activeRequirement = req
        }
    }

    private func manualRow(_ item: ShoppingListItem) -> some View {
        let product = item.productID.flatMap { viewModel.productsByID[$0] }

        return HStack(spacing: 12) {
            Button {
                Task { await viewModel.toggleManualItem(item) }
            } label: {
                CoolinarIconView(icon: item.isPurchased ? .checkmarkCircle : .circle, size: CoolinarIconSize.toolbar)
                    .font(.title3)
                    .foregroundStyle(item.isPurchased ? CoolinarTheme.positive : .secondary)
            }
            .buttonStyle(.plain)

            if let product {
                ProductIconView(iconName: product.iconName, category: product.category, size: 32)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(product?.name ?? item.customName ?? "Позиция")
                    .strikethrough(item.isPurchased)
                    .foregroundStyle(item.isPurchased ? .secondary : .primary)

                if !item.isPurchased, let est = viewModel.estimatedPrice(for: item), est > 0 {
                    Text(priceHintText(for: est))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            if let product, let qty = item.quantityInBaseUnit {
                Text(UnitConverter.formatBaseQuantity(qty, baseUnit: product.baseUnit))
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture {
            Task { await viewModel.toggleManualItem(item) }
        }
        .swipeActions(edge: .trailing) {
            Button(role: .destructive) {
                Task { await viewModel.deleteManualItem(id: item.id) }
            } label: {
                Label("Удалить", image: CoolinarIcon.trash.rawValue)
            }
            .tint(.red)
        }
    }

    private func priceHintText(for amount: Double) -> String {
        let formatted = "~\(StorePriceEngine.formatAmount(amount))"
        if let storeName = viewModel.preferredStore?.name {
            return "\(formatted) · \(storeName)"
        }
        return formatted
    }
}

private struct ShoppingProductPickerSheet: View {
    @Environment(\.coolinarAccent) private var sectionAccent
    @Environment(\.dismiss) private var dismiss

    let products: [Product]
    var fridgeQuantityByProductID: [UUID: String] = [:]
    var frequentScoreByProductID: [UUID: Int] = [:]
    let onAddProduct: (Product, Double, MeasurementUnit) async -> Void
    let onAddCustomText: (String) async -> Void

    @State private var searchText = ""
    @State private var selectedProduct: Product?
    @State private var quantityValue: Double = 500
    @State private var selectedUnit: MeasurementUnit = .gram

    @State private var isCreatingCustomText = false
    @State private var customName = ""

    private var stepAmount: Double {
        switch selectedUnit {
        case .gram, .milliliter: return 50
        case .kilogram, .liter: return 0.25
        case .can, .pack, .bunch: return 0.5
        case .piece: return 1
        default: return 1
        }
    }

    private var navigationTitle: String {
        if isCreatingCustomText { return "Своя позиция" }
        return "Добавить в покупки"
    }

    var body: some View {
        NavigationStack {
            Group {
                if isCreatingCustomText {
                    customTextForm
                } else {
                    catalogList
                }
            }
            .navigationTitle(navigationTitle)
            .navigationBarTitleDisplayMode(.inline)
            .coolinarKeyboardDismissable()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(isCreatingCustomText ? "Назад" : "Закрыть") {
                        if isCreatingCustomText {
                            isCreatingCustomText = false
                        } else {
                            dismiss()
                        }
                    }
                    .foregroundStyle(.primary)
                }

                if !isCreatingCustomText {
                    DefaultToolbarItem(kind: .search, placement: .bottomBar)
                    ToolbarSpacer(.flexible, placement: .bottomBar)
                    ToolbarItem(placement: .bottomBar) {
                        Button {
                            customName = searchText
                            isCreatingCustomText = true
                        } label: {
                            CoolinarIconView(icon: .plus, size: CoolinarIconSize.toolbar)
                        }
                        .accessibilityLabel("Добавить свою позицию текстом")
                    }
                }
            }
            .navigationDestination(item: $selectedProduct) { product in
                productQuantityCard(for: product)
            }
        }
    }

    private var catalogList: some View {
        ProductCatalogListView(
            products: products,
            fridgeQuantityByProductID: fridgeQuantityByProductID,
            frequentScoreByProductID: frequentScoreByProductID,
            searchText: $searchText,
            accessibilityPrefix: "shoppingPicker.product."
        ) { product in
            selectedUnit = product.defaultDisplayUnit
            if selectedUnit.isPackage || product.baseUnit == .piece {
                quantityValue = 1
            } else if selectedUnit == .kilogram || selectedUnit == .liter {
                quantityValue = 0.5
            } else {
                quantityValue = 500
            }
            selectedProduct = product
        }
    }

    private func productQuantityCard(for product: Product) -> some View {
        let availableUnits: [MeasurementUnit] = {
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
        }()

        return ProductHeroShellView(product: product, showBackButton: true) { palette, progress, scrollProxy in
            VStack(spacing: 16) {
                Text("Нужно купить")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)

                HStack(spacing: 20) {
                    Button {
                        quantityValue = max(0, quantityValue - stepAmount)
                    } label: {
                        CoolinarIconView(icon: .minus, size: CoolinarIconSize.control)
                            .font(.title3.weight(.semibold))
                            .frame(width: 48, height: 48)
                            .background(CoolinarTheme.neutralSoft, in: Circle())
                            .foregroundStyle(.primary)
                    }
                    .buttonStyle(.plain)

                    VStack(spacing: 2) {
                        TextField("0", value: $quantityValue, format: .number.precision(.fractionLength(0...2)))
                            .font(.system(size: 34, weight: .bold, design: .rounded).monospacedDigit())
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
                        CoolinarIconView(icon: .plus, size: CoolinarIconSize.control)
                            .font(.title3.weight(.semibold))
                            .frame(width: 48, height: 48)
                            .background(palette.accent, in: Circle())
                            .foregroundStyle(palette.accentForeground)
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

            Button {
                Task {
                    await onAddProduct(product, max(0.01, quantityValue), selectedUnit)
                    dismiss()
                }
            } label: {
                Text("Добавить в список покупок")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(palette.accentForeground)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(palette.accent, in: Capsule())
            }
            .buttonStyle(.plain)

            if product.hasNutrition {
                if progress < 0.35 {
                    Button {
                        withAnimation(.spring(response: 0.38, dampingFraction: 0.84)) {
                            scrollProxy.scrollTo("productHero.cardTop", anchor: .top)
                        }
                    } label: {
                        HStack(spacing: 5) {
                            CoolinarIconView(icon: .chevronUp, size: CoolinarIconSize.micro)
                            Text("КБЖУ продукта")
                                .font(.caption.weight(.medium))
                        }
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 2)
                    }
                    .buttonStyle(.plain)
                    .opacity(Double(max(0, 1 - progress * 3.2)))
                }

                NutritionSummaryCard(
                    title: product.baseUnit == .milliliter ? "КБЖУ на 100 мл" : "КБЖУ на 100 г",
                    macros: NutritionMacros(
                        calories: product.caloriesPer100 ?? 0,
                        protein: product.proteinPer100 ?? 0,
                        fat: product.fatPer100 ?? 0,
                        carbs: product.carbsPer100 ?? 0
                    ),
                    footerNote: product.baseUnit == .piece
                        ? product.gramsPerPiece.map { "Средний вес 1 шт ≈ \(Int($0.rounded())) г" }
                        : nil,
                    compact: true
                )
            }
        }
        .coolinarKeyboardDismissable()
    }

    private var customTextForm: some View {
        Form {
            Section("Название позиции") {
                TextField("Например: Губки для посуды", text: $customName)
            }
            Section {
                Button {
                    Task {
                        await onAddCustomText(customName)
                        dismiss()
                    }
                } label: {
                    Text("Добавить")
                        .frame(maxWidth: .infinity)
                        .fontWeight(.semibold)
                        .foregroundStyle(sectionAccent.foreground)
                }
                .disabled(customName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .buttonStyle(.borderedProminent)
                .tint(sectionAccent.accent)
            }
        }
    }
}
