import SwiftUI
import UIKit

struct RecipeDetailView: View {
    let recipe: Recipe
    @Bindable var viewModel: RecipesViewModel

    @State private var selectedServings: Int
    @State private var isShowingCookSheet = false
    @State private var isShowingCookingMode = false
    @State private var isShowingEditor = false

    init(recipe: Recipe, viewModel: RecipesViewModel) {
        self.recipe = recipe
        self.viewModel = viewModel
        _selectedServings = State(initialValue: recipe.baseServings)
    }

    private var currentRecipe: Recipe {
        viewModel.items.first(where: { $0.id == recipe.id })?.recipe ?? recipe
    }

    private var estimate: RecipeCostEstimate {
        CostAndDeductionEngine.estimateRecipeCost(
            recipe: currentRecipe,
            servings: selectedServings,
            productsByID: viewModel.productsByID,
            fridgeItems: viewModel.fridgeItems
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
                if let path = currentRecipe.imagePath, RecipeImageStorage.loadImage(at: path) != nil {
                    RecipeImageView(path: path, contentMode: .fill)
                        .frame(maxWidth: .infinity)
                        .frame(height: 220)
                        .clipShape(RoundedRectangle(cornerRadius: CoolinarTheme.cornerMedium, style: .continuous))
                }
                headerCard
                ingredientsCard
                if !currentRecipe.steps.isEmpty {
                    stepsCard
                }

                VStack(spacing: 10) {
                    if !currentRecipe.steps.isEmpty {
                        Button {
                            isShowingCookingMode = true
                        } label: {
                            Label("Начать готовку по шагам", systemImage: "play.fill")
                                .font(.body.weight(.semibold))
                                .foregroundStyle(.white)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 6)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(CoolinarTheme.olive)
                    }

                    Button {
                        isShowingCookSheet = true
                    } label: {
                        Label("Приготовить и положить в холодильник", systemImage: "flame.fill")
                            .font(.body.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                    }
                    .buttonStyle(.bordered)
                    .tint(CoolinarTheme.olive)
                }
            }
            .padding()
        }
        .background(CoolinarTheme.warmBackground)
        .navigationTitle(currentRecipe.title)
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    Task { await viewModel.toggleFavorite(currentRecipe) }
                } label: {
                    Image(systemName: currentRecipe.isFavorite ? "heart.fill" : "heart")
                        .foregroundStyle(currentRecipe.isFavorite ? CoolinarTheme.olive : .primary)
                }

                Button("Изменить") {
                    isShowingEditor = true
                }
            }
        }
        .fullScreenCover(isPresented: $isShowingCookingMode) {
            CookingModeView(recipe: currentRecipe) {
                isShowingCookSheet = true
            }
        }
        .sheet(isPresented: $isShowingCookSheet) {
            CookBatchSheet(
                recipe: currentRecipe,
                initialServings: selectedServings,
                productsByID: viewModel.productsByID,
                fridgeItems: viewModel.fridgeItems
            ) { cookedServings in
                await viewModel.cookBatch(recipe: currentRecipe, servings: cookedServings)
            }
        }
        .sheet(isPresented: $isShowingEditor) {
            RecipeEditorView(
                householdID: viewModel.householdID,
                existingRecipe: currentRecipe,
                products: viewModel.allProducts,
                fridgeProductIDs: viewModel.fridgeProductIDs
            ) { updated in
                await viewModel.saveRecipe(updated)
            }
        }
    }

    private var headerCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Text(currentRecipe.category.localizedTitle)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(CoolinarTheme.olive)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(CoolinarTheme.olive.opacity(0.12), in: Capsule())

                Text(currentRecipe.difficulty.localizedTitle)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color(uiColor: .tertiarySystemFill), in: Capsule())

                if let minutes = currentRecipe.prepTimeMinutes {
                    Label("\(minutes) мин", systemImage: "clock")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                if let total = estimate.totalCost, total > 0 {
                    Text("~\(Int(total.rounded())) \(CoolinarCurrency.defaultCode)")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                }
            }

            if let method = currentRecipe.cookingMethod {
                HStack(spacing: 8) {
                    if let img = UIImage(named: method.iconAssetName) {
                        Image(uiImage: img)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 20, height: 20)
                    }
                    Text("Способ: \(method.localizedTitle)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            if !currentRecipe.descriptionText.isEmpty {
                Text(currentRecipe.descriptionText)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Divider()

            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Порции")
                        .font(.subheadline.weight(.medium))
                    if let perServing = estimate.costPerServing, perServing > 0 {
                        Text("~\(Int(perServing.rounded())) \(CoolinarCurrency.defaultCode) / порция")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                HStack(spacing: 14) {
                    Button {
                        selectedServings = max(1, selectedServings - 1)
                    } label: {
                        Image(systemName: "minus")
                            .font(.subheadline.weight(.semibold))
                            .frame(width: 34, height: 34)
                            .background(CoolinarTheme.olive.opacity(0.12), in: Circle())
                            .foregroundStyle(CoolinarTheme.olive)
                    }
                    .buttonStyle(.plain)

                    Text("\(selectedServings)")
                        .font(.title3.weight(.bold))
                        .frame(minWidth: 24)

                    Button {
                        selectedServings += 1
                    } label: {
                        Image(systemName: "plus")
                            .font(.subheadline.weight(.semibold))
                            .frame(width: 34, height: 34)
                            .background(CoolinarTheme.olive, in: Circle())
                            .foregroundStyle(.white)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .coolinarCardStyle()
    }

    private var ingredientsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Ингредиенты")
                .font(.headline)

            if currentRecipe.ingredients.isEmpty {
                Text("Ингредиенты пока не добавлены")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(currentRecipe.ingredients.sorted { $0.sortOrder < $1.sortOrder }) { ing in
                    if let product = viewModel.productsByID[ing.productID] {
                        let exactNeeded = UnitConverter.toBaseUnit(
                            quantity: ing.quantity * scale,
                            from: ing.unit,
                            expectedBaseUnit: product.baseUnit
                        )
                        let available = fridgeByProduct[product.id] ?? 0
                        let enough = exactNeeded.map { available + 0.0001 >= $0 } ?? true

                        HStack(spacing: 12) {
                            ProductIconView(iconName: product.iconName, category: product.category, size: 30)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(product.name)
                                    .font(.body)
                                if let exactNeeded, !enough, !ing.isOptional {
                                    let deficit = max(0, exactNeeded - available)
                                    Text("Не хватает \(UnitConverter.formatBaseQuantity(deficit, baseUnit: product.baseUnit))")
                                        .font(.caption)
                                        .foregroundStyle(CoolinarTheme.warmAmber)
                                }
                            }
                            Spacer()
                            if let exactNeeded {
                                Text(UnitConverter.formatBaseQuantity(exactNeeded, baseUnit: product.baseUnit))
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(enough ? CoolinarTheme.olive : CoolinarTheme.warmAmber)
                            } else {
                                Text(ing.unit.localizedShortTitle)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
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

            ForEach(numberedSteps, id: \.step.id) { entry in
                let step = entry.step
                if step.kind == .image {
                    if let path = step.imagePath, RecipeImageStorage.loadImage(at: path) != nil {
                        RecipeImageView(path: path, contentMode: .fill)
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
                                .foregroundStyle(CoolinarTheme.olive)
                                .frame(width: 24, height: 24)
                                .background(CoolinarTheme.olive.opacity(0.12), in: Circle())

                            Text(step.text)
                                .font(.body)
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
