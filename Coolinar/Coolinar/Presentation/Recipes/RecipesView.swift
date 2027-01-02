import SwiftUI
import UIKit

enum RecipesLayoutMode: String {
    case list
    case grid
}

struct RecipesView: View {
    @Environment(AppDependencies.self) private var dependencies
    @State private var viewModel: RecipesViewModel
    @State private var isShowingCreator = false
    @State private var isShowingImportTextSheet = false
    @State private var pendingImportedDraft: ParsedRecipeDraft?
    @State private var selectedRecipe: Recipe?
    @State private var selectedCategoryDestination: RecipeCategory?
    @State private var isShowingAllCategories = false
    @State private var recipePendingDelete: Recipe?
    @AppStorage("recipesLayoutMode") private var layoutModeRaw: String = RecipesLayoutMode.list.rawValue

    init(dependencies: AppDependencies) {
        _viewModel = State(initialValue: RecipesViewModel(dependencies: dependencies))
    }

    private var layoutMode: RecipesLayoutMode {
        RecipesLayoutMode(rawValue: layoutModeRaw) ?? .list
    }

    private var isAtRoot: Bool {
        selectedRecipe == nil && !isShowingCreator && selectedCategoryDestination == nil && !isShowingAllCategories
    }

    private var isSearching: Bool {
        !viewModel.searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                if !isSearching {
                    categoriesCarouselSection
                        .transition(.opacity.combined(with: .move(edge: .top)))
                }

                RecipeFilterSortBar(
                    sortOption: $viewModel.sortOption,
                    onlyReadyToCook: $viewModel.onlyReadyToCook,
                    onlyFavorites: $viewModel.onlyFavorites,
                    selectedCookingMethod: $viewModel.selectedCookingMethod,
                    selectedDifficulty: $viewModel.selectedDifficulty
                )

                if viewModel.filteredItems.isEmpty {
                    ContentUnavailableView {
                        VStack(spacing: 12) {
                            CoolinarIconView(icon: .tabRecipes, size: CoolinarIconSize.empty)
                                .foregroundStyle(.secondary)
                            Text(emptyTitle)
                        }
                    } description: {
                        Text("Нажмите «+», чтобы добавить свой первый рецепт.")
                    }
                    .padding(.top, 48)
                } else if layoutMode == .grid {
                    LazyVGrid(
                        columns: [
                            GridItem(.flexible(), spacing: 12),
                            GridItem(.flexible(), spacing: 12)
                        ],
                        spacing: 12
                    ) {
                        ForEach(viewModel.filteredItems) { item in
                            Button {
                                selectedRecipe = item.recipe
                            } label: {
                                RecipeGridCard(item: item) {
                                    Task { await viewModel.toggleFavorite(item.recipe) }
                                }
                            }
                            .buttonStyle(.plain)
                            .contextMenu {
                                recipeContextMenu(for: item.recipe)
                            }
                        }
                    }
                    .padding(.horizontal)
                    .padding(.vertical, 8)
                } else {
                    LazyVStack(spacing: 14) {
                        ForEach(viewModel.filteredItems) { item in
                            Button {
                                selectedRecipe = item.recipe
                            } label: {
                                RecipeListCard(item: item) {
                                    Task { await viewModel.toggleFavorite(item.recipe) }
                                }
                            }
                            .buttonStyle(.plain)
                            .contextMenu {
                                recipeContextMenu(for: item.recipe)
                            }
                        }
                    }
                    .padding(.horizontal)
                    .padding(.vertical, 8)
                }
            }
        }
        .background(CoolinarTheme.warmBackground)
        .navigationTitle("Рецепты")
        .toolbarVisibility(isAtRoot ? .visible : .hidden, for: .tabBar)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    withAnimation(.snappy) {
                        layoutModeRaw = (layoutMode == .list ? RecipesLayoutMode.grid : RecipesLayoutMode.list).rawValue
                    }
                } label: {
                    CoolinarIconView(icon: layoutMode == .list ? .grid : .list, size: CoolinarIconSize.toolbar)
                }
                .accessibilityLabel(layoutMode == .list ? "Вид плиткой" : "Вид списком")
            }

            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        pendingImportedDraft = nil
                        isShowingCreator = true
                    } label: {
                        Label("Создать вручную", image: CoolinarIcon.edit.rawValue)
                    }
                    .accessibilityIdentifier("recipes.addManualButton")

                    Button {
                        isShowingImportTextSheet = true
                    } label: {
                        Label("Импортировать из текста", image: CoolinarIcon.clipboard.rawValue)
                    }
                    .accessibilityIdentifier("recipes.importTextButton")
                } label: {
                    CoolinarIconView(icon: .plus, size: CoolinarIconSize.toolbar)
                }
                .accessibilityIdentifier("recipes.addButton")
            }
        }
        .searchable(text: $viewModel.searchText, prompt: "Поиск рецепта...")
        .animation(.snappy(duration: 0.2), value: isSearching)
        .task {
            await viewModel.load()
        }
        .onChange(of: dependencies.syncEngine.remoteRevision) { _, _ in
            Task { await viewModel.load() }
        }
        .onChange(of: isShowingCreator) { _, isPresented in
            if !isPresented {
                pendingImportedDraft = nil
            }
        }
        .sheet(
            isPresented: $isShowingImportTextSheet,
            onDismiss: {
                if pendingImportedDraft != nil {
                    isShowingCreator = true
                }
            }
        ) {
            ImportRecipeTextSheet(products: viewModel.allProducts) { draft in
                pendingImportedDraft = draft
            }
            .coolinarKeyboardDismissable()
        }
        .navigationDestination(isPresented: $isShowingCreator) {
            RecipeEditorView(
                householdID: viewModel.householdID,
                existingRecipe: nil,
                products: viewModel.allProducts,
                variantsByProductID: viewModel.variantsByProductID,
                fridgeProductIDs: viewModel.fridgeProductIDs,
                fridgeQuantityByProductID: viewModel.fridgeQuantityByProductID,
                frequentScoreByProductID: viewModel.frequentScoreByProductID,
                initialDraft: pendingImportedDraft
            ) { newRecipe in
                await viewModel.saveRecipe(newRecipe)
            }
        }
        .navigationDestination(item: $selectedRecipe) { recipe in
            RecipeDetailView(recipe: recipe, viewModel: viewModel)
        }
        .navigationDestination(isPresented: $isShowingAllCategories) {
            RecipeCategoriesGridView(viewModel: viewModel)
        }
        .navigationDestination(item: $selectedCategoryDestination) { category in
            RecipeCategoryDetailView(category: category, viewModel: viewModel)
        }
        .alert(
            "Удалить рецепт «\(recipePendingDelete?.title ?? "")»?",
            isPresented: Binding(
                get: { recipePendingDelete != nil },
                set: { if !$0 { recipePendingDelete = nil } }
            )
        ) {
            Button("Удалить", role: .destructive) {
                guard let target = recipePendingDelete else { return }
                recipePendingDelete = nil
                Task { await viewModel.deleteRecipe(id: target.id) }
            }
            Button("Отмена", role: .cancel) {
                recipePendingDelete = nil
            }
        } message: {
            Text("Рецепт будет удалён из вашей коллекции. Это действие нельзя отменить.")
        }
    }

    @ViewBuilder
    private func recipeContextMenu(for recipe: Recipe) -> some View {
        Button {
            Task { await viewModel.toggleFavorite(recipe) }
        } label: {
            Label(
                recipe.isFavorite ? "Убрать из избранного" : "В избранное",
                image: recipe.isFavorite ? CoolinarIcon.heartSlash.rawValue : CoolinarIcon.heart.rawValue
            )
        }

        Button(role: .destructive) {
            recipePendingDelete = recipe
        } label: {
            Label("Удалить", image: CoolinarIcon.trash.rawValue)
        }
    }

    private var emptyTitle: String {
        if isSearching { return "Ничего не найдено" }
        if viewModel.onlyFavorites { return "Нет избранных рецептов" }
        if viewModel.onlyReadyToCook { return "Нет рецептов из текущих запасов" }
        if viewModel.selectedCookingMethod != nil || viewModel.selectedDifficulty != nil {
            return "Нет рецептов по выбранным фильтрам"
        }
        return "Коллекция рецептов пуста"
    }

    private var categoriesCarouselSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Категории")
                    .font(.headline)
                    .foregroundStyle(.primary)

                Spacer()

                Button {
                    isShowingAllCategories = true
                } label: {
                    HStack(spacing: 3) {
                        Text("Все")
                        CoolinarIconView(icon: .chevronRight, size: CoolinarIconSize.micro)
                            .font(.caption.weight(.semibold))
                    }
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("recipes.allCategoriesButton")
            }
            .padding(.horizontal)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 10) {
                    ForEach(RecipeCategory.allCases, id: \.self) { category in
                        Button {
                            selectedCategoryDestination = category
                        } label: {
                            RecipeCategoryPhotoCard(
                                category: category,
                                count: viewModel.recipeCount(for: category),
                                cornerRadius: 16
                            )
                            .frame(width: 152, height: 108)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("recipes.categoryCard.\(category.rawValue)")
                    }
                }
                .padding(.horizontal)
            }
        }
        .padding(.top, 8)
        .padding(.bottom, 6)
    }
}

