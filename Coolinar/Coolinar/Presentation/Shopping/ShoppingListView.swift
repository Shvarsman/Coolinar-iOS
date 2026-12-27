import SwiftUI

struct ShoppingListView: View {
    @Environment(AppDependencies.self) private var dependencies
    @State private var viewModel: ShoppingListViewModel
    @State private var activeRequirement: ShoppingRequirement?
    @State private var isShowingAddManual = false
    @State private var isShowingReceiptScanner = false
    @State private var shareSheetPayload: SharePayloadItem?
    @State private var copiedToastText: String?

    init(dependencies: AppDependencies) {
        _viewModel = State(initialValue: ShoppingListViewModel(dependencies: dependencies))
    }

    var body: some View {
        Group {
            if isCompletelyEmpty {
                ContentUnavailableView(
                    "Список покупок пуст",
                    systemImage: "cart",
                    description: Text("Когда вы запланируете блюда в меню, недостающие продукты появятся здесь автоматически.")
                )
            } else {
                List {
                    if !uncheckedRequirements.isEmpty {
                        Section {
                            ForEach(uncheckedRequirements) { req in
                                requirementRow(req)
                            }
                        } header: {
                            HStack {
                                Text("Нужно купить")
                                Spacer()
                                if viewModel.calculation.estimatedTotalCost > 0 {
                                    Text("План: ~\(StorePriceEngine.formatAmount(viewModel.calculation.estimatedTotalCost))")
                                        .font(.caption.weight(.medium))
                                        .foregroundStyle(CoolinarTheme.olive)
                                        .accessibilityIdentifier("shopping.estimatedTotalLabel")
                                }
                            }
                        }
                    }

                    if !uncheckedManualItems.isEmpty {
                        Section {
                            ForEach(uncheckedManualItems) { item in
                                manualRow(item)
                            }
                        } header: {
                            HStack {
                                Text("Добавлено вручную")
                                Spacer()
                                if viewModel.manualEstimatedTotalCost > 0 {
                                    Text("План: ~\(StorePriceEngine.formatAmount(viewModel.manualEstimatedTotalCost))")
                                        .font(.caption.weight(.medium))
                                        .foregroundStyle(CoolinarTheme.olive)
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
                                    Label(
                                        viewModel.hasCheckedCatalogProducts ? "В запасы" : "Убрать",
                                        systemImage: viewModel.hasCheckedCatalogProducts ? "arrow.right.circle.fill" : "trash"
                                    )
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.white)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(CoolinarTheme.olive, in: Capsule())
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
                            Label("Средняя по всем", systemImage: "checkmark")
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
                                    Label(store.name, systemImage: "checkmark")
                                } else {
                                    Text(store.name)
                                }
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "storefront")
                        Text(viewModel.preferredStore?.name ?? "Все магазины")
                            .lineLimit(1)
                    }
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(CoolinarTheme.olive)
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
                            Label("Текст (без цен)", systemImage: "text.alignleft")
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
                            Label("PDF с иконками (без цен)", systemImage: "doc.richtext")
                        }
                        .accessibilityIdentifier("shopping.sharePDFNoPricesButton")

                        Button {
                            let text = ShareFormatter.formatShoppingText(
                                payload: currentShoppingSharePayload,
                                includePrices: false
                            )
                            UIPasteboard.general.string = text
                            showCopiedToast("Список скопирован")
                        } label: {
                            Label("Скопировать (без цен)", systemImage: "doc.on.doc")
                        }
                        .accessibilityIdentifier("shopping.copyNoPricesButton")
                    }

                    Section("С ценами") {
                        Button {
                            let text = ShareFormatter.formatShoppingText(
                                payload: currentShoppingSharePayload,
                                includePrices: true
                            )
                            shareSheetPayload = SharePayloadItem(items: [text])
                        } label: {
                            Label("Текст (с ценами)", systemImage: "text.alignleft")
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
                            Label("PDF с иконками (с ценами)", systemImage: "doc.richtext")
                        }
                        .accessibilityIdentifier("shopping.sharePDFWithPricesButton")

                        Button {
                            let text = ShareFormatter.formatShoppingText(
                                payload: currentShoppingSharePayload,
                                includePrices: true
                            )
                            UIPasteboard.general.string = text
                            showCopiedToast("Список скопирован")
                        } label: {
                            Label("Скопировать (с ценами)", systemImage: "doc.on.doc")
                        }
                        .accessibilityIdentifier("shopping.copyWithPricesButton")
                    }
                } label: {
                    Image(systemName: "square.and.arrow.up")
                }
                .disabled(currentShoppingSharePayload.isEmpty)
                .accessibilityLabel("Поделиться списком")
                .accessibilityIdentifier("shopping.shareMenu")
            }

            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    isShowingReceiptScanner = true
                } label: {
                    Image(systemName: "doc.text.viewfinder")
                        .foregroundStyle(CoolinarTheme.ocean)
                }
                .accessibilityLabel("Сканировать чек")
                .accessibilityIdentifier("shopping.scanReceiptButton")
            }

            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    isShowingAddManual = true
                } label: {
                    Image(systemName: "plus")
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
                existingPending: viewModel.checkedRequirements[req.id]
            ) { qtyInBase, totalPrice in
                viewModel.markRequirementPurchased(
                    product: req.product,
                    variantID: req.variant?.id,
                    quantityInBaseUnit: qtyInBase,
                    totalPrice: totalPrice
                )
            }
            .id(req.id)
        }
        .sheet(isPresented: $isShowingAddManual) {
            ShoppingProductPickerSheet(
                products: viewModel.allProducts,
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
        .overlay(alignment: .bottom) {
            if let toast = copiedToastText {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(CoolinarTheme.olive)
                    Text(toast)
                        .font(.subheadline.weight(.semibold))
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(.regularMaterial, in: Capsule())
                .shadow(color: Color.black.opacity(0.12), radius: 8, y: 4)
                .padding(.bottom, 20)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("share.copiedToast")
            }
        }
        .animation(.snappy, value: copiedToastText)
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

    private func showCopiedToast(_ message: String) {
        copiedToastText = message
        Task {
            try? await Task.sleep(for: .seconds(3.5))
            if copiedToastText == message {
                copiedToastText = nil
            }
        }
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
                Image(systemName: isChecked ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isChecked ? CoolinarTheme.olive : .secondary)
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
                        .foregroundStyle(CoolinarTheme.olive)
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
                    Image(systemName: "pencil")
                        .font(.caption)
                        .foregroundStyle(CoolinarTheme.olive)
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
                Image(systemName: item.isPurchased ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(item.isPurchased ? CoolinarTheme.olive : .secondary)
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
                Label("Удалить", systemImage: "trash")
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
    @Environment(\.dismiss) private var dismiss

    let products: [Product]
    let onAddProduct: (Product, Double, MeasurementUnit) async -> Void
    let onAddCustomText: (String) async -> Void

    @State private var searchText = ""
    @State private var selectedCategory: ProductCategory?
    @State private var selectedProduct: Product?
    @State private var quantityValue: Double = 500
    @State private var selectedUnit: MeasurementUnit = .gram

    @State private var isCreatingCustomText = false
    @State private var customName = ""

    private var filteredProducts: [Product] {
        products.filter { product in
            let matchesCat = selectedCategory == nil || product.category == selectedCategory
            let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
            let matchesSearch = q.isEmpty ||
                product.name.matchesCoolinarSearch(q) ||
                (product.nameEn?.matchesCoolinarSearch(q) == true)
            return matchesCat && matchesSearch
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

    private var navigationTitle: String {
        if selectedProduct != nil { return "" }
        if isCreatingCustomText { return "Своя позиция" }
        return "Добавить в покупки"
    }

    var body: some View {
        NavigationStack {
            Group {
                if let product = selectedProduct {
                    productQuantityCard(for: product)
                } else if isCreatingCustomText {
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
                    Button(selectedProduct != nil || isCreatingCustomText ? "Назад" : "Закрыть") {
                        if selectedProduct != nil {
                            selectedProduct = nil
                        } else if isCreatingCustomText {
                            isCreatingCustomText = false
                        } else {
                            dismiss()
                        }
                    }
                    .foregroundStyle(.primary)
                }

                if selectedProduct == nil && !isCreatingCustomText {
                    DefaultToolbarItem(kind: .search, placement: .bottomBar)
                    ToolbarSpacer(.flexible, placement: .bottomBar)
                    ToolbarItem(placement: .bottomBar) {
                        Button {
                            customName = searchText
                            isCreatingCustomText = true
                        } label: {
                            Image(systemName: "plus")
                        }
                        .accessibilityLabel("Добавить свою позицию текстом")
                    }
                }
            }
        }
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
                        quantityValue = product.baseUnit == .piece ? 1 : (selectedUnit == .kilogram || selectedUnit == .liter ? 0.5 : 500)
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

    private func productQuantityCard(for product: Product) -> some View {
        let availableUnits: [MeasurementUnit] = switch product.baseUnit {
        case .gram: [.gram, .kilogram]
        case .milliliter: [.milliliter, .liter]
        case .piece: [.piece]
        }

        return ScrollView {
            VStack(spacing: 16) {
                VStack(spacing: 12) {
                    ProductIconView(iconName: product.iconName, category: product.category, size: 96)

                    Text(product.name)
                        .font(.title2.weight(.semibold))
                        .multilineTextAlignment(.center)

                    Text(product.category.localizedTitle)
                        .font(.subheadline)
                        .foregroundStyle(CoolinarTheme.olive)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 4)
                        .background(CoolinarTheme.olive.opacity(0.12), in: Capsule())
                }
                .padding(.top, 8)

                VStack(spacing: 16) {
                    Text("Нужно купить")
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
                                .font(.system(size: 34, weight: .bold))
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
                            if (oldUnit == .gram && newUnit == .kilogram) || (oldUnit == .milliliter && newUnit == .liter) {
                                quantityValue = quantityValue / 1000
                            } else if (oldUnit == .kilogram && newUnit == .gram) || (oldUnit == .liter && newUnit == .milliliter) {
                                quantityValue = quantityValue * 1000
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
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(CoolinarTheme.olive, in: Capsule())
                }
                .buttonStyle(.plain)
            }
            .padding()
        }
        .background(CoolinarTheme.warmBackground)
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
                        .foregroundStyle(.white)
                }
                .disabled(customName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .buttonStyle(.borderedProminent)
                .tint(CoolinarTheme.olive)
            }
        }
    }
}
