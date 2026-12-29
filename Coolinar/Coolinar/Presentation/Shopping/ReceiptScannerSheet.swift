import PhotosUI
import SwiftUI
import UIKit

struct ReceiptScannerSheet: View {
    @Environment(\.coolinarAccent) private var sectionAccent
    @Environment(\.dismiss) private var dismiss

    let dependencies: AppDependencies
    let onDidImport: () async -> Void

    @State private var allProducts: [Product] = []
    @State private var allVariants: [ProductVariant] = []
    @State private var variantsByProductID: [UUID: [ProductVariant]] = [:]
    @State private var productsByID: [UUID: Product] = [:]
    @State private var variantsByID: [UUID: ProductVariant] = [:]
    @State private var stores: [Store] = []
    @State private var fridgeItems: [FridgeItem] = []

    @State private var rawText = ""
    @State private var selectedPhotoItem: PhotosPickerItem?
    @State private var isShowingCamera = false
    @State private var isRecognizing = false
    @State private var isSaving = false

    @State private var draft: ParsedReceiptDraft?
    @State private var selectedStoreID: UUID?
    @State private var receiptDate = Date()
    @State private var editableItems: [ParsedReceiptItem] = []
    @State private var editingItemID: UUID?
    @State private var errorMessage: String?
    @FocusState private var isRawTextFocused: Bool

    private var includedMatchedCount: Int {
        editableItems.filter { $0.isIncluded && $0.matchedProductID != nil && $0.quantityInBaseUnit > 0 }.count
    }

    private var includedTotalAmount: Double {
        editableItems
            .filter { $0.isIncluded && $0.matchedProductID != nil && $0.quantityInBaseUnit > 0 }
            .reduce(0) { $0 + $1.totalPrice }
    }

    private var isCameraAvailable: Bool {
        UIImagePickerController.isSourceTypeAvailable(.camera)
    }

    var body: some View {
        NavigationStack {
            Group {
                if draft == nil {
                    inputStepView
                } else {
                    previewStepView
                }
            }
            .background(CoolinarTheme.warmBackground)
            .navigationTitle(draft == nil ? "Сканер чека" : "Проверка чека")
            .navigationBarTitleDisplayMode(.inline)
            .coolinarKeyboardDismissable()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(draft == nil ? "Закрыть" : "Назад") {
                        if draft != nil {
                            draft = nil
                        } else {
                            dismiss()
                        }
                    }
                    .foregroundStyle(.primary)
                }
            }
            .task {
                await loadReferenceData()
            }
            .onChange(of: selectedPhotoItem) { _, newItem in
                guard let newItem else { return }
                Task { await handlePickedPhoto(newItem) }
            }
            .sheet(isPresented: $isShowingCamera) {
                ReceiptCameraPicker { image in
                    Task { await runOCR(on: image) }
                }
                .ignoresSafeArea()
            }
            .sheet(isPresented: Binding(
                get: { editingItemID != nil },
                set: { if !$0 { editingItemID = nil } }
            )) {
                if let itemID = editingItemID,
                   let idx = editableItems.firstIndex(where: { $0.id == itemID }) {
                    ReceiptItemMatcherSheet(
                        itemName: editableItems[idx].parsedName,
                        products: allProducts,
                        variantsByProductID: variantsByProductID,
                        initialProductID: editableItems[idx].matchedProductID,
                        initialVariantID: editableItems[idx].matchedVariantID
                    ) { productID, variantID in
                        editableItems[idx].matchedProductID = productID
                        editableItems[idx].matchedVariantID = variantID
                        editableItems[idx].confidence = 1.0
                        if productID != nil {
                            editableItems[idx].isIncluded = true
                        }
                        if let productID, let product = productsByID[productID] {
                            editableItems[idx].displayUnit = product.defaultDisplayUnit
                        }
                    }
                }
            }
            .alert("Ошибка", isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("ОК", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
        }
    }

    // MARK: - Шаг 1: Фото / Галерея / Текст чека

