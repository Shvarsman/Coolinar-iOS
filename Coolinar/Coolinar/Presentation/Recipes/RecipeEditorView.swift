import PhotosUI
import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct RecipeEditorView: View {
    @Environment(\.dismiss) private var dismiss

    let householdID: UUID
    let existingRecipe: Recipe?
    let products: [Product]
    let variantsByProductID: [UUID: [ProductVariant]]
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
    @State private var editingIngredient: RecipeIngredient?
    @State private var isShowingCategoryPicker = false
    @State private var isShowingCookingMethodPicker = false
    @State private var isShowingPrepTimePicker = false
    @State private var newStepText = ""
    @State private var isShowingTimerPicker = false
    @State private var editingTimerStepID: UUID?
    @State private var editingTimerMinutes = 5
    @State private var draggingStepID: UUID?
    @State private var coverPickerItem: PhotosPickerItem?
    @State private var stepPhotoPickerItems: [PhotosPickerItem] = []
    @FocusState private var focusedField: EditorField?

    private enum EditorField: Hashable {
        case title, description, newStep, step(UUID)
    }

    init(
        householdID: UUID,
        existingRecipe: Recipe?,
        products: [Product],
        variantsByProductID: [UUID: [ProductVariant]] = [:],
        fridgeProductIDs: Set<UUID> = [],
        initialDraft: ParsedRecipeDraft? = nil,
        onSave: @escaping (Recipe) async -> Void
    ) {
        self.householdID = householdID
        self.existingRecipe = existingRecipe
        self.products = products
        self.variantsByProductID = variantsByProductID
        self.fridgeProductIDs = fridgeProductIDs
        self.onSave = onSave

        var initialTitle = existingRecipe?.title ?? ""
        var initialDescription = existingRecipe?.descriptionText ?? ""
        var initialPrepTime = existingRecipe?.prepTimeMinutes
        var initialServings = existingRecipe?.baseServings ?? 2
        var initialIngredients = existingRecipe?.ingredients ?? []
        var initialSteps = existingRecipe?.steps ?? []

        if existingRecipe == nil, let draft = initialDraft {
            if !draft.title.isEmpty {
                initialTitle = draft.title
            }
            if !draft.descriptionText.isEmpty {
                initialDescription = draft.descriptionText
            }
            if let servings = draft.servings {
                initialServings = max(1, min(20, servings))
            }
            if let mins = draft.prepTimeMinutes {
                initialPrepTime = mins
            }

            var nextOrder = 0
            for parsed in draft.ingredients {
                guard let productID = parsed.matchedProductID else { continue }
                initialIngredients.append(
                    RecipeIngredient(
                        productID: productID,
                        quantity: parsed.unit.isExact ? max(0.01, parsed.quantity) : 1,
                        unit: parsed.unit,
                        isOptional: false,
                        sortOrder: nextOrder
                    )
                )
                nextOrder += 1
            }

            var stepOrder = 1
            for stepText in draft.steps {
                let trimmed = stepText.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty else { continue }
                initialSteps.append(
                    RecipeStep(
                        order: stepOrder,
                        kind: .text,
                        text: trimmed
                    )
                )
                stepOrder += 1
            }
        }

        _title = State(initialValue: initialTitle)
        _descriptionText = State(initialValue: initialDescription)
        _category = State(initialValue: existingRecipe?.category ?? .mainMeat)
        _difficulty = State(initialValue: existingRecipe?.difficulty ?? .easy)
        _cookingMethod = State(initialValue: existingRecipe?.cookingMethod)
        _prepTimeMinutes = State(initialValue: initialPrepTime)
        _baseServings = State(initialValue: initialServings)
        _ingredients = State(initialValue: initialIngredients)
        _steps = State(initialValue: initialSteps)
        _coverImagePath = State(initialValue: existingRecipe?.imagePath)
    }

    private var productsByID: [UUID: Product] {
        Dictionary(uniqueKeysWithValues: products.map { ($0.id, $0) })
    }

    private var variantsByID: [UUID: ProductVariant] {
        Dictionary(uniqueKeysWithValues: variantsByProductID.values.flatMap { $0 }.map { ($0.id, $0) })
    }

    var body: some View {
        ScrollViewReader { scrollProxy in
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
            .onChange(of: focusedField) { _, field in
                guard let field else { return }
                Task {
                    try? await Task.sleep(for: .milliseconds(180))
                    withAnimation(.easeOut(duration: 0.25)) {
                        scrollProxy.scrollTo(field, anchor: .center)
                    }
                }
            }
        }
        .background(CoolinarTheme.warmBackground)
        .navigationTitle(existingRecipe == nil ? "Новый рецепт" : "Редактировать")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                        .foregroundStyle(.primary)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Сохранить") {
                        saveRecipe()
                    }
                    .fontWeight(.semibold)
                    .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    .accessibilityIdentifier("recipeEditor.saveButton")
                }
            }
            .sheet(isPresented: $isShowingIngredientPicker) {
                IngredientPickerSheet(
                    products: products,
                    variantsByProductID: variantsByProductID,
                    fridgeProductIDs: fridgeProductIDs
                ) { product, variantID, qty, unit, isOptional in
                    let order = (ingredients.map(\.sortOrder).max() ?? -1) + 1
                    ingredients.append(
                        RecipeIngredient(
                            productID: product.id,
                            variantID: variantID,
                            quantity: qty,
                            unit: unit,
                            isOptional: isOptional,
                            sortOrder: order
                        )
                    )
                }
            }
            .sheet(item: $editingIngredient) { ing in
                if let product = productsByID[ing.productID] {
                    IngredientPickerSheet(
                        products: products,
                        variantsByProductID: variantsByProductID,
                        fridgeProductIDs: fridgeProductIDs,
                        initialProduct: product,
                        initialIngredient: ing
                    ) { updatedProduct, variantID, qty, unit, isOptional in
                        guard let idx = ingredients.firstIndex(where: { $0.id == ing.id }) else { return }
                        ingredients[idx] = RecipeIngredient(
                            id: ing.id,
                            productID: updatedProduct.id,
                            variantID: variantID,
                            quantity: qty,
                            unit: unit,
                            isOptional: isOptional,
                            sortOrder: ing.sortOrder
                        )
                    }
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
                DiningTableCategoryPickerSheet(selected: $category)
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
                    .focused($focusedField, equals: .title)
                    .id(EditorField.title)
                    .accessibilityIdentifier("recipeEditor.titleField")

                Divider()

                TextField("Краткое описание (необязательно)", text: $descriptionText, axis: .vertical)
                    .font(.subheadline)
                    .lineLimit(1...4)
                    .focused($focusedField, equals: .description)
                    .id(EditorField.description)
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
                    DishCategoryIllustration(category: category, isAccent: true)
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
        let previewRecipe = Recipe(
            householdID: householdID,
            title: title,
            category: category,
            baseServings: baseServings,
            ingredients: ingredients
        )
        let previewNutrition = NutritionEngine.estimateRecipeNutrition(
            recipe: previewRecipe,
            servings: baseServings,
            productsByID: productsByID,
            variantsByID: variantsByID
        )

        return VStack(alignment: .leading, spacing: 12) {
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

            if previewNutrition.hasData {
                Text("≈ \(NutritionFormatter.compactSummary(previewNutrition.perServing)) / порц.")
                    .font(.caption.weight(.medium))
                    .foregroundStyle(CoolinarTheme.olive)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(CoolinarTheme.olive.opacity(0.10), in: Capsule())
            }

            if ingredients.isEmpty {
                Text("Добавьте продукты, которые нужны для рецепта")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(ingredients) { ing in
                    if let product = productsByID[ing.productID] {
                        let variant = ing.variantID.flatMap { variantsByID[$0] }
                        HStack(spacing: 10) {
                            Button {
                                editingIngredient = ing
                            } label: {
                                HStack(spacing: 10) {
                                    ProductIconView(iconName: product.iconName, category: product.category, size: 30)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(variant.map { "\(product.name) · \($0.name)" } ?? product.name)
                                            .font(.body)
                                            .foregroundStyle(.primary)
                                            .multilineTextAlignment(.leading)
                                        if ing.isOptional {
                                            Text("Опционально")
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                        }
                                    }
                                    Spacer(minLength: 8)
                                    Text(
                                        UnitConverter.formatIngredientQuantity(
                                            quantity: ing.quantity,
                                            unit: ing.unit,
                                            baseUnit: product.baseUnit,
                                            gramsPerPiece: product.gramsPerPiece
                                        )
                                    )
                                        .font(.subheadline)
                                        .foregroundStyle(.secondary)
                                        .multilineTextAlignment(.trailing)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("recipeEditor.ingredientRow.\(product.name)")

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
            .accessibilityIdentifier("recipeEditor.addIngredientButton")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .coolinarCardStyle()
    }

    private var stepsCard: some View {
        let indexed = indexedEditorSteps()

        return VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Шаги приготовления")
                    .font(.headline)
                if steps.count > 1 {
                    Text("Зажмите и перетащите для смены порядка")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            ForEach(Array(indexed.enumerated()), id: \.element.step.id) { idx, entry in
                let step = entry.step
                VStack(alignment: .leading, spacing: 8) {
                    if step.kind == .image {
                        ZStack(alignment: .topTrailing) {
                            RecipeImageView(path: step.imagePath, contentMode: .fill)
                                .frame(maxWidth: .infinity)
                                .frame(height: 160)
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

                            HStack {
                                Image(systemName: "line.3.horizontal")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.white)
                                    .frame(width: 28, height: 28)
                                    .background(Color.black.opacity(0.55), in: Circle())
                                    .padding(8)
                                Spacer()
                                stepControlsOverlay(index: idx, stepID: step.id, imagePath: step.imagePath)
                            }
                        }
                    } else if step.kind == .timer {
                        let minutes = max(1, (step.timerSeconds ?? 300) / 60)
                        HStack(spacing: 8) {
                            Image(systemName: "line.3.horizontal")
                                .font(.caption)
                                .foregroundStyle(.tertiary)
                                .frame(width: 16)

                            Button {
                                editingTimerStepID = step.id
                                editingTimerMinutes = minutes
                                isShowingTimerPicker = true
                            } label: {
                                HStack(spacing: 10) {
                                    Image(systemName: "timer")
                                        .foregroundStyle(CoolinarTheme.ocean)
                                    Text("Таймер")
                                        .foregroundStyle(.primary)
                                    Spacer()
                                    Text(String(format: "%02d:00", minutes))
                                        .font(.title3.weight(.semibold).monospacedDigit())
                                        .foregroundStyle(CoolinarTheme.ocean)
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
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: "line.3.horizontal")
                                .font(.caption)
                                .foregroundStyle(.tertiary)
                                .frame(width: 16)
                                .padding(.top, 9)

                            Text("\(entry.displayNumber)")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(CoolinarTheme.olive)
                                .frame(width: 24, height: 24)
                                .background(CoolinarTheme.olive.opacity(0.14), in: Circle())
                                .padding(.top, 4)

                            TextField("Описание шага...", text: bindingForStep(step.id), axis: .vertical)
                                .font(.body)
                                .focused($focusedField, equals: .step(step.id))
                                .id(EditorField.step(step.id))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(
                                    focusedField == .step(step.id)
                                        ? Color(uiColor: .tertiarySystemGroupedBackground)
                                        : Color(uiColor: .tertiarySystemGroupedBackground).opacity(0.55),
                                    in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                                )
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .accessibilityIdentifier("recipeEditor.stepField.\(entry.displayNumber)")

                            stepReorderAndDeleteButtons(index: idx, stepID: step.id, imagePath: nil)
                                .padding(.top, 4)
                        }
                    }
                }
                .opacity(draggingStepID == step.id ? 0.45 : 1.0)
                .onDrag {
                    draggingStepID = step.id
                    return NSItemProvider(object: step.id.uuidString as NSString)
                }
                .onDrop(
                    of: [.plainText],
                    delegate: RecipeStepDropDelegate(
                        targetStepID: step.id,
                        steps: $steps,
                        draggingStepID: $draggingStepID,
                        onReorder: { renumberSteps() }
                    )
                )

                if idx < indexed.count - 1 {
                    Divider()
                }
            }

            HStack(spacing: 8) {
                TextField("Описание шага...", text: $newStepText, axis: .vertical)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 10)
                    .focused($focusedField, equals: .newStep)
                    .id(EditorField.newStep)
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
                        .foregroundStyle(CoolinarTheme.ocean)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(CoolinarTheme.ocean.opacity(0.11), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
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
        .onDrop(of: [.plainText], isTargeted: nil) { _ in
            draggingStepID = nil
            return false
        }
        .onDisappear {
            draggingStepID = nil
        }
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

    private func saveRecipe() {
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedTitle.isEmpty else { return }

        var cleanedSteps: [RecipeStep] = []
        for step in steps {
            if step.kind == .text {
                let trimmed = step.text.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty else { continue }
                var updated = step
                updated.text = trimmed
                updated.order = cleanedSteps.count + 1
                cleanedSteps.append(updated)
            } else {
                var updated = step
                updated.order = cleanedSteps.count + 1
                cleanedSteps.append(updated)
            }
        }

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
            steps: cleanedSteps,
            imagePath: coverImagePath
        )

        Task {
            await onSave(recipe)
            dismiss()
        }
    }

    private func bindingForStep(_ stepID: UUID) -> Binding<String> {
        Binding(
            get: {
                steps.first(where: { $0.id == stepID })?.text ?? ""
            },
            set: { newValue in
                guard let index = steps.firstIndex(where: { $0.id == stepID }) else { return }
                steps[index].text = newValue
            }
        )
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
    let variantsByProductID: [UUID: [ProductVariant]]
    let fridgeProductIDs: Set<UUID>
    private let isEditingExisting: Bool
    let onAdd: (Product, UUID?, Double, MeasurementUnit, Bool) -> Void

    @State private var searchText = ""
    @State private var selectedCategory: ProductCategory?
    @State private var onlyInFridge = false
    @State private var selectedProduct: Product?
    @State private var selectedVariantID: UUID?
    @State private var quantityValue: Double
    @State private var selectedUnit: MeasurementUnit
    @State private var isOptional: Bool

    init(
        products: [Product],
        variantsByProductID: [UUID: [ProductVariant]],
        fridgeProductIDs: Set<UUID>,
        initialProduct: Product? = nil,
        initialIngredient: RecipeIngredient? = nil,
        onAdd: @escaping (Product, UUID?, Double, MeasurementUnit, Bool) -> Void
    ) {
        self.products = products
        self.variantsByProductID = variantsByProductID
        self.fridgeProductIDs = fridgeProductIDs
        self.isEditingExisting = initialProduct != nil && initialIngredient != nil
        self.onAdd = onAdd
        _selectedProduct = State(initialValue: initialProduct)
        _selectedVariantID = State(initialValue: initialIngredient?.variantID)
        _quantityValue = State(initialValue: initialIngredient?.quantity ?? 100)
        _selectedUnit = State(initialValue: initialIngredient?.unit ?? .gram)
        _isOptional = State(initialValue: initialIngredient?.isOptional ?? false)
    }

    private var variantsByID: [UUID: ProductVariant] {
        Dictionary(uniqueKeysWithValues: variantsByProductID.values.flatMap { $0 }.map { ($0.id, $0) })
    }

    private var filtered: [Product] {
        products.filter { product in
            let matchesFridge = !onlyInFridge || fridgeProductIDs.contains(product.id)
            let matchesCat = selectedCategory == nil || product.category == selectedCategory
            let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
            let matchesSearch = q.isEmpty ||
                product.name.matchesCoolinarSearch(q) ||
                (product.nameEn?.matchesCoolinarSearch(q) == true)
            return matchesFridge && matchesCat && matchesSearch
        }
    }

    private var stepAmount: Double {
        switch selectedUnit {
        case .gram, .milliliter: return 50
        case .kilogram, .liter: return 0.25
        case .tablespoon, .teaspoon: return 0.5
        case .piece: return 1
        default: return 1
        }
    }

    var body: some View {
        NavigationStack {
            Group {
                if let product = selectedProduct {
                    ingredientDetailEditor(for: product)
                } else {
                    catalogList
                }
            }
            .navigationTitle(selectedProduct != nil ? "" : "Выбрать ингредиент")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(selectedProduct == nil || isEditingExisting ? "Закрыть" : "Назад") {
                        if selectedProduct != nil && !isEditingExisting {
                            selectedProduct = nil
                        } else {
                            dismiss()
                        }
                    }
                    .foregroundStyle(.primary)
                }

                if selectedProduct == nil {
                    DefaultToolbarItem(kind: .search, placement: .bottomBar)
                }
            }
        }
    }

    private var catalogList: some View {
        List {
            Section {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        if !fridgeProductIDs.isEmpty {
                            Button {
                                onlyInFridge.toggle()
                            } label: {
                                Label(
                                    "В холодильнике",
                                    systemImage: onlyInFridge ? "checkmark.circle.fill" : "circle"
                                )
                                .font(.subheadline.weight(onlyInFridge ? .semibold : .regular))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                                .background(
                                    onlyInFridge ? CoolinarTheme.olive : Color(uiColor: .secondarySystemGroupedBackground),
                                    in: Capsule()
                                )
                                .foregroundStyle(onlyInFridge ? .white : .primary)
                            }
                            .buttonStyle(.plain)
                        }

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
                ForEach(filtered) { product in
                    Button {
                        selectedUnit = product.isDefaultToTaste ? .toTaste : product.defaultDisplayUnit
                        quantityValue = product.baseUnit == .piece ? 1 : (selectedUnit == .kilogram || selectedUnit == .liter ? 0.5 : 100)
                        selectedVariantID = nil
                        isOptional = false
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
                            if fridgeProductIDs.contains(product.id) {
                                Text("Дома")
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(CoolinarTheme.olive)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 3)
                                    .background(CoolinarTheme.olive.opacity(0.12), in: Capsule())
                            }
                            Text(product.baseUnit.localizedShortTitle)
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(.secondary)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("ingredientPicker.product.\(product.name)")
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

    private func ingredientDetailEditor(for product: Product) -> some View {
        ScrollView {
            VStack(spacing: 16) {
                VStack(spacing: 12) {
                    ProductIconView(
                        iconName: product.iconName,
                        category: product.category,
                        size: 96
                    )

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
                    Text("Количество в рецепте")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)

                    if selectedUnit.isExact {
                        HStack(spacing: 20) {
                            Button {
                                quantityValue = max(0, ((quantityValue - stepAmount) * 100).rounded() / 100)
                            } label: {
                                Image(systemName: "minus")
                                    .font(.title3.weight(.semibold))
                                    .frame(width: 48, height: 48)
                                    .background(CoolinarTheme.olive.opacity(0.12), in: Circle())
                                    .foregroundStyle(CoolinarTheme.olive)
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("ingredientPicker.decrementButton")

                            VStack(spacing: 2) {
                                TextField("0", value: $quantityValue, format: .number.precision(.fractionLength(0...2)))
                                    .font(.system(size: 34, weight: .bold))
                                    .multilineTextAlignment(.center)
                                    .keyboardType(.decimalPad)
                                    .frame(minWidth: 90)
                                    .accessibilityIdentifier("ingredientPicker.quantityField")
                                Text(selectedUnit.localizedShortTitle)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }

                            Button {
                                quantityValue = ((quantityValue + stepAmount) * 100).rounded() / 100
                            } label: {
                                Image(systemName: "plus")
                                    .font(.title3.weight(.semibold))
                                    .frame(width: 48, height: 48)
                                    .background(CoolinarTheme.olive, in: Circle())
                                    .foregroundStyle(.white)
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("ingredientPicker.incrementButton")
                        }

                        if (selectedUnit.isSpoon || (selectedUnit == .piece && product.baseUnit == .gram)),
                           let baseQty = UnitConverter.toBaseUnit(
                               quantity: quantityValue,
                               from: selectedUnit,
                               expectedBaseUnit: product.baseUnit,
                               gramsPerPiece: product.gramsPerPiece
                           ) {
                            Text("≈ \(UnitConverter.formatBaseQuantity(baseQty, baseUnit: product.baseUnit))")
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(CoolinarTheme.olive)
                        }

                        if let macros = previewIngredientNutrition(for: product) {
                            Text("≈ \(NutritionFormatter.compactSummary(macros))")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(CoolinarTheme.olive)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 5)
                                .background(CoolinarTheme.olive.opacity(0.10), in: Capsule())
                        }
                    } else {
                        Text(selectedUnit.localizedShortTitle)
                            .font(.title2.weight(.semibold))
                            .foregroundStyle(.primary)
                            .padding(.vertical, 8)
                    }

                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(unitsForProduct(product), id: \.self) { unit in
                                let isSelected = unit == selectedUnit
                                Button {
                                    convertSelectedUnit(to: unit, product: product)
                                } label: {
                                    Text(unit.localizedShortTitle)
                                        .font(.subheadline.weight(isSelected ? .semibold : .regular))
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 7)
                                        .background(
                                            isSelected ? CoolinarTheme.olive : Color(uiColor: .tertiarySystemFill),
                                            in: Capsule()
                                        )
                                        .foregroundStyle(isSelected ? .white : .primary)
                                }
                                .buttonStyle(.plain)
                                .accessibilityIdentifier("ingredientPicker.unit.\(unit.rawValue)")
                            }
                        }
                    }
                }
                .coolinarCardStyle()

                let productVariants = variantsByProductID[product.id] ?? []
                if !productVariants.isEmpty {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Разновидность")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.secondary)

                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                variantChip(title: "Любое", isSelected: selectedVariantID == nil) {
                                    selectedVariantID = nil
                                }
                                .accessibilityIdentifier("ingredientPicker.variant.any")

                                ForEach(productVariants) { variant in
                                    variantChip(title: variant.name, isSelected: selectedVariantID == variant.id) {
                                        selectedVariantID = variant.id
                                    }
                                    .accessibilityIdentifier("ingredientPicker.variant.\(variant.name)")
                                }
                            }
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .coolinarCardStyle()
                }

                Toggle("Опциональный ингредиент", isOn: $isOptional)
                    .tint(CoolinarTheme.olive)
                    .coolinarCardStyle()

                Button {
                    let qty = selectedUnit.isExact ? max(0.01, quantityValue) : 1
                    onAdd(product, selectedVariantID, qty, selectedUnit, isOptional)
                    dismiss()
                } label: {
                    Text(isEditingExisting ? "Сохранить" : "Добавить в рецепт")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(CoolinarTheme.olive, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier(isEditingExisting ? "ingredientPicker.saveButton" : "ingredientPicker.addButton")
            }
            .padding()
        }
        .background(CoolinarTheme.warmBackground)
        .coolinarKeyboardDismissable()
    }

    private func convertSelectedUnit(to unit: MeasurementUnit, product: Product) {
        let previousUnit = selectedUnit
        guard unit != previousUnit else { return }
        selectedUnit = unit

        guard unit.isExact else { return }

        if let baseQty = UnitConverter.toBaseUnit(
            quantity: quantityValue,
            from: previousUnit,
            expectedBaseUnit: product.baseUnit,
            gramsPerPiece: product.gramsPerPiece
        ),
           let converted = UnitConverter.fromBaseUnit(
               quantity: baseQty,
               baseUnit: product.baseUnit,
               to: unit,
               gramsPerPiece: product.gramsPerPiece
           ) {
            if (unit.isSpoon && !previousUnit.isSpoon) || (unit == .piece && previousUnit != .piece && product.baseUnit == .gram) {
                let halfStep = (converted * 2).rounded() / 2
                quantityValue = max(0.5, halfStep)
            } else {
                quantityValue = max(0.01, (converted * 100).rounded() / 100)
            }
            return
        }

        // Переход из неточных единиц (щеп. / по вкусу) или несовместимой размерности
        switch unit {
        case .tablespoon, .teaspoon:
            if previousUnit.isSpoon {
                let factor = previousUnit == .tablespoon
                    ? (UnitConverter.baseUnitsPerTablespoon / UnitConverter.baseUnitsPerTeaspoon)
                    : (UnitConverter.baseUnitsPerTeaspoon / UnitConverter.baseUnitsPerTablespoon)
                quantityValue = max(0.5, ((quantityValue * factor) * 100).rounded() / 100)
            } else {
                quantityValue = 1
            }
        case .gram, .milliliter:
            if quantityValue <= 1 { quantityValue = 100 }
        case .kilogram, .liter:
            quantityValue = 0.5
        case .piece:
            quantityValue = max(1, quantityValue.rounded())
        case .pinch, .toTaste:
            break
        }
    }

    private func previewIngredientNutrition(for product: Product) -> NutritionMacros? {
        guard selectedUnit.isExact, quantityValue > 0 else { return nil }
        let tempRecipe = Recipe(
            householdID: product.householdID ?? UUID(),
            title: "",
            category: .other,
            baseServings: 1,
            ingredients: [
                RecipeIngredient(
                    productID: product.id,
                    variantID: selectedVariantID,
                    quantity: quantityValue,
                    unit: selectedUnit
                )
            ]
        )
        let estimate = NutritionEngine.estimateRecipeNutrition(
            recipe: tempRecipe,
            servings: 1,
            productsByID: [product.id: product],
            variantsByID: variantsByID
        )
        return estimate.hasData ? estimate.perServing : nil
    }

    private func unitsForProduct(_ product: Product) -> [MeasurementUnit] {
        var exact: [MeasurementUnit]
        switch product.baseUnit {
        case .gram:
            exact = (product.gramsPerPiece ?? 0) > 0 ? [.gram, .kilogram, .piece] : [.gram, .kilogram]
        case .milliliter:
            exact = [.milliliter, .liter]
        case .piece:
            exact = (product.gramsPerPiece ?? 0) > 0 ? [.piece, .gram] : [.piece]
        }
        var result = exact + [.tablespoon, .teaspoon, .pinch, .toTaste]
        if !result.contains(selectedUnit) {
            result.insert(selectedUnit, at: 0)
        }
        return result
    }

    private func variantChip(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline.weight(isSelected ? .semibold : .regular))
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(
                    isSelected ? CoolinarTheme.olive : Color(uiColor: .tertiarySystemFill),
                    in: Capsule()
                )
                .foregroundStyle(isSelected ? .white : .primary)
        }
        .buttonStyle(.plain)
    }
}

private struct RecipeStepDropDelegate: DropDelegate {
    let targetStepID: UUID
    @Binding var steps: [RecipeStep]
    @Binding var draggingStepID: UUID?
    let onReorder: () -> Void

    func dropEntered(info: DropInfo) {
        guard let draggingID = draggingStepID,
              draggingID != targetStepID,
              let fromIndex = steps.firstIndex(where: { $0.id == draggingID }),
              let toIndex = steps.firstIndex(where: { $0.id == targetStepID }) else {
            return
        }
        withAnimation(.snappy(duration: 0.2)) {
            steps.move(
                fromOffsets: IndexSet(integer: fromIndex),
                toOffset: toIndex > fromIndex ? toIndex + 1 : toIndex
            )
            onReorder()
        }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        DropProposal(operation: .move)
    }

    func performDrop(info: DropInfo) -> Bool {
        draggingStepID = nil
        return true
    }
}
