import PhotosUI
import SwiftUI

struct RecipeEditorView: View {
    @Environment(\.dismiss) private var dismiss

    let householdID: UUID
    let existingRecipe: Recipe?
    let products: [Product]
    let fridgeProductIDs: Set<UUID>
    let onSave: (Recipe) async -> Void

    @State private var title: String
    @State private var descriptionText: String
    @State private var category: RecipeCategory
    @State private var difficulty: RecipeDifficulty
    @State private var cookingMethod: CookingMethod?
    @State private var prepTimeText: String
    @State private var baseServings: Int
    @State private var ingredients: [RecipeIngredient]
    @State private var steps: [RecipeStep]
    @State private var coverImagePath: String?

    @State private var isShowingIngredientPicker = false
    @State private var isShowingCategoryPicker = false
    @State private var isShowingCookingMethodPicker = false
    @State private var newStepText = ""
    @State private var isShowingTimerPicker = false
    @State private var editingTimerStepID: UUID?
    @State private var editingTimerMinutes = 5
    @State private var coverPickerItem: PhotosPickerItem?
    @State private var stepPhotoPickerItems: [PhotosPickerItem] = []

    init(
        householdID: UUID,
        existingRecipe: Recipe?,
        products: [Product],
        fridgeProductIDs: Set<UUID> = [],
        onSave: @escaping (Recipe) async -> Void
    ) {
        self.householdID = householdID
        self.existingRecipe = existingRecipe
        self.products = products
        self.fridgeProductIDs = fridgeProductIDs
        self.onSave = onSave

        _title = State(initialValue: existingRecipe?.title ?? "")
        _descriptionText = State(initialValue: existingRecipe?.descriptionText ?? "")
        _category = State(initialValue: existingRecipe?.category ?? .mainMeat)
        _difficulty = State(initialValue: existingRecipe?.difficulty ?? .easy)
        _cookingMethod = State(initialValue: existingRecipe?.cookingMethod)
        _prepTimeText = State(initialValue: existingRecipe?.prepTimeMinutes.map(String.init) ?? "")
        _baseServings = State(initialValue: existingRecipe?.baseServings ?? 2)
        _ingredients = State(initialValue: existingRecipe?.ingredients ?? [])
        _steps = State(initialValue: existingRecipe?.steps ?? [])
        _coverImagePath = State(initialValue: existingRecipe?.imagePath)
    }

    private var productsByID: [UUID: Product] {
        Dictionary(uniqueKeysWithValues: products.map { ($0.id, $0) })
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Обложка") {
                    if let coverImagePath, RecipeImageStorage.loadImage(at: coverImagePath) != nil {
                        VStack(alignment: .leading, spacing: 10) {
                            RecipeImageView(path: coverImagePath, contentMode: .fill)
                                .frame(maxWidth: .infinity)
                                .frame(height: 180)
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                            HStack {
                                PhotosPicker(selection: $coverPickerItem, matching: .images) {
                                    Label("Заменить фото", systemImage: "photo")
                                        .foregroundStyle(CoolinarTheme.olive)
                                }
                                .buttonStyle(.plain)

                                Spacer()

                                Button(role: .destructive) {
                                    RecipeImageStorage.deleteImage(at: coverImagePath)
                                    self.coverImagePath = nil
                                } label: {
                                    Label("Удалить", systemImage: "trash")
                                }
                                .buttonStyle(.plain)
                            }
                            .font(.subheadline)
                        }
                        .padding(.vertical, 4)
                    } else {
                        PhotosPicker(selection: $coverPickerItem, matching: .images) {
                            Label("Добавить обложку рецепта", systemImage: "photo.badge.plus")
                                .foregroundStyle(CoolinarTheme.olive)
                        }
                    }
                }

