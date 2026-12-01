import PhotosUI
import SwiftUI
import UIKit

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
    @State private var prepTimeMinutes: Int?
    @State private var baseServings: Int
    @State private var ingredients: [RecipeIngredient]
    @State private var steps: [RecipeStep]
    @State private var coverImagePath: String?

    @State private var isShowingIngredientPicker = false
    @State private var isShowingCategoryPicker = false
    @State private var isShowingCookingMethodPicker = false
    @State private var isShowingPrepTimePicker = false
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
        _prepTimeMinutes = State(initialValue: existingRecipe?.prepTimeMinutes)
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
            ScrollView {
                VStack(spacing: 16) {
                    coverAndTitleCard
                    bentoParametersGrid
                    RecipeDifficultyCard(difficulty: difficulty) { newLevel in
                        difficulty = newLevel
                    }
                    ingredientsCard
                    stepsCard
                }
                .padding()
            }
            .background(CoolinarTheme.warmBackground)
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
                            prepTimeMinutes: prepTimeMinutes,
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
                    .fontWeight(.semibold)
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
            .sheet(isPresented: $isShowingPrepTimePicker) {
                PrepTimePickerSheet(initialMinutes: prepTimeMinutes) { newMinutes in
                    prepTimeMinutes = newMinutes
                }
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

    // MARK: - Bento Cards

    private var coverAndTitleCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let coverImagePath, RecipeImageStorage.loadImage(at: coverImagePath) != nil {
                ZStack(alignment: .bottomTrailing) {
                    RecipeImageView(path: coverImagePath, contentMode: .fill)
                        .frame(maxWidth: .infinity)
                        .frame(height: 185)
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

                    HStack(spacing: 8) {
                        PhotosPicker(selection: $coverPickerItem, matching: .images) {
                            Image(systemName: "photo")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.white)
                                .frame(width: 34, height: 34)
                                .background(Color.black.opacity(0.55), in: Circle())
                        }
                        .buttonStyle(.plain)

                        Button {
                            RecipeImageStorage.deleteImage(at: coverImagePath)
                            self.coverImagePath = nil
                        } label: {
                            Image(systemName: "trash")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.white)
                                .frame(width: 34, height: 34)
                                .background(Color.black.opacity(0.55), in: Circle())
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(10)
                }
            } else {
                PhotosPicker(selection: $coverPickerItem, matching: .images) {
                    VStack(spacing: 6) {
                        Image(systemName: "photo.badge.plus")
                            .font(.title2)
                            .foregroundStyle(CoolinarTheme.olive)
                        Text("Добавить обложку")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(CoolinarTheme.olive)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 108)
                    .background(
                        CoolinarTheme.olive.opacity(0.08),
                        in: RoundedRectangle(cornerRadius: 16, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                            .strokeBorder(CoolinarTheme.olive.opacity(0.28), style: StrokeStyle(lineWidth: 1.5, dash: [6]))
                    )
                }
                .buttonStyle(.plain)
            }

            VStack(alignment: .leading, spacing: 8) {
                TextField("Название рецепта", text: $title)
                    .font(.title3.weight(.semibold))

                Divider()

                TextField("Краткое описание (необязательно)", text: $descriptionText, axis: .vertical)
                    .font(.subheadline)
                    .lineLimit(1...4)
            }
        }
        .coolinarCardStyle()
    }

    private var bentoParametersGrid: some View {
        let timeParts = RecipePrepTimeFormatter.displayParts(for: prepTimeMinutes)

        return LazyVGrid(
            columns: [
                GridItem(.flexible(), spacing: 12),
                GridItem(.flexible(), spacing: 12)
            ],
            spacing: 12
        ) {
            Button {
                isShowingCategoryPicker = true
            } label: {
                RecipeBentoTile(title: "Категория", subtitle: category.localizedTitle) {
                    if let catImg = UIImage(named: category.iconAssetName) {
                        Image(uiImage: catImg)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 46, height: 46)
                    }
                }
            }
            .buttonStyle(.plain)

            Button {
                isShowingCookingMethodPicker = true
            } label: {
                RecipeBentoTile(
                    title: "Способ готовки",
                    subtitle: cookingMethod?.localizedTitle ?? "Выбрать на кухне",
                    subtitleColor: cookingMethod == nil ? .secondary : .primary
                ) {
                    if let method = cookingMethod {
                        KitchenApplianceIllustration(method: method, isAccent: true)
                    } else {
                        Text("Не выбран")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .buttonStyle(.plain)

            Button {
                isShowingPrepTimePicker = true
            } label: {
                RecipeBentoTile(
                    title: "Время",
                    subtitle: prepTimeMinutes == nil ? "Задать время" : "Изменить",
                    subtitleColor: prepTimeMinutes == nil ? .secondary : CoolinarTheme.olive
                ) {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(timeParts.main)
                            .font(.system(size: 32, weight: .bold, design: .rounded).monospacedDigit())
                            .foregroundStyle(prepTimeMinutes == nil ? .secondary : .primary)
                        if prepTimeMinutes != nil {
                            Text(timeParts.unit)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .buttonStyle(.plain)

            RecipeBentoTile(title: "Порции", subtitle: "Базовый выход") {
                HStack(spacing: 14) {
                    Button {
                        baseServings = max(1, baseServings - 1)
                    } label: {
                        Image(systemName: "minus")
                            .font(.subheadline.weight(.semibold))
                            .frame(width: 32, height: 32)
                            .background(CoolinarTheme.olive.opacity(0.14), in: Circle())
                            .foregroundStyle(CoolinarTheme.olive)
                    }
                    .buttonStyle(.plain)

                    Text("\(baseServings)")
                        .font(.system(size: 26, weight: .bold, design: .rounded).monospacedDigit())
                        .frame(minWidth: 26)

                    Button {
                        baseServings = min(20, baseServings + 1)
                    } label: {
                        Image(systemName: "plus")
                            .font(.subheadline.weight(.semibold))
                            .frame(width: 32, height: 32)
                            .background(CoolinarTheme.olive, in: Circle())
                            .foregroundStyle(.white)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var ingredientsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Ингредиенты")
                    .font(.headline)
                Spacer()
                if !ingredients.isEmpty {
                    Text("\(ingredients.count)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
            }

            if ingredients.isEmpty {
                Text("Добавьте продукты, которые нужны для рецепта")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(ingredients) { ing in
                    if let product = productsByID[ing.productID] {
                        HStack(spacing: 10) {
                            ProductIconView(iconName: product.iconName, category: product.category, size: 30)
                            Text(product.name)
                                .font(.body)
                            Spacer()
                            Text(ing.unit.isExact ? "\(formatNum(ing.quantity)) \(ing.unit.localizedShortTitle)" : ing.unit.localizedShortTitle)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            Button {
                                ingredients.removeAll { $0.id == ing.id }
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .foregroundStyle(.tertiary)
                            }
                            .buttonStyle(.plain)
                        }
                        if ing.id != ingredients.last?.id {
                            Divider()
                        }
                    }
                }
            }

            Button {
                isShowingIngredientPicker = true
            } label: {
                Label("Добавить ингредиент", systemImage: "plus.circle.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(CoolinarTheme.olive)
                    .padding(.top, 4)
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .coolinarCardStyle()
    }

    private var stepsCard: some View {
        let indexed = indexedEditorSteps()

        return VStack(alignment: .leading, spacing: 14) {
            Text("Шаги приготовления")
                .font(.headline)

            ForEach(Array(indexed.enumerated()), id: \.element.step.id) { idx, entry in
                let step = entry.step
                VStack(alignment: .leading, spacing: 8) {
                    if step.kind == .image {
                        ZStack(alignment: .topTrailing) {
                            RecipeImageView(path: step.imagePath, contentMode: .fill)
                                .frame(maxWidth: .infinity)
                                .frame(height: 160)
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                            stepControlsOverlay(index: idx, stepID: step.id, imagePath: step.imagePath)
                        }
                    } else if step.kind == .timer {
                        let minutes = max(1, (step.timerSeconds ?? 300) / 60)
                        HStack(spacing: 10) {
                            Button {
                                editingTimerStepID = step.id
                                editingTimerMinutes = minutes
                                isShowingTimerPicker = true
                            } label: {
                                HStack(spacing: 10) {
                                    Image(systemName: "timer")
                                        .foregroundStyle(CoolinarTheme.olive)
                                    Text("Таймер")
                                        .foregroundStyle(.primary)
                                    Spacer()
                                    Text(String(format: "%02d:00", minutes))
                                        .font(.title3.weight(.semibold).monospacedDigit())
                                        .foregroundStyle(CoolinarTheme.olive)
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 10)
                                .background(
                                    Color(uiColor: .tertiarySystemGroupedBackground),
                                    in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                                )
                            }
                            .buttonStyle(.plain)

                            stepReorderAndDeleteButtons(index: idx, stepID: step.id, imagePath: nil)
                        }
                    } else {
                        HStack(alignment: .top, spacing: 10) {
                            Text("\(entry.displayNumber)")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(CoolinarTheme.olive)
                                .frame(width: 24, height: 24)
                                .background(CoolinarTheme.olive.opacity(0.14), in: Circle())

                            Text(step.text)
                                .font(.body)
                                .frame(maxWidth: .infinity, alignment: .leading)

                            stepReorderAndDeleteButtons(index: idx, stepID: step.id, imagePath: nil)
                        }
                    }
                }

                if idx < indexed.count - 1 {
                    Divider()
                }
            }

            HStack(spacing: 8) {
                TextField("Описание шага...", text: $newStepText, axis: .vertical)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .background(
                        Color(uiColor: .tertiarySystemGroupedBackground),
                        in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                    )

                Button {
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
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.title2)
                        .foregroundStyle(
                            newStepText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                                ? Color.secondary.opacity(0.4)
                                : CoolinarTheme.olive
                        )
                }
                .buttonStyle(.plain)
                .disabled(newStepText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }

            HStack(spacing: 12) {
                Button {
                    editingTimerStepID = nil
                    editingTimerMinutes = 5
                    isShowingTimerPicker = true
                } label: {
                    Label("Таймер", systemImage: "timer")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(CoolinarTheme.olive)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(CoolinarTheme.olive.opacity(0.10), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)

                PhotosPicker(
                    selection: $stepPhotoPickerItems,
                    maxSelectionCount: 5,
                    matching: .images
                ) {
                    Label("Фото", systemImage: "photo.badge.plus")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(CoolinarTheme.olive)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(CoolinarTheme.olive.opacity(0.10), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .coolinarCardStyle()
    }

    private func stepReorderAndDeleteButtons(index: Int, stepID: UUID, imagePath: String?) -> some View {
        HStack(spacing: 6) {
            if index > 0 {
                Button {
                    steps.swapAt(index, index - 1)
                    renumberSteps()
                } label: {
                    Image(systemName: "chevron.up")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 24, height: 24)
                }
                .buttonStyle(.plain)
            }
            if index < steps.count - 1 {
                Button {
                    steps.swapAt(index, index + 1)
                    renumberSteps()
                } label: {
                    Image(systemName: "chevron.down")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 24, height: 24)
                }
                .buttonStyle(.plain)
            }
            Button {
                if let imagePath {
                    RecipeImageStorage.deleteImage(at: imagePath)
                }
                steps.removeAll { $0.id == stepID }
                renumberSteps()
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .foregroundStyle(.tertiary)
            }
            .buttonStyle(.plain)
        }
    }

    private func stepControlsOverlay(index: Int, stepID: UUID, imagePath: String?) -> some View {
        HStack(spacing: 6) {
            if index > 0 {
                Button {
                    steps.swapAt(index, index - 1)
                    renumberSteps()
                } label: {
                    Image(systemName: "chevron.up")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(width: 28, height: 28)
                        .background(Color.black.opacity(0.55), in: Circle())
                }
                .buttonStyle(.plain)
            }
            if index < steps.count - 1 {
                Button {
                    steps.swapAt(index, index + 1)
                    renumberSteps()
                } label: {
                    Image(systemName: "chevron.down")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(width: 28, height: 28)
                        .background(Color.black.opacity(0.55), in: Circle())
                }
                .buttonStyle(.plain)
            }
            Button {
                if let imagePath {
                    RecipeImageStorage.deleteImage(at: imagePath)
                }
                steps.removeAll { $0.id == stepID }
                renumberSteps()
            } label: {
                Image(systemName: "xmark")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(width: 28, height: 28)
                    .background(Color.black.opacity(0.55), in: Circle())
            }
            .buttonStyle(.plain)
        }
        .padding(8)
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
