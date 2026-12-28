import SwiftUI
import UIKit

struct RecipeDetailView: View {
    @Environment(AppDependencies.self) private var dependencies
    let recipe: Recipe
    @Bindable var viewModel: RecipesViewModel
    let onDidMutate: (() async -> Void)?

    @State private var selectedServings: Int
    @State private var isShowingEditor = false
    @State private var titleHeight: CGFloat = 44
    @State private var isTitleCollapsed = false
    @State private var shareSheetPayload: SharePayloadItem?
    @State private var copiedToastText: String?

    init(
        recipe: Recipe,
        viewModel: RecipesViewModel,
        initialServings: Int? = nil,
        onDidMutate: (() async -> Void)? = nil
    ) {
        self.recipe = recipe
        self.viewModel = viewModel
        self.onDidMutate = onDidMutate
        _selectedServings = State(initialValue: initialServings ?? recipe.baseServings)
    }

    private var currentRecipe: Recipe {
        viewModel.items.first(where: { $0.id == recipe.id })?.recipe ?? recipe
    }

    private var estimate: RecipeCostEstimate {
        CostAndDeductionEngine.estimateRecipeCost(
            recipe: currentRecipe,
            servings: selectedServings,
            productsByID: viewModel.productsByID,
            fridgeItems: viewModel.fridgeItems,
            variantsByID: viewModel.variantsByID,
            storePrices: viewModel.storePrices,
            preferredStoreID: viewModel.preferredStoreID
        )
    }

    private var nutrition: RecipeNutritionEstimate {
        NutritionEngine.estimateRecipeNutrition(
            recipe: currentRecipe,
            servings: selectedServings,
            productsByID: viewModel.productsByID,
            variantsByID: viewModel.variantsByID
        )
    }

    private var scale: Double {
        Double(selectedServings) / Double(max(1, currentRecipe.baseServings))
    }