    private var inputStepView: some View {
        ScrollViewReader { scrollProxy in
            ScrollView {
                VStack(spacing: 16) {
                VStack(spacing: 10) {
                    CoolinarIconView(icon: .scan, size: CoolinarIconSize.toolbar)
                        .font(.system(size: 44))
                        .foregroundStyle(.primary)

                    Text("Офлайн-распознавание чеков")
                        .font(.headline)

                    Text("Фото распознаётся прямо на iPhone через Apple Vision. Позиции попадут в Запасы, бюджет и цены выбранного магазина.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .padding(.top, 8)

                VStack(spacing: 10) {
                    Button {
                        isShowingCamera = true
                    } label: {
                        CoolinarLabel("Сфотографировать чек", icon: .camera, size: CoolinarIconSize.control)
                            .font(.body.weight(.semibold))
                            .foregroundStyle(sectionAccent.foreground)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(sectionAccent.accent)
                    .disabled(!isCameraAvailable || isRecognizing)
                    .accessibilityIdentifier("receiptScanner.cameraButton")

                    if !isCameraAvailable {
                        Text("Камера доступна на физическом iPhone. Используйте галерею или вставьте текст ниже.")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }

                    PhotosPicker(selection: $selectedPhotoItem, matching: .images) {
                        CoolinarLabel("Выбрать фото из галереи", icon: .photoPlus, size: CoolinarIconSize.control)
                            .font(.body.weight(.medium))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(CoolinarTheme.neutralSoft, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                            .foregroundStyle(.primary)
                    }
                    .disabled(isRecognizing)
                    .accessibilityIdentifier("receiptScanner.galleryButton")
                }
                .coolinarCardStyle()

                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text("Текст чека (вручную или из буфера)")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button("Вставить") {
                            if let text = UIPasteboard.general.string {
                                rawText = text
                            }
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.primary)
                    }

                    TextEditor(text: $rawText)
                        .frame(minHeight: 140)
                        .scrollContentBackground(.hidden)
                        .padding(8)
                        .background(Color(uiColor: .tertiarySystemFill).opacity(0.55), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .font(.subheadline.monospaced())
                        .focused($isRawTextFocused)
                        .accessibilityIdentifier("receiptScanner.rawTextEditor")

                    Button {
                        parseRawText(rawText)
                    } label: {
                        HStack {
                            if isRecognizing {
                                ProgressView()
                                    .tint(sectionAccent.foreground)
                                    .controlSize(.small)
                            }
                            Text(isRecognizing ? "Распознавание…" : "Распознать текст")
                                .font(.body.weight(.semibold))
                        }
                        .foregroundStyle(sectionAccent.foreground)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(sectionAccent.accent)
                    .disabled(rawText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || isRecognizing)
                    .accessibilityIdentifier("receiptScanner.parseTextButton")
                }
                .coolinarCardStyle()
                .id("receiptTextCard")
            }
            .padding()
        }
        .scrollDismissesKeyboard(.interactively)
        .onChange(of: isRawTextFocused) { _, focused in
            guard focused else { return }
            Task {
                try? await Task.sleep(for: .milliseconds(180))
                withAnimation(.easeOut(duration: 0.25)) {
                    scrollProxy.scrollTo("receiptTextCard", anchor: .center)
                }
            }
        }
        }
    }

    // MARK: - Шаг 2: Предпросмотр и подтверждение позиций

    private var previewStepView: some View {
        VStack(spacing: 0) {
            List {
                Section("Магазин и дата") {
                    Picker("Магазин", selection: $selectedStoreID) {
                        Text("Не указывать").tag(UUID?.none)
                        ForEach(stores) { store in
                            Text(store.name).tag(UUID?.some(store.id))
                        }
                    }
                    .accessibilityIdentifier("receiptScanner.storePicker")

                    if let detectedName = draft?.detectedStoreName {
                        HStack {
                            CoolinarIconView(icon: .sealCheck, size: CoolinarIconSize.toolbar)
                                .foregroundStyle(CoolinarTheme.positive)
                            Text("Определён по чеку: \(detectedName)")
                                .font(.caption)
                                .foregroundStyle(CoolinarTheme.positive)
                        }
                        .accessibilityIdentifier("receiptScanner.detectedStoreLabel")
                    }

                    DatePicker("Дата чека", selection: $receiptDate, displayedComponents: .date)
                }

                Section {
                    if editableItems.isEmpty {
                        Text("Не удалось выделить позиции с ценой. Вернитесь назад и проверьте текст чека.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach($editableItems) { $item in
                            receiptItemRow($item)
                        }
                    }
                } header: {
                    HStack {
                        Text("Позиции (\(includedMatchedCount) из \(editableItems.count))")
                        Spacer()
                        if let total = draft?.detectedTotal {
                            Text("Чек: \(StorePriceEngine.formatAmount(total))")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)

            VStack(spacing: 10) {
                HStack {
                    Text("К сохранению (\(includedMatchedCount) поз.)")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text(StorePriceEngine.formatAmount(includedTotalAmount))
                        .font(.title3.weight(.bold))
                        .foregroundStyle(.primary)
                }

                Button {
                    Task { await commitReceipt() }
                } label: {
                    HStack {
                        if isSaving {
                            ProgressView()
                                .tint(sectionAccent.foreground)
                                .controlSize(.small)
                        }
                        Text("Сохранить в запасы и цены")
                            .font(.body.weight(.semibold))
                    }
                    .foregroundStyle(sectionAccent.foreground)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
                }
                .buttonStyle(.borderedProminent)
                .tint(sectionAccent.accent)
                .disabled(includedMatchedCount == 0 || isSaving)
                .accessibilityIdentifier("receiptScanner.confirmButton")
            }
            .padding()
            .background(.regularMaterial)
        }
    }

    private func receiptItemRow(_ item: Binding<ParsedReceiptItem>) -> some View {
        let current = item.wrappedValue
        let matchedProduct = current.matchedProductID.flatMap { productsByID[$0] }
        let matchedVariant = current.matchedVariantID.flatMap { variantsByID[$0] }

        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 10) {
                Button {
                    item.isIncluded.wrappedValue.toggle()
                } label: {
                    CoolinarIconView(icon: current.isIncluded ? .checkmarkCircle : .circle, size: CoolinarIconSize.toolbar)
                        .font(.title3)
                        .foregroundStyle(current.isIncluded ? CoolinarTheme.positive : .secondary)
                }
                .buttonStyle(.plain)

                VStack(alignment: .leading, spacing: 2) {
                    Text(current.parsedName)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(current.isIncluded ? .primary : .secondary)
                    Text(current.rawLine)
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                }

                Spacer()

                if current.confidence >= 0.99 {
                    Text("Алиас")
                        .font(.caption2.weight(.semibold))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(CoolinarTheme.positive.opacity(0.14), in: Capsule())
                        .foregroundStyle(CoolinarTheme.positive)
                }
            }

            Button {
                editingItemID = current.id
            } label: {
                HStack(spacing: 8) {
                    if let product = matchedProduct {
                        ProductIconView(iconName: product.iconName, category: product.category, size: 24)
                        Text(matchedVariant.map { "\(product.name) · \($0.name)" } ?? product.name)
                            .font(.subheadline)
                            .foregroundStyle(.primary)
                    } else {
                        CoolinarIconView(icon: .link, size: CoolinarIconSize.control)
                            .foregroundStyle(CoolinarTheme.warning)
                        Text("Выбрать продукт из каталога")
                            .font(.subheadline)
                            .foregroundStyle(CoolinarTheme.warning)
                    }
                    Spacer()
                    CoolinarIconView(icon: .chevronRight, size: CoolinarIconSize.micro)
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Color(uiColor: .tertiarySystemFill).opacity(0.55), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
            .buttonStyle(.plain)

            HStack(spacing: 12) {
                HStack(spacing: 4) {
                    Text("Кол-во:")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    TextField(
                        "0",
                        value: Binding(
                            get: {
                                if let product = matchedProduct {
                                    return UnitConverter.fromBaseUnit(
                                        quantity: current.quantityInBaseUnit,
                                        baseUnit: product.baseUnit,
                                        to: current.displayUnit
                                    ) ?? current.quantityInBaseUnit
                                }
                                return current.quantityInBaseUnit
                            },
                            set: { newDisplay in
                                if let product = matchedProduct,
                                   let base = UnitConverter.toBaseUnit(
                                       quantity: max(0, newDisplay),
                                       from: current.displayUnit,
                                       expectedBaseUnit: product.baseUnit
                                   ) {
                                    item.quantityInBaseUnit.wrappedValue = base
                                } else {
                                    item.quantityInBaseUnit.wrappedValue = max(0, newDisplay)
                                }
                            }
                        ),
                        format: .number.precision(.fractionLength(0...2))
                    )
                    .keyboardType(.decimalPad)
                    .font(.subheadline.weight(.medium))
                    .frame(width: 56)
                    .textFieldStyle(.roundedBorder)
                    Text(current.displayUnit.localizedShortTitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                HStack(spacing: 4) {
                    TextField(
                        "0",
                        value: item.totalPrice,
                        format: .number.precision(.fractionLength(0...2))
                    )
                    .keyboardType(.decimalPad)
                    .font(.subheadline.weight(.semibold))
                    .multilineTextAlignment(.trailing)
                    .frame(width: 68)
                    .textFieldStyle(.roundedBorder)
                    Text(CoolinarCurrency.currentSymbol)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            if let product = matchedProduct, let perBase = current.pricePerBaseUnit {
                Text("Цена за ед.: \(StorePriceEngine.formatStandardPrice(perBase, baseUnit: product.baseUnit))")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }

    // MARK: - Data & OCR Actions

    private func loadReferenceData() async {
        let hid = dependencies.currentHouseholdID
        do {
            async let productsTask = dependencies.productRepository.fetchAll(householdID: hid)
            async let variantsTask = dependencies.productVariantRepository.fetchAll(householdID: hid)
            async let storesTask = dependencies.storeRepository.fetchAll()
            async let fridgeTask = dependencies.fridgeRepository.fetchAll(householdID: hid)
            async let settingsTask = dependencies.plannerSettingsRepository.fetch(householdID: hid)

            let (products, variants, loadedStores, fridge, settings) = try await (
                productsTask, variantsTask, storesTask, fridgeTask, settingsTask
            )
            self.allProducts = products
            self.allVariants = variants
            self.productsByID = Dictionary(uniqueKeysWithValues: products.map { ($0.id, $0) })
            self.variantsByID = Dictionary(uniqueKeysWithValues: variants.map { ($0.id, $0) })
            self.variantsByProductID = Dictionary(grouping: variants, by: \.productID)
            self.stores = loadedStores
            self.fridgeItems = fridge
            if self.selectedStoreID == nil {
                self.selectedStoreID = settings.preferredStoreID
            }
        } catch {
            errorMessage = "Не удалось загрузить каталог: \(error.localizedDescription)"
        }
    }

    private func handlePickedPhoto(_ pickerItem: PhotosPickerItem) async {
        defer { selectedPhotoItem = nil }
        isRecognizing = true
        defer { isRecognizing = false }
        do {
            guard let data = try await pickerItem.loadTransferable(type: Data.self),
                  let image = UIImage(data: data) else {
                throw ReceiptOCRError.invalidImage
            }
            let text = try await ReceiptOCRService.recognizeText(from: image)
            rawText = text
            parseRawText(text)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func runOCR(on image: UIImage) async {
        isRecognizing = true
        defer { isRecognizing = false }
        do {
            let text = try await ReceiptOCRService.recognizeText(from: image)
            rawText = text
            parseRawText(text)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func parseRawText(_ text: String) {
        let parsed = ReceiptTextParser.parse(
            text,
            products: allProducts,
            variants: allVariants,
            stores: stores
        )
        self.draft = parsed
        self.editableItems = parsed.items
        if let detectedStoreID = parsed.detectedStoreID {
            self.selectedStoreID = detectedStoreID
        }
        if let detectedDate = parsed.detectedDate {
            self.receiptDate = detectedDate
        }
    }

    private func commitReceipt() async {
        isSaving = true
        defer { isSaving = false }

        let plan = ReceiptTextParser.buildCommitPlan(
            householdID: dependencies.currentHouseholdID,
            storeID: selectedStoreID,
            receiptDate: receiptDate,
            items: editableItems,
            productsByID: productsByID,
            variantsByID: variantsByID,
            existingFridgeItems: fridgeItems
        )

        do {
            if !plan.updatedFridgeItems.isEmpty {
                try await dependencies.fridgeRepository.upsertBatch(plan.updatedFridgeItems)
            }
            for record in plan.purchaseRecords {
                try await dependencies.purchaseHistoryRepository.recordPurchase(record)
            }
            if !plan.storePrices.isEmpty {
                try await dependencies.storePriceRepository.upsertBatch(plan.storePrices)
            }
            for variant in plan.updatedVariants {
                try await dependencies.productVariantRepository.save(variant)
            }
            await dependencies.rescheduleExpirationNotifications()
            await onDidImport()
            dismiss()
        } catch {
            errorMessage = "Не удалось сохранить чек: \(error.localizedDescription)"
        }
    }
}

// MARK: - Пикер сопоставления позиции чека

private struct ReceiptItemMatcherSheet: View {
    @Environment(\.coolinarAccent) private var sectionAccent
    @Environment(\.dismiss) private var dismiss

    let itemName: String
    let products: [Product]
    let variantsByProductID: [UUID: [ProductVariant]]
    let initialProductID: UUID?
    let initialVariantID: UUID?
    let onSelect: (UUID?, UUID?) -> Void

    @State private var searchText = ""
    @State private var selectedProduct: Product?
    @State private var selectedVariantID: UUID?

    init(
        itemName: String,
        products: [Product],
        variantsByProductID: [UUID: [ProductVariant]],
        initialProductID: UUID?,
        initialVariantID: UUID?,
        onSelect: @escaping (UUID?, UUID?) -> Void
    ) {
        self.itemName = itemName
        self.products = products
        self.variantsByProductID = variantsByProductID
        self.initialProductID = initialProductID
        self.initialVariantID = initialVariantID
        self.onSelect = onSelect
        _selectedProduct = State(initialValue: initialProductID.flatMap { id in products.first { $0.id == id } })
        _selectedVariantID = State(initialValue: initialVariantID)
    }

    private var filteredProducts: [Product] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return products }
        return products.filter {
            $0.name.matchesCoolinarSearch(q) ||
            ($0.nameEn?.matchesCoolinarSearch(q) == true)
        }
    }

    var body: some View {
        NavigationStack {
            List {
                Section("Строка чека") {
                    Text(itemName)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                if let product = selectedProduct,
                   let variants = variantsByProductID[product.id],
                   !variants.isEmpty {
                    Section("Разновидность для «\(product.name)»") {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                chip(title: "Обычный", isSelected: selectedVariantID == nil) {
                                    selectedVariantID = nil
                                }
                                ForEach(variants) { variant in
                                    chip(title: variant.name, isSelected: selectedVariantID == variant.id) {
                                        selectedVariantID = variant.id
                                    }
                                }
                            }
                            .padding(.vertical, 4)
                        }
                    }
                }

                Section("Каталог продуктов") {
                    ForEach(filteredProducts) { product in
                        Button {
                            selectedProduct = product
                            selectedVariantID = nil
                        } label: {
                            HStack(spacing: 10) {
                                ProductIconView(iconName: product.iconName, category: product.category, size: 28)
                                Text(product.name)
                                    .foregroundStyle(.primary)
                                Spacer()
                                if selectedProduct?.id == product.id {
                                    CoolinarIconView(icon: .checkmark, size: CoolinarIconSize.inline)
                                        .foregroundStyle(CoolinarTheme.positive)
                                }
                            }
                        }
                    }
                }
            }
            .searchable(text: $searchText, prompt: "Поиск продукта")
            .navigationTitle("Сопоставление")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Готово") {
                        onSelect(selectedProduct?.id, selectedVariantID)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
    }

    private func chip(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.caption.weight(isSelected ? .semibold : .regular))
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(isSelected ? sectionAccent.accent : CoolinarTheme.neutralSoft, in: Capsule())
                .foregroundStyle(isSelected ? sectionAccent.foreground : .primary)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Камера (UIImagePickerController)

private struct ReceiptCameraPicker: UIViewControllerRepresentable {
    @Environment(\.dismiss) private var dismiss
    let onCapture: (UIImage) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .camera
        picker.delegate = context.coordinator
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    final class Coordinator: NSObject, UINavigationControllerDelegate, UIImagePickerControllerDelegate {
        let parent: ReceiptCameraPicker

        init(parent: ReceiptCameraPicker) {
            self.parent = parent
        }

        func imagePickerController(
            _ picker: UIImagePickerController,
            didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]
        ) {
            if let image = info[.originalImage] as? UIImage {
                parent.onCapture(image)
            }
            parent.dismiss()
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            parent.dismiss()
        }
    }
}
