import SwiftUI

struct RecipeEditorView: View {
    @Environment(\.dismiss) private var dismiss

    let householdID: UUID
    let existingRecipe: Recipe?
    let products: [Product]
    let onSave: (Recipe) async -> Void

    @State private var title: String
    @State private var category: RecipeCategory
    @State private var prepTimeText: String
    @State private var baseServings: Int
    @State private var ingredients: [RecipeIngredient]
    @State private var steps: [RecipeStep]

    @State private var isShowingIngredientPicker = false
    @State private var newStepText = ""

    init(
        householdID: UUID,
        existingRecipe: Recipe?,
        products: [Product],
        onSave: @escaping (Recipe) async -> Void
    ) {
        self.householdID = householdID
        self.existingRecipe = existingRecipe
        self.products = products
        self.onSave = onSave

        _title = State(initialValue: existingRecipe?.title ?? "")
        _category = State(initialValue: existingRecipe?.category ?? .main)
        _prepTimeText = State(initialValue: existingRecipe?.prepTimeMinutes.map(String.init) ?? "")
        _baseServings = State(initialValue: existingRecipe?.baseServings ?? 2)
        _ingredients = State(initialValue: existingRecipe?.ingredients ?? [])
        _steps = State(initialValue: existingRecipe?.steps ?? [])
    }

    private var productsByID: [UUID: Product] {
        Dictionary(uniqueKeysWithValues: products.map { ($0.id, $0) })
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Основное") {
                    TextField("Название рецепта", text: $title)
                    Picker("Категория", selection: $category) {
                        ForEach(RecipeCategory.allCases, id: \.self) { cat in
                            Text(cat.localizedTitle).tag(cat)
                        }
                    }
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

                Section("Шаги приготовления") {
                    ForEach(steps) { step in
                        HStack(alignment: .top, spacing: 8) {
                            Text("\(step.order).")
                                .foregroundStyle(CoolinarTheme.olive)
                                .fontWeight(.semibold)
                            Text(step.text)
                        }
                    }
                    .onDelete { offsets in
                        steps.remove(atOffsets: offsets)
                        renumberSteps()
                    }

                    HStack {
                        TextField("Новый шаг...", text: $newStepText)
                        Button("Добавить") {
                            let trimmed = newStepText.trimmingCharacters(in: .whitespacesAndNewlines)
                            guard !trimmed.isEmpty else { return }
                            steps.append(RecipeStep(order: steps.count + 1, text: trimmed))
                            newStepText = ""
                        }
                        .disabled(newStepText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
            }
            .navigationTitle(existingRecipe == nil ? "Новый рецепт" : "Редактировать")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Сохранить") {
                        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !trimmedTitle.isEmpty else { return }
                        let recipe = Recipe(
                            id: existingRecipe?.id ?? UUID(),
                            householdID: householdID,
                            title: trimmedTitle,
                            category: category,
                            prepTimeMinutes: Int(prepTimeText),
                            baseServings: baseServings,
                            ingredients: ingredients,
                            steps: steps,
                            imagePath: existingRecipe?.imagePath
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
                IngredientPickerSheet(products: products) { product, qty, unit, isOptional in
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
    let onAdd: (Product, Double, MeasurementUnit, Bool) -> Void

    @State private var searchText = ""
    @State private var selectedProduct: Product?
    @State private var quantityText = "100"
    @State private var selectedUnit: MeasurementUnit = .gram
    @State private var isOptional = false

    private var filtered: [Product] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return products }
        return products.filter { $0.name.localizedCaseInsensitiveContains(q) }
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
                            Button("Добавить в рецепт") {
                                let qty = selectedUnit.isExact
                                    ? max(0.01, Double(quantityText.replacingOccurrences(of: ",", with: ".")) ?? 1)
                                    : 1
                                onAdd(product, qty, selectedUnit, isOptional)
                                dismiss()
                            }
                            .frame(maxWidth: .infinity)
                            .buttonStyle(.borderedProminent)
                            .tint(CoolinarTheme.olive)
                        }
                    }
                } else {
                    List(filtered) { product in
                        Button {
                            selectedUnit = product.isDefaultToTaste ? .toTaste : product.defaultDisplayUnit
                            quantityText = product.baseUnit == .piece ? "1" : "100"
                            selectedProduct = product
                        } label: {
                            HStack(spacing: 12) {
                                ProductIconView(iconName: product.iconName, category: product.category, size: 30)
                                Text(product.name)
                                    .foregroundStyle(.primary)
                            }
                        }
                    }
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