    private var fridgeByProduct: [UUID: Double] {
        Dictionary(
            viewModel.fridgeItems.filter { $0.deletedAt == nil }.map { ($0.productID, $0.quantityInBaseUnit) },
            uniquingKeysWith: { max($0, $1) }
        )
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text(currentRecipe.title)
                    .font(.largeTitle.bold())
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { newHeight in
                        if newHeight > 0 { titleHeight = newHeight }
                    }

                if let path = currentRecipe.imagePath, RecipeImageStorage.loadImage(at: path) != nil {
                    RecipeImageView(path: path, contentMode: .fill)
                        .id("\(path)-\(dependencies.syncEngine.remoteRevision)")
                        .frame(maxWidth: .infinity)
                        .frame(height: 220)
                        .clipShape(RoundedRectangle(cornerRadius: CoolinarTheme.cornerMedium, style: .continuous))
                }

                if !currentRecipe.descriptionText.isEmpty || (estimate.totalCost ?? 0) > 0 || estimate.hasMissingPrices {
                    summaryCard
                }

                bentoGrid

                RecipeDifficultyCard(difficulty: currentRecipe.difficulty)

                if nutrition.hasData {
                    NutritionSummaryCard(
                        title: "КБЖУ на 1 порцию",
                        subtitle: selectedServings > 1
                            ? "Всего на \(selectedServings) порц.: \(NutritionFormatter.kcal(nutrition.total.calories)) ккал"
                            : "По сырым ингредиентам",
                        macros: nutrition.perServing,
                        footerNote: nutrition.hasMissingNutrition
                            ? "Учтено \(nutrition.coveredIngredientsCount) из \(nutrition.totalExactIngredientsCount) ингредиентов (у остальных не задано КБЖУ или вес 1 шт)"
                            : nil
                    )
                }

                ingredientsCard

                if !currentRecipe.steps.isEmpty {
                    stepsCard
                }
            }
            .padding(.horizontal)
            .padding(.top, 4)
            .padding(.bottom, 16)
        }
        .onScrollGeometryChange(for: Bool.self) { geo in
            (geo.contentOffset.y + geo.contentInsets.top) > max(24, titleHeight - 4)
        } action: { _, collapsed in
            isTitleCollapsed = collapsed
        }
        .background(CoolinarTheme.warmBackground)
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            if viewModel.items.isEmpty {
                await viewModel.load()
            }
        }
        .onChange(of: dependencies.syncEngine.remoteRevision) { _, _ in
            Task { await viewModel.load() }
        }
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text(currentRecipe.title)
                    .font(.headline)
                    .lineLimit(1)
                    .opacity(isTitleCollapsed ? 1 : 0)
                    .animation(.easeInOut(duration: 0.18), value: isTitleCollapsed)
            }

            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        if let url = SharePDFRenderer.renderRecipePDF(
                            recipe: currentRecipe,
                            servings: selectedServings,
                            productsByID: viewModel.productsByID,
                            variantsByID: viewModel.variantsByID,
                            nutrition: nutrition
                        ) {
                            shareSheetPayload = SharePayloadItem(items: [url])
                        }
                    } label: {
                        Label("Поделиться PDF", systemImage: "doc.richtext")
                    }
                    .accessibilityIdentifier("recipeDetail.sharePDFButton")

                    Button {
                        let text = ShareFormatter.formatRecipeText(
                            recipe: currentRecipe,
                            servings: selectedServings,
                            productsByID: viewModel.productsByID,
                            variantsByID: viewModel.variantsByID,
                            nutrition: nutrition
                        )
                        shareSheetPayload = SharePayloadItem(items: [text])
                    } label: {
                        Label("Поделиться текстом", systemImage: "text.alignleft")
                    }
                    .accessibilityIdentifier("recipeDetail.shareTextButton")

                    Button {
                        let text = ShareFormatter.formatRecipeText(
                            recipe: currentRecipe,
                            servings: selectedServings,
                            productsByID: viewModel.productsByID,
                            variantsByID: viewModel.variantsByID,
                            nutrition: nutrition
                        )
                        UIPasteboard.general.string = text
                        showCopiedToast("Рецепт скопирован")
                    } label: {
                        Label("Скопировать текст", systemImage: "doc.on.doc")
                    }
                    .accessibilityIdentifier("recipeDetail.copyTextButton")
                } label: {
                    Image(systemName: "square.and.arrow.up")
                }
                .accessibilityLabel("Поделиться")
                .accessibilityIdentifier("recipeDetail.shareMenu")
            }

            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    Task {
                        await viewModel.toggleFavorite(currentRecipe)
                        await onDidMutate?()
                    }
                } label: {
                    Image(systemName: currentRecipe.isFavorite ? "heart.fill" : "heart")
                        .foregroundStyle(currentRecipe.isFavorite ? CoolinarTheme.favorite : .primary)
                }
            }

            ToolbarItem(placement: .topBarTrailing) {
                Button("Изменить") {
                    isShowingEditor = true
                }
            }
        }
        .sheet(item: $shareSheetPayload) { payload in
            ActivityShareSheet(items: payload.items)
        }
        .overlay(alignment: .bottom) {
            if let toast = copiedToastText {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(CoolinarTheme.positive)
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
        .navigationDestination(isPresented: $isShowingEditor) {
            RecipeEditorView(
                householdID: viewModel.householdID,
                existingRecipe: currentRecipe,
                products: viewModel.allProducts,
                variantsByProductID: viewModel.variantsByProductID,
                fridgeProductIDs: viewModel.fridgeProductIDs
            ) { updated in
                await viewModel.saveRecipe(updated)
                await onDidMutate?()
            }
        }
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

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            if !currentRecipe.descriptionText.isEmpty {
                Text(currentRecipe.descriptionText)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            if let total = estimate.totalCost, total > 0 {
                HStack {
                    Text("Примерная стоимость")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("~\(Int(total.rounded())) \(CoolinarCurrency.currentSymbol)")
                        .font(.headline)
                        .foregroundStyle(.primary)
                    if let perServing = estimate.costPerServing, perServing > 0 {
                        Text("(~\(Int(perServing.rounded())) / порц.)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            } else if estimate.hasMissingPrices {
                HStack {
                    Text("Примерная стоимость")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Text("Нет цены у части продуктов")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .coolinarCardStyle()
    }

    private var bentoGrid: some View {
        let timeParts = RecipePrepTimeFormatter.displayParts(for: currentRecipe.prepTimeMinutes)

        return LazyVGrid(
            columns: [
                GridItem(.flexible(), spacing: 12),
                GridItem(.flexible(), spacing: 12)
            ],
            spacing: 12
        ) {
            RecipeBentoTile(title: "Категория", subtitle: currentRecipe.category.localizedTitle) {
                DishCategoryIllustration(category: currentRecipe.category, isAccent: true)
            }

            RecipeBentoTile(
                title: "Способ готовки",
                subtitle: currentRecipe.cookingMethod?.localizedTitle ?? "Не указан",
                subtitleColor: currentRecipe.cookingMethod == nil ? .secondary : .primary
            ) {
                if let method = currentRecipe.cookingMethod {
                    KitchenApplianceIllustration(method: method, isAccent: true)
                } else {
                    Text("—")
                        .font(.system(size: 30, weight: .bold, design: .rounded))
                        .foregroundStyle(.secondary)
                }
            }

            RecipeBentoTile(
                title: "Время",
                subtitle: currentRecipe.prepTimeMinutes == nil ? "Не указано" : "Приготовление",
                subtitleColor: currentRecipe.prepTimeMinutes == nil ? .secondary : .primary
            ) {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(timeParts.main)
                        .font(.system(size: 32, weight: .bold, design: .rounded).monospacedDigit())
                        .foregroundStyle(currentRecipe.prepTimeMinutes == nil ? .secondary : .primary)
                    if currentRecipe.prepTimeMinutes != nil {
                        Text(timeParts.unit)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                }
            }

            RecipeBentoTile(title: "Порции", subtitle: "Пересчёт рецепта") {
                HStack(spacing: 14) {
                    Button {
                        selectedServings = max(1, selectedServings - 1)
                    } label: {
                        Image(systemName: "minus")
                            .font(.subheadline.weight(.semibold))
                            .frame(width: 32, height: 32)
                            .background(CoolinarTheme.neutralSoft, in: Circle())
                            .foregroundStyle(.primary)
                    }
                    .buttonStyle(.plain)

                    Text("\(selectedServings)")
                        .font(.system(size: 26, weight: .bold, design: .rounded).monospacedDigit())
                        .frame(minWidth: 26)

                    Button {
                        selectedServings += 1
                    } label: {
                        Image(systemName: "plus")
                            .font(.subheadline.weight(.semibold))
                            .frame(width: 32, height: 32)
                            .background(CoolinarTheme.accent, in: Circle())
                            .foregroundStyle(CoolinarTheme.accentForeground)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var ingredientsCard: some View {
        let visibleIngredients = currentRecipe.ingredients.filter { viewModel.productsByID[$0.productID] != nil }
        let groups = Recipe.groupIngredientsByCategory(visibleIngredients, productsByID: viewModel.productsByID)

        return VStack(alignment: .leading, spacing: 12) {
            Text("Ингредиенты")
                .font(.headline)

            if groups.isEmpty {
                Text("Ингредиенты пока не добавлены")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(Array(groups.enumerated()), id: \.element.id) { groupIndex, group in
                    if groupIndex > 0 {
                        Divider()
                            .padding(.vertical, 2)
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        Text(group.category.localizedTitle)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)

                        ForEach(group.ingredients) { ing in
                            if let product = viewModel.productsByID[ing.productID] {
                                let exactNeeded = UnitConverter.toBaseUnit(
                                    quantity: ing.quantity * scale,
                                    from: ing.unit,
                                    expectedBaseUnit: product.baseUnit,
                                    gramsPerPiece: product.gramsPerPiece,
                                    gramsPerPackage: product.gramsPerPackage
                                )
                                let available: Double = {
                                    if let variantID = ing.variantID {
                                        return viewModel.fridgeItems
                                            .filter { $0.deletedAt == nil && $0.productID == product.id && $0.variantID == variantID }
                                            .reduce(0) { $0 + max(0, $1.quantityInBaseUnit) }
                                    }
                                    return viewModel.fridgeItems
                                        .filter { $0.deletedAt == nil && $0.productID == product.id }
                                        .reduce(0) { $0 + max(0, $1.quantityInBaseUnit) }
                                }()
                                let enough = exactNeeded.map { available + 0.0001 >= $0 } ?? true
                                let variant = ing.variantID.flatMap { viewModel.variantsByID[$0] }

                                HStack(spacing: 12) {
                                    ProductIconView(iconName: product.iconName, category: product.category, size: 30)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(variant.map { "\(product.name) · \($0.name)" } ?? product.name)
                                            .font(.body)
                                        if let exactNeeded, !enough, !ing.isOptional {
                                            let deficit = max(0, exactNeeded - available)
                                            Text("Не хватает \(UnitConverter.formatBaseQuantity(deficit, baseUnit: product.baseUnit))")
                                                .font(.caption)
                                                .foregroundStyle(CoolinarTheme.warning)
                                        }
                                    }
                                    Spacer()
                                    Text(
                                        UnitConverter.formatIngredientQuantity(
                                            quantity: ing.quantity * scale,
                                            unit: ing.unit,
                                            baseUnit: product.baseUnit,
                                            gramsPerPiece: product.gramsPerPiece,
                                            gramsPerPackage: product.gramsPerPackage
                                        )
                                    )
                                    .font(exactNeeded != nil ? .subheadline.weight(.medium) : .subheadline)
                                    .foregroundStyle(exactNeeded != nil ? (enough ? CoolinarTheme.positive : CoolinarTheme.warning) : .secondary)
                                }
                            }
                        }
                    }
                }
            }
        }
        .coolinarCardStyle()
    }

    private var stepsCard: some View {
        let sortedSteps = currentRecipe.steps.sorted { $0.order < $1.order }
        let numberedSteps = Self.indexedSteps(sortedSteps)

        return VStack(alignment: .leading, spacing: 14) {
            Text("Приготовление")
                .font(.headline)

            ForEach(Array(numberedSteps.enumerated()), id: \.element.step.id) { index, entry in
                let step = entry.step
                if index > 0 && step.kind == .text {
                    Divider()
                }
                if step.kind == .image {
                    if let path = step.imagePath, RecipeImageStorage.loadImage(at: path) != nil {
                        RecipeImageView(path: path, contentMode: .fill)
                            .id("\(path)-\(dependencies.syncEngine.remoteRevision)")
                            .frame(maxWidth: .infinity)
                            .frame(height: 200)
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                } else if step.kind == .timer {
                    if let sec = step.timerSeconds, sec > 0 {
                        StepTimerCard(totalSeconds: sec)
                    }
                } else {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(alignment: .top, spacing: 12) {
                            Text("\(entry.displayNumber)")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.primary)
                                .frame(width: 26, height: 26)
                                .background(CoolinarTheme.neutralSoft, in: Circle())

                            Text(step.text)
                                .font(.body)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }

                        if let sec = step.timerSeconds, sec > 0 {
                            StepTimerCard(totalSeconds: sec)
                        }
                    }
                }
            }
        }
        .coolinarCardStyle()
    }

    private static func indexedSteps(_ steps: [RecipeStep]) -> [(step: RecipeStep, displayNumber: Int)] {
        var counter = 0
        return steps.map { step in
            if step.kind == .text && !step.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                counter += 1
                return (step, counter)
            }
            return (step, 0)
        }
    }
}