struct RecipeListCard: View {
    let item: RecipeDisplayItem
    let onToggleFavorite: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack {
                if let path = item.recipe.imagePath, RecipeImageStorage.loadImage(at: path) != nil {
                    RecipeImageView(path: path, contentMode: .fill)
                        .frame(maxWidth: .infinity)
                        .frame(height: 140)
                        .clipped()
                } else {
                    RecipeCategoryThumbnailPlaceholder(category: item.recipe.category, iconSize: 108)
                        .frame(maxWidth: .infinity)
                        .frame(height: 140)
                        .clipped()
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 140)
            .overlay(alignment: .topLeading) {
                HStack(spacing: 4) {
                    CoolinarIconView(icon: item.isReadyToCook ? .checkmarkCircle : .exclamationCircle, size: CoolinarIconSize.inline)
                        .font(.caption2.weight(.semibold))
                    Text(item.availabilityText)
                        .font(.caption.weight(.semibold))
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                }
                .foregroundStyle(item.isReadyToCook ? CoolinarTheme.positive : CoolinarTheme.warning)
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(Color(uiColor: .systemBackground).opacity(0.92), in: Capsule())
                .padding(10)
            }
            .overlay(alignment: .topTrailing) {
                Button(action: onToggleFavorite) {
                    CoolinarIconView(icon: item.recipe.isFavorite ? .heartFill : .heart, size: CoolinarIconSize.control)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(item.recipe.isFavorite ? CoolinarTheme.favorite : .primary)
                        .frame(width: 32, height: 32)
                        .background(.ultraThinMaterial, in: Circle())
                }
                .buttonStyle(.plain)
                .padding(10)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(item.recipe.title)
                    .font(.headline)
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)

                HStack(spacing: 8) {
                    Text(metaSummary)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)

                    Spacer(minLength: 8)

                    if item.formattedCaloriesPerServing != nil || item.formattedCostPerServing != nil {
                        HStack(spacing: 6) {
                            if let kcal = item.formattedCaloriesPerServing {
                                Text(kcal)
                                    .foregroundStyle(.secondary)
                            }
                            if let cost = item.formattedCostPerServing {
                                Text(cost)
                                    .foregroundStyle(.primary)
                            }
                        }
                        .font(.caption.weight(.semibold))
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
        }
        .background(CoolinarTheme.cardSurface)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.06), lineWidth: 1)
        )
    }

    private var metaSummary: String {
        if let time = item.recipe.prepTimeMinutes {
            return "\(item.recipe.category.localizedTitle) • \(RecipePrepTimeFormatter.formatted(time))"
        }
        return "\(item.recipe.category.localizedTitle) • \(item.recipe.difficulty.localizedTitle)"
    }
}

