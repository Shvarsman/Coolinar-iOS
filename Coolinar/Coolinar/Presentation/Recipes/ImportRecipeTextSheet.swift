import SwiftUI

struct ImportRecipeTextSheet: View {
    @Environment(\.coolinarAccent) private var sectionAccent
    @Environment(\.dismiss) private var dismiss

    let products: [Product]
    let onApply: (ParsedRecipeDraft) -> Void

    @State private var rawText = ""
    @State private var parsedDraft: ParsedRecipeDraft?
    @State private var editableIngredients: [ParsedRecipeIngredient] = []
    @State private var pickingProductForIngredientID: UUID?
    @FocusState private var isEditorFocused: Bool

    private var productsByID: [UUID: Product] {
        Dictionary(uniqueKeysWithValues: products.map { ($0.id, $0) })
    }

    private var matchedCount: Int {
        editableIngredients.filter { $0.matchedProductID != nil }.count
    }

    var body: some View {
        NavigationStack {
            ScrollViewReader { scrollProxy in
                ScrollView {
                    VStack(spacing: 16) {
                        inputCard
                            .id("importInputCard")

                        if let draft = parsedDraft {
                            previewSection(draft)
                        }
                    }
                    .padding()
                }
                .onChange(of: isEditorFocused) { _, focused in
                    guard focused else { return }
                    Task {
                        try? await Task.sleep(for: .milliseconds(180))
                        withAnimation(.easeOut(duration: 0.25)) {
                            scrollProxy.scrollTo("importInputCard", anchor: .top)
                        }
                    }
                }
            }
            .background(CoolinarTheme.warmBackground)
            .navigationTitle("Импорт из текста")
            .navigationBarTitleDisplayMode(.inline)
            .coolinarKeyboardDismissable()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Закрыть") { dismiss() }
                        .foregroundStyle(.primary)
                }
            }
            .sheet(
                item: Binding(
                    get: {
                        pickingProductForIngredientID.flatMap { id in
                            editableIngredients.first(where: { $0.id == id })
                        }
                    },
                    set: { pickingProductForIngredientID = $0?.id }
                )
            ) { targetIngredient in
                ImportProductMatchPickerSheet(
                    ingredientName: targetIngredient.parsedName,
                    products: products
                ) { product in
                    if let idx = editableIngredients.firstIndex(where: { $0.id == targetIngredient.id }) {
                        editableIngredients[idx].matchedProductID = product.id
                        editableIngredients[idx].matchedProductName = product.name
                    }
                }
                .id(targetIngredient.id)
            }
        }
    }

    private var inputCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Вставьте текст рецепта из Telegram, заметок или сайта")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            ZStack(alignment: .topLeading) {
                TextEditor(text: $rawText)
                    .font(.body)
                    .scrollContentBackground(.hidden)
                    .frame(minHeight: 160)
                    .padding(8)
                    .background(
                        Color(uiColor: .tertiarySystemGroupedBackground),
                        in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                    )
                    .focused($isEditorFocused)
                    .accessibilityIdentifier("recipeImport.textEditor")

                if rawText.isEmpty {
                    Text("Например:\nПаста с курицей\n2 порции · 25 мин\n\nИнгредиенты:\nКуриное филе — 300 г\nСпагетти — 200 г\n\nПриготовление:\n1. Отварить пасту...")
                        .font(.subheadline)
                        .foregroundStyle(.tertiary)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 16)
                        .allowsHitTesting(false)
                }
            }

            HStack(spacing: 10) {
                PasteButton(payloadType: String.self) { strings in
                    if let first = strings.first, !first.isEmpty {
                        rawText = first
                    }
                }
                .tint(sectionAccent.accent)
                .foregroundStyle(sectionAccent.foreground)
                .buttonBorderShape(.capsule)
                .labelStyle(.titleAndIcon)

                if !rawText.isEmpty {
                    Button("Очистить") {
                        rawText = ""
                        parsedDraft = nil
                        editableIngredients = []
                    }
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
                }

                Spacer()
            }

            Button {
                let draft = RecipeTextParser.parse(rawText, products: products)
                withAnimation(.snappy) {
                    parsedDraft = draft
                    editableIngredients = draft.ingredients
                }
                hideKeyboard()
            } label: {
                CoolinarLabel("Распознать рецепт", icon: .scan, size: CoolinarIconSize.control)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(rawText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? .white : sectionAccent.foreground)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(
                        rawText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                            ? Color.secondary.opacity(0.4)
                            : sectionAccent.accent,
                        in: Capsule()
                    )
            }
            .buttonStyle(.plain)
            .disabled(rawText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            .accessibilityIdentifier("recipeImport.parseButton")
        }
        .coolinarCardStyle()
    }

    @ViewBuilder
    private func previewSection(_ draft: ParsedRecipeDraft) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                Text(draft.title.isEmpty ? "Без названия" : draft.title)
                    .font(.headline)

                if draft.servings != nil || draft.prepTimeMinutes != nil {
                    HStack(spacing: 12) {
                        if let servings = draft.servings {
                            CoolinarLabel("\(servings) порц.", icon: .people, size: CoolinarIconSize.inline, spacing: 4)
                        }
                        if let mins = draft.prepTimeMinutes {
                            CoolinarLabel("\(mins) мин", icon: .clock, size: CoolinarIconSize.inline, spacing: 4)
                        }
                    }
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                }

                if !draft.descriptionText.isEmpty {
                    Text(draft.descriptionText)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(3)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .coolinarCardStyle()

            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Ингредиенты")
                        .font(.headline)
                    Spacer()
                    Text("Найдено \(matchedCount) из \(editableIngredients.count)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(matchedCount == editableIngredients.count ? CoolinarTheme.positive : CoolinarTheme.warning)
                }

                if editableIngredients.isEmpty {
                    Text("Ингредиенты не найдены")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(editableIngredients) { ing in
                        ingredientPreviewRow(ing)
                        if ing.id != editableIngredients.last?.id {
                            Divider()
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .coolinarCardStyle()

            if !draft.steps.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Шаги (\(draft.steps.count))")
                        .font(.headline)

                    ForEach(Array(draft.steps.enumerated()), id: \.offset) { idx, step in
                        HStack(alignment: .top, spacing: 10) {
                            Text("\(idx + 1)")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.primary)
                                .frame(width: 22, height: 22)
                                .background(CoolinarTheme.neutralSoft, in: Circle())
                            Text(step)
                                .font(.subheadline)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .coolinarCardStyle()
            }

            Button {
                var result = draft
                result.ingredients = editableIngredients
                onApply(result)
                dismiss()
            } label: {
                Text("Заполнить рецепт")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(sectionAccent.foreground)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(sectionAccent.accent, in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("recipeImport.applyButton")
        }
    }

    private func ingredientPreviewRow(_ ing: ParsedRecipeIngredient) -> some View {
        let matchedProduct = ing.matchedProductID.flatMap { productsByID[$0] }
        let qtyText: String = {
            if let matchedProduct {
                return UnitConverter.formatIngredientQuantity(
                    quantity: ing.quantity,
                    unit: ing.unit,
                    baseUnit: matchedProduct.baseUnit,
                    gramsPerPiece: matchedProduct.gramsPerPiece,
                    gramsPerPackage: matchedProduct.gramsPerPackage
                )
            }
            return ing.unit.isExact
                ? "\(formatNum(ing.quantity)) \(ing.unit.localizedShortTitle)"
                : ing.unit.localizedShortTitle
        }()

        return HStack(spacing: 10) {
            if let matchedProduct {
                ProductIconView(iconName: matchedProduct.iconName, category: matchedProduct.category, size: 30)

                VStack(alignment: .leading, spacing: 2) {
                    Text(matchedProduct.name)
                        .font(.subheadline.weight(.medium))
                    Text(qtyText)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Button("Сменить") {
                    pickingProductForIngredientID = ing.id
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(.primary)
                .buttonStyle(.plain)
            } else {
                CoolinarIconView(icon: .question, size: CoolinarIconSize.control)
                    .font(.title3)
                    .foregroundStyle(CoolinarTheme.warning)
                    .frame(width: 30, height: 30)

                VStack(alignment: .leading, spacing: 2) {
                    Text(ing.parsedName)
                        .font(.subheadline.weight(.medium))
                    HStack(spacing: 6) {
                        Text(qtyText)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text("Не найден")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(CoolinarTheme.warning)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(CoolinarTheme.warning.opacity(0.14), in: Capsule())
                    }
                }

                Spacer()

                Button("Выбрать") {
                    pickingProductForIngredientID = ing.id
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(CoolinarTheme.warning, in: Capsule())
                .buttonStyle(.plain)
            }

            Button {
                editableIngredients.removeAll { $0.id == ing.id }
            } label: {
                CoolinarIconView(icon: .closeCircle, size: CoolinarIconSize.control)
                    .foregroundStyle(.tertiary)
            }
            .buttonStyle(.plain)
        }
    }

    private func formatNum(_ v: Double) -> String {
        v.truncatingRemainder(dividingBy: 1) == 0 ? String(Int(v)) : String(format: "%.2g", v)
    }

    private func hideKeyboard() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
}

private struct ImportProductMatchPickerSheet: View {
    @Environment(\.dismiss) private var dismiss

    let ingredientName: String
    let products: [Product]
    let onSelect: (Product) -> Void

    @State private var searchText = ""

    private var filteredProducts: [Product] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        return products
            .filter { $0.deletedAt == nil }
            .filter {
                q.isEmpty ||
                $0.name.matchesCoolinarSearch(q) ||
                ($0.nameEn?.matchesCoolinarSearch(q) == true)
            }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    var body: some View {
        NavigationStack {
            List {
                Section("Для: \(ingredientName)") {
                    ForEach(filteredProducts) { product in
                        Button {
                            onSelect(product)
                            dismiss()
                        } label: {
                            HStack(spacing: 12) {
                                ProductIconView(iconName: product.iconName, category: product.category, size: 32)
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
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(.secondary)
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .listStyle(.insetGrouped)
            .searchable(text: $searchText, prompt: "Поиск продукта")
            .navigationTitle("Выбрать продукт")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                        .foregroundStyle(.primary)
                }
            }
        }
    }
}