                Section("Основное") {
                    TextField("Название рецепта", text: $title)
                    TextField("Краткое описание (необязательно)", text: $descriptionText)
                    Button {
                        isShowingCategoryPicker = true
                    } label: {
                        HStack(spacing: 10) {
                            Text("Категория")
                                .foregroundStyle(.primary)
                            Spacer()
                            if let catImg = UIImage(named: category.iconAssetName) {
                                Image(uiImage: catImg)
                                    .resizable()
                                    .scaledToFit()
                                    .frame(width: 22, height: 22)
                            }
                            Text(category.localizedTitle)
                                .foregroundStyle(.secondary)
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.tertiary)
                        }
                    }
                    .buttonStyle(.plain)
                    Picker("Сложность", selection: $difficulty) {
                        ForEach(RecipeDifficulty.allCases, id: \.self) { diff in
                            Text(diff.localizedTitle).tag(diff)
                        }
                    }
                    Button {
                        isShowingCookingMethodPicker = true
                    } label: {
                        HStack(spacing: 10) {
                            Text("Способ готовки")
                                .foregroundStyle(.primary)
                            Spacer()
                            if let method = cookingMethod {
                                if let img = UIImage(named: method.iconAssetName) {
                                    Image(uiImage: img)
                                        .resizable()
                                        .scaledToFit()
                                        .frame(width: 22, height: 22)
                                }
                                Text(method.localizedTitle)
                                    .foregroundStyle(.secondary)
                            } else {
                                Text("Выбрать на кухне")
                                    .foregroundStyle(.secondary)
                            }
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.tertiary)
                        }
                    }
                    .buttonStyle(.plain)
                    HStack {
                        Text("Время, мин")
                        Spacer()
                        TextField("30", text: $prepTimeText)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 80)
                    }
                    Stepper("Базовых порций: \(baseServings)", value: $baseServings, in: 1...20)
                }

                Section("Ингредиенты") {
                    ForEach(ingredients) { ing in
                        if let product = productsByID[ing.productID] {
                            HStack(spacing: 10) {
                                ProductIconView(iconName: product.iconName, category: product.category, size: 28)
                                Text(product.name)
                                Spacer()
                                Text(ing.unit.isExact ? "\(formatNum(ing.quantity)) \(ing.unit.localizedShortTitle)" : ing.unit.localizedShortTitle)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .onDelete { offsets in
                        ingredients.remove(atOffsets: offsets)
                    }

                    Button {
                        isShowingIngredientPicker = true
                    } label: {
                        Label("Добавить ингредиент", systemImage: "plus.circle.fill")
                            .foregroundStyle(CoolinarTheme.olive)
                    }
                }

                Section {
                    let indexed = indexedEditorSteps()
                    ForEach(indexed, id: \.step.id) { entry in
                        let step = entry.step
                        if step.kind == .image {
                            ZStack(alignment: .topTrailing) {
                                RecipeImageView(path: step.imagePath, contentMode: .fill)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 160)
                                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                                Button {
                                    RecipeImageStorage.deleteImage(at: step.imagePath)
                                    steps.removeAll { $0.id == step.id }
                                    renumberSteps()
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .font(.title3)
                                        .symbolRenderingMode(.palette)
                                        .foregroundStyle(.white, Color.black.opacity(0.6))
                                        .padding(8)
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.vertical, 4)
                        } else if step.kind == .timer {
                            let minutes = max(1, (step.timerSeconds ?? 300) / 60)
                            Button {
                                editingTimerStepID = step.id
                                editingTimerMinutes = minutes
                                isShowingTimerPicker = true
                            } label: {
                                HStack(spacing: 12) {
                                    Image(systemName: "timer")
                                        .foregroundStyle(CoolinarTheme.olive)
                                    Text("Таймер")
                                        .foregroundStyle(.primary)
                                    Spacer()
                                    Text(String(format: "%02d:00", minutes))
                                        .font(.title3.weight(.semibold).monospacedDigit())
                                        .foregroundStyle(CoolinarTheme.olive)
                                }
                                .padding(.vertical, 2)
                            }
                            .buttonStyle(.plain)
                        } else {
                            HStack(alignment: .top, spacing: 8) {
                                Text("\(entry.displayNumber).")
                                    .foregroundStyle(CoolinarTheme.olive)
                                    .fontWeight(.semibold)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(step.text)
                                    if let sec = step.timerSeconds, sec > 0 {
                                        Text("Таймер: \(max(1, sec / 60)) мин")
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                    }
                    .onDelete { offsets in
                        steps.remove(atOffsets: offsets)
                        renumberSteps()
                    }
                    .onMove { source, destination in
                        steps.move(fromOffsets: source, toOffset: destination)
                        renumberSteps()
                    }

                    HStack(spacing: 8) {
                        TextField("Описание шага...", text: $newStepText)
                        Button("Добавить") {
                            let trimmed = newStepText.trimmingCharacters(in: .whitespacesAndNewlines)
                            guard !trimmed.isEmpty else { return }
                            steps.append(
                                RecipeStep(
                                    order: steps.count + 1,
                                    kind: .text,
                                    text: trimmed
                                )
                            )
                            newStepText = ""
                        }
                        .foregroundStyle(CoolinarTheme.olive)
                        .disabled(newStepText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }

                    HStack(spacing: 16) {
                        Button {
                            editingTimerStepID = nil
                            editingTimerMinutes = 5
                            isShowingTimerPicker = true
                        } label: {
                            Label("Добавить таймер", systemImage: "timer")
                                .foregroundStyle(CoolinarTheme.olive)
                        }
                        .buttonStyle(.plain)

                        Spacer()

                        PhotosPicker(
                            selection: $stepPhotoPickerItems,
                            maxSelectionCount: 5,
                            matching: .images
                        ) {
                            Label("Добавить фото", systemImage: "photo.badge.plus")
                                .foregroundStyle(CoolinarTheme.olive)
                        }
                        .buttonStyle(.plain)
                    }
                } header: {
                    HStack {
                        Text("Шаги приготовления")
                        Spacer()
                        if !steps.isEmpty {
                            EditButton()
                                .font(.caption.weight(.medium))
                                .foregroundStyle(CoolinarTheme.olive)
                        }
                    }
                } footer: {
                    Text("Шаги, таймеры и фото добавляются в порядке очереди. Нажмите «Править», чтобы изменить порядок или удалить блок.")
                }
            }
            .navigationTitle(existingRecipe == nil ? "Новый рецепт" : "Редактировать")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                        .foregroundStyle(.primary)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Сохранить") {
                        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !trimmedTitle.isEmpty else { return }
                        let recipe = Recipe(
                            id: existingRecipe?.id ?? UUID(),
                            householdID: householdID,
                            title: trimmedTitle,
                            descriptionText: descriptionText.trimmingCharacters(in: .whitespacesAndNewlines),
                            category: category,
                            difficulty: difficulty,
                            cookingMethod: cookingMethod,
                            prepTimeMinutes: Int(prepTimeText),
                            baseServings: baseServings,
                            isFavorite: existingRecipe?.isFavorite ?? false,
                            ingredients: ingredients,
                            steps: steps,
                            imagePath: coverImagePath
                        )
                        Task {
                            await onSave(recipe)
                            dismiss()
                        }
                    }
                    .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .sheet(isPresented: $isShowingIngredientPicker) {
                IngredientPickerSheet(
                    products: products,
                    fridgeProductIDs: fridgeProductIDs
                ) { product, qty, unit, isOptional in
                    let order = (ingredients.map(\.sortOrder).max() ?? -1) + 1
                    ingredients.append(
                        RecipeIngredient(
                            productID: product.id,
                            quantity: qty,
                            unit: unit,
                            isOptional: isOptional,
                            sortOrder: order
                        )
                    )
                }
            }
            .sheet(isPresented: $isShowingTimerPicker) {
                TimerMinutesPickerSheet(initialMinutes: editingTimerMinutes) { minutes in
                    if let targetID = editingTimerStepID,
                       let idx = steps.firstIndex(where: { $0.id == targetID }) {
                        steps[idx].timerSeconds = minutes * 60
                    } else {
                        steps.append(
                            RecipeStep(
                                order: steps.count + 1,
                                kind: .timer,
                                text: "",
                                timerSeconds: minutes * 60
                            )
                        )
                    }
                }
            }
            .sheet(isPresented: $isShowingCategoryPicker) {
                RecipeCategoryPickerSheet(selected: $category)
            }
            .sheet(isPresented: $isShowingCookingMethodPicker) {
                KitchenCookingMethodPickerSheet(selected: $cookingMethod)
            }
            .onChange(of: coverPickerItem) { _, newItem in
                guard let newItem else { return }
                Task {
                    if let data = try? await newItem.loadTransferable(type: Data.self),
                       let savedPath = RecipeImageStorage.saveImageData(data) {
                        if let old = coverImagePath {
                            RecipeImageStorage.deleteImage(at: old)
                        }
                        coverImagePath = savedPath
                    }
                    coverPickerItem = nil
                }
            }
            .onChange(of: stepPhotoPickerItems) { _, newItems in
                guard !newItems.isEmpty else { return }
                let picked = newItems
                stepPhotoPickerItems = []
                Task {
                    for item in picked {
                        if let data = try? await item.loadTransferable(type: Data.self),
                           let savedPath = RecipeImageStorage.saveImageData(data) {
                            steps.append(
                                RecipeStep(
                                    order: steps.count + 1,
                                    kind: .image,
                                    text: "",
                                    imagePath: savedPath
                                )
                            )
                        }
                    }
                }
            }
        }
    }

    private func indexedEditorSteps() -> [(step: RecipeStep, displayNumber: Int)] {
        var counter = 0
        return steps.map { step in
            if step.kind == .text {
                counter += 1
                return (step, counter)
            }
            return (step, 0)
        }
    }

    private func renumberSteps() {
        for idx in steps.indices {
            steps[idx].order = idx + 1
        }
    }

    private func formatNum(_ v: Double) -> String {
        v.truncatingRemainder(dividingBy: 1) == 0 ? String(Int(v)) : String(format: "%.2g", v)
    }
}

private struct IngredientPickerSheet: View {
    @Environment(\.dismiss) private var dismiss

    let products: [Product]
    let fridgeProductIDs: Set<UUID>
    let onAdd: (Product, Double, MeasurementUnit, Bool) -> Void

    @State private var searchText = ""
    @State private var onlyInFridge = false
    @State private var selectedProduct: Product?
    @State private var quantityText = "100"
    @State private var selectedUnit: MeasurementUnit = .gram
    @State private var isOptional = false

    private var filtered: [Product] {
        let base = onlyInFridge ? products.filter { fridgeProductIDs.contains($0.id) } : products
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return base }
        return base.filter { $0.name.localizedCaseInsensitiveContains(q) }
    }

    var body: some View {
        NavigationStack {
            Group {
                if let product = selectedProduct {
                    Form {
                        Section("Количество") {
                            HStack {
                                TextField("100", text: $quantityText)
                                    .keyboardType(.decimalPad)
                                    .disabled(!selectedUnit.isExact)
                                Picker("Единица", selection: $selectedUnit) {
                                    ForEach(unitsForProduct(product), id: \.self) { u in
                                        Text(u.localizedShortTitle).tag(u)
                                    }
                                }
                                .frame(maxWidth: 160)
                            }
                            Toggle("Опциональный ингредиент", isOn: $isOptional)
                        }
                        Section {
                            Button {
                                let qty = selectedUnit.isExact
                                    ? max(0.01, Double(quantityText.replacingOccurrences(of: ",", with: ".")) ?? 1)
                                    : 1
                                onAdd(product, qty, selectedUnit, isOptional)
                                dismiss()
                            } label: {
                                Text("Добавить в рецепт")
                                    .fontWeight(.semibold)
                                    .foregroundStyle(.white)
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(CoolinarTheme.olive)
                        }
                    }
                } else {
                    List {
                        if !fridgeProductIDs.isEmpty {
                            Section {
                                Picker("Фильтр", selection: $onlyInFridge) {
                                    Text("Все").tag(false)
                                    Text("В холодильнике").tag(true)
                                }
                                .pickerStyle(.segmented)
                            }
                            .listRowInsets(EdgeInsets())
                            .listRowBackground(Color.clear)
                        }

                        Section {
                            ForEach(filtered) { product in
                                Button {
                                    selectedUnit = product.isDefaultToTaste ? .toTaste : product.defaultDisplayUnit
                                    quantityText = product.baseUnit == .piece ? "1" : "100"
                                    selectedProduct = product
                                } label: {
                                    HStack(spacing: 12) {
                                        ProductIconView(iconName: product.iconName, category: product.category, size: 30)
                                        Text(product.name)
                                            .foregroundStyle(.primary)
                                        Spacer()
                                        if fridgeProductIDs.contains(product.id) {
                                            Text("Дома")
                                                .font(.caption)
                                                .foregroundStyle(CoolinarTheme.olive)
                                        }
                                    }
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .listStyle(.insetGrouped)
                    .searchable(text: $searchText, prompt: "Поиск продукта...")
                }
            }
            .navigationTitle(selectedProduct?.name ?? "Выбрать ингредиент")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(selectedProduct == nil ? "Закрыть" : "Назад") {
                        if selectedProduct != nil {
                            selectedProduct = nil
                        } else {
                            dismiss()
                        }
                    }
                    .foregroundStyle(.primary)
                }
            }
        }
    }

    private func unitsForProduct(_ product: Product) -> [MeasurementUnit] {
        let exact: [MeasurementUnit] = switch product.baseUnit {
        case .gram: [.gram, .kilogram]
        case .milliliter: [.milliliter, .liter]
        case .piece: [.piece]
        }
        return exact + [.tablespoon, .teaspoon, .pinch, .toTaste]
    }
}

private struct RecipeCategoryPickerSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Binding var selected: RecipeCategory

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(
                    columns: [
                        GridItem(.flexible(), spacing: 12),
                        GridItem(.flexible(), spacing: 12)
                    ],
                    spacing: 12
                ) {
                    ForEach(RecipeCategory.allCases, id: \.self) { category in
                        let isSelected = category == selected
                        Button {
                            selected = category
                            dismiss()
                        } label: {
                            VStack(spacing: 10) {
                                ZStack {
                                    Circle()
                                        .fill(isSelected ? CoolinarTheme.olive.opacity(0.16) : Color(uiColor: .tertiarySystemFill))
                                        .frame(width: 56, height: 56)

                                    if let img = UIImage(named: category.iconAssetName) {
                                        Image(uiImage: img)
                                            .resizable()
                                            .scaledToFit()
                                            .frame(width: 34, height: 34)
                                    }
                                }

                                Text(category.localizedTitle)
                                    .font(.subheadline.weight(isSelected ? .semibold : .medium))
                                    .foregroundStyle(isSelected ? CoolinarTheme.olive : .primary)
                                    .multilineTextAlignment(.center)
                                    .lineLimit(2)
                                    .frame(minHeight: 36, alignment: .top)
                            }
                            .padding(.vertical, 14)
                            .padding(.horizontal, 10)
                            .frame(maxWidth: .infinity)
                            .background(
                                CoolinarTheme.cardSurface,
                                in: RoundedRectangle(cornerRadius: 18, style: .continuous)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .stroke(isSelected ? CoolinarTheme.olive : Color.clear, lineWidth: 2)
                            )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding()
            }
            .background(CoolinarTheme.warmBackground)
            .navigationTitle("Категория рецепта")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Закрыть") { dismiss() }
                        .foregroundStyle(.primary)
                }
            }
        }
    }
}