struct RecipeGridCard: View {
    let item: RecipeDisplayItem
    let onToggleFavorite: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .topTrailing) {
                if let path = item.recipe.imagePath, RecipeImageStorage.loadImage(at: path) != nil {
                    RecipeImageView(path: path, contentMode: .fill)
                        .frame(maxWidth: .infinity)
                        .frame(height: 118)
                        .clipped()
                } else {
                    RecipeCategoryThumbnailPlaceholder(category: item.recipe.category, iconSize: 88)
                        .frame(maxWidth: .infinity)
                        .frame(height: 118)
                        .clipped()
                }

                Button(action: onToggleFavorite) {
                    CoolinarIconView(icon: item.recipe.isFavorite ? .heartFill : .heart, size: CoolinarIconSize.control)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(item.recipe.isFavorite ? CoolinarTheme.favorite : .primary)
                        .frame(width: 32, height: 32)
                        .background(.ultraThinMaterial, in: Circle())
                }
                .buttonStyle(.plain)
                .padding(8)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(item.recipe.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, minHeight: 36, alignment: .topLeading)

                HStack(spacing: 4) {
                    if let time = item.recipe.prepTimeMinutes {
                        CoolinarLabel(RecipePrepTimeFormatter.formatted(time), icon: .clock, size: CoolinarIconSize.inline, spacing: 4)
                            .lineLimit(1)
                    } else {
                        Text(item.recipe.difficulty.localizedTitle)
                            .lineLimit(1)
                    }
                    Spacer()
                    if let cost = item.formattedCostPerServing {
                        Text(cost)
                            .fontWeight(.medium)
                            .lineLimit(1)
                    } else if let kcal = item.formattedCaloriesPerServing {
                        Text(kcal)
                            .fontWeight(.medium)
                            .lineLimit(1)
                    }
                }
                .font(.caption2)
                .foregroundStyle(.secondary)

                Text(item.isReadyToCook ? "Можно готовить" : item.availabilityText)
                    .font(.caption2.weight(.medium))
                    .lineLimit(1)
                    .foregroundStyle(item.isReadyToCook ? CoolinarTheme.positive : CoolinarTheme.warning)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(
                        (item.isReadyToCook ? CoolinarTheme.positive : CoolinarTheme.warning).opacity(0.12),
                        in: Capsule()
                    )
            }
            .padding(10)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            CoolinarTheme.cardSurface,
            in: RoundedRectangle(cornerRadius: 18, style: .continuous)
        )
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}
