import SwiftUI

extension RecipeCategory {
    var photoAssetName: String {
        "recipe_cat_\(rawValue)"
    }
}

struct RecipeCategoryPhotoCard: View {
    let category: RecipeCategory
    let count: Int
    var cornerRadius: CGFloat = 16

    var body: some View {
        ZStack {
            Color.clear
                .overlay(
                    Image(category.photoAssetName)
                        .resizable()
                        .scaledToFill()
                )
                .clipped()

            LinearGradient(
                colors: [
                    Color.black.opacity(0.0),
                    Color.black.opacity(0.18),
                    Color.black.opacity(0.78)
                ],
                startPoint: .top,
                endPoint: .bottom
            )

            VStack(alignment: .leading) {
                HStack {
                    Spacer()
                    Text("\(count)")
                        .font(.caption2.weight(.semibold).monospacedDigit())
                        .foregroundStyle(.white)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(Color.black.opacity(0.45), in: Capsule())
                }

                Spacer()

                Text(category.localizedTitle)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
                    .multilineTextAlignment(.leading)
            }
            .padding(10)
        }
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
        )
        .contentShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
    }
}

struct RecipeFilterSortBar: View {
    @Environment(\.coolinarAccent) private var sectionAccent
    @Binding var sortOption: RecipeSortOption
    @Binding var onlyReadyToCook: Bool
    @Binding var onlyFavorites: Bool
    @Binding var selectedCookingMethod: CookingMethod?
    @Binding var selectedDifficulty: RecipeDifficulty?

    private var hasActiveControls: Bool {
        sortOption != .titleAsc ||
        onlyReadyToCook ||
        onlyFavorites ||
        selectedCookingMethod != nil ||
        selectedDifficulty != nil
    }

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                Menu {
                    ForEach(RecipeSortOption.allCases) { option in
                        Button {
                            sortOption = option
                        } label: {
                            if sortOption == option {
                                Label(option.menuTitle, image: CoolinarIcon.checkmark.rawValue)
                            } else {
                                Text(option.menuTitle)
                            }
                        }
                    }
                } label: {
                    let isActive = sortOption != .titleAsc
                    HStack(spacing: 4) {
                        CoolinarIconView(icon: .sort, size: CoolinarIconSize.inline)
                            .font(.caption.weight(.semibold))
                        Text(sortOption.shortTitle)
                        CoolinarIconView(icon: .chevronDown, size: CoolinarIconSize.micro)
                            .font(.caption2.weight(.semibold))
                    }
                    .font(.subheadline.weight(isActive ? .semibold : .regular))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(
                        isActive ? sectionAccent.accent : Color(uiColor: .secondarySystemGroupedBackground),
                        in: Capsule()
                    )
                    .foregroundStyle(isActive ? sectionAccent.foreground : .primary)
                }
                .accessibilityIdentifier("recipes.sortMenu")

                Button {
                    onlyReadyToCook.toggle()
                } label: {
                    CoolinarLabel("Могу сейчас", icon: onlyReadyToCook ? .checkmarkCircle : .circle, size: CoolinarIconSize.inline)
                        .font(.subheadline.weight(onlyReadyToCook ? .semibold : .regular))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(
                            onlyReadyToCook ? sectionAccent.accent : Color(uiColor: .secondarySystemGroupedBackground),
                            in: Capsule()
                        )
                        .foregroundStyle(onlyReadyToCook ? sectionAccent.foreground : .primary)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("recipes.filterReady")

                Button {
                    onlyFavorites.toggle()
                } label: {
                    HStack(spacing: 5) {
                        CoolinarIconView(icon: onlyFavorites ? .heartFill : .heart, size: CoolinarIconSize.inline)
                            .foregroundStyle(onlyFavorites ? CoolinarTheme.favorite : .primary)
                        Text("Избранное")
                    }
                    .font(.subheadline.weight(onlyFavorites ? .semibold : .regular))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(
                        onlyFavorites ? sectionAccent.accent : Color(uiColor: .secondarySystemGroupedBackground),
                        in: Capsule()
                    )
                    .foregroundStyle(onlyFavorites ? sectionAccent.foreground : .primary)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("recipes.filterFavorites")

                Menu {
                    Button {
                        selectedCookingMethod = nil
                    } label: {
                        if selectedCookingMethod == nil {
                            Label("Любой", image: CoolinarIcon.checkmark.rawValue)
                        } else {
                            Text("Любой")
                        }
                    }
                    Divider()
                    ForEach(CookingMethod.allCases, id: \.self) { method in
                        Button {
                            selectedCookingMethod = method
                        } label: {
                            if selectedCookingMethod == method {
                                Label(method.localizedTitle, image: CoolinarIcon.checkmark.rawValue)
                            } else {
                                Text(method.localizedTitle)
                            }
                        }
                    }
                } label: {
                    let isActive = selectedCookingMethod != nil
                    HStack(spacing: 4) {
                        Text(selectedCookingMethod?.localizedTitle ?? "Способ готовки")
                        CoolinarIconView(icon: .chevronDown, size: CoolinarIconSize.micro)
                            .font(.caption2.weight(.semibold))
                    }
                    .font(.subheadline.weight(isActive ? .semibold : .regular))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(
                        isActive ? sectionAccent.accent : Color(uiColor: .secondarySystemGroupedBackground),
                        in: Capsule()
                    )
                    .foregroundStyle(isActive ? sectionAccent.foreground : .primary)
                }
                .accessibilityIdentifier("recipes.filterCookingMethod")

                Menu {
                    Button {
                        selectedDifficulty = nil
                    } label: {
                        if selectedDifficulty == nil {
                            Label("Любая", image: CoolinarIcon.checkmark.rawValue)
                        } else {
                            Text("Любая")
                        }
                    }
                    Divider()
                    ForEach(RecipeDifficulty.allCases, id: \.self) { level in
                        Button {
                            selectedDifficulty = level
                        } label: {
                            if selectedDifficulty == level {
                                Label(level.localizedTitle, image: CoolinarIcon.checkmark.rawValue)
                            } else {
                                Text(level.localizedTitle)
                            }
                        }
                    }
                } label: {
                    let isActive = selectedDifficulty != nil
                    HStack(spacing: 4) {
                        Text(selectedDifficulty?.localizedTitle ?? "Сложность")
                        CoolinarIconView(icon: .chevronDown, size: CoolinarIconSize.micro)
                            .font(.caption2.weight(.semibold))
                    }
                    .font(.subheadline.weight(isActive ? .semibold : .regular))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(
                        isActive ? sectionAccent.accent : Color(uiColor: .secondarySystemGroupedBackground),
                        in: Capsule()
                    )
                    .foregroundStyle(isActive ? sectionAccent.foreground : .primary)
                }
                .accessibilityIdentifier("recipes.filterDifficulty")

                if hasActiveControls {
                    Button {
                        withAnimation(.snappy) {
                            sortOption = .titleAsc
                            onlyReadyToCook = false
                            onlyFavorites = false
                            selectedCookingMethod = nil
                            selectedDifficulty = nil
                        }
                    } label: {
                        CoolinarLabel("Сбросить", icon: .closeCircle, size: CoolinarIconSize.inline, spacing: 4)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
        }
    }
}

struct RecipeCategoriesGridView: View {
    @Bindable var viewModel: RecipesViewModel
    @State private var selectedCategory: RecipeCategory?

    var body: some View {
        ScrollView {
            LazyVGrid(
                columns: [
                    GridItem(.flexible(), spacing: 12),
                    GridItem(.flexible(), spacing: 12)
                ],
                spacing: 12
            ) {
                ForEach(RecipeCategory.allCases, id: \.self) { category in
                    Button {
                        selectedCategory = category
                    } label: {
                        RecipeCategoryPhotoCard(
                            category: category,
                            count: viewModel.recipeCount(for: category),
                            cornerRadius: 16
                        )
                        .aspectRatio(4.0 / 3.0, contentMode: .fit)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("recipes.gridCategory.\(category.rawValue)")
                }
            }
            .padding()
        }
        .background(CoolinarTheme.warmBackground)
        .navigationTitle("Категории")
        .navigationBarTitleDisplayMode(.inline)
        .coolinarBackButton()
        .navigationDestination(item: $selectedCategory) { category in
            RecipeCategoryDetailView(category: category, viewModel: viewModel)
        }
    }
}

struct RecipeCategoryDetailView: View {
    let category: RecipeCategory
    @Bindable var viewModel: RecipesViewModel

    @State private var searchText = ""
    @State private var sortOption: RecipeSortOption = .titleAsc
    @State private var onlyReadyToCook = false
    @State private var onlyFavorites = false
    @State private var selectedCookingMethod: CookingMethod?
    @State private var selectedDifficulty: RecipeDifficulty?
    @State private var selectedRecipe: Recipe?
    @State private var isShowingCreator = false
    @State private var isShowingImportTextSheet = false
    @State private var pendingImportedDraft: ParsedRecipeDraft?
    @State private var recipePendingDelete: Recipe?
    @AppStorage("recipesLayoutMode") private var layoutModeRaw: String = RecipesLayoutMode.list.rawValue

    private var layoutMode: RecipesLayoutMode {
        RecipesLayoutMode(rawValue: layoutModeRaw) ?? .list
    }

    private var displayedItems: [RecipeDisplayItem] {
        viewModel.filteredAndSortedItems(
            category: category,
            searchText: searchText,
            onlyReadyToCook: onlyReadyToCook,
            onlyFavorites: onlyFavorites,
            cookingMethod: selectedCookingMethod,
            difficulty: selectedDifficulty,
            sortOption: sortOption
        )
    }

    private var emptyTitle: String {
        if !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return "Ничего не найдено"
        }
        if onlyFavorites { return "Нет избранных рецептов" }
        if onlyReadyToCook { return "Нет рецептов из текущих запасов" }
        if selectedCookingMethod != nil || selectedDifficulty != nil {
            return "Нет рецептов по выбранным фильтрам"
        }
        return "В этой категории пока пусто"
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                RecipeFilterSortBar(
                    sortOption: $sortOption,
                    onlyReadyToCook: $onlyReadyToCook,
                    onlyFavorites: $onlyFavorites,
                    selectedCookingMethod: $selectedCookingMethod,
                    selectedDifficulty: $selectedDifficulty
                )

                if displayedItems.isEmpty {
                    ContentUnavailableView {
                        VStack(spacing: 12) {
                            CoolinarIconView(icon: .tabRecipes, size: CoolinarIconSize.empty)
                                .foregroundStyle(.secondary)
                            Text(emptyTitle)
                        }
                    } description: {
                        Text("Нажмите «+», чтобы добавить рецепт в категорию «\(category.localizedTitle)».")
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
                        ForEach(displayedItems) { item in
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
                        ForEach(displayedItems) { item in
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
        .navigationTitle(category.localizedTitle)
        .navigationBarTitleDisplayMode(.inline)
        .coolinarBackButton()
        .searchable(text: $searchText, prompt: "Поиск в категории...")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    withAnimation(.snappy) {
                        layoutModeRaw = (layoutMode == .list ? RecipesLayoutMode.grid : RecipesLayoutMode.list).rawValue
                    }
                } label: {
                    CoolinarIconView(icon: layoutMode == .list ? .grid : .list, size: CoolinarIconSize.toolbar)
                        .foregroundStyle(.primary)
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

                    Button {
                        isShowingImportTextSheet = true
                    } label: {
                        Label("Импортировать из текста", image: CoolinarIcon.clipboard.rawValue)
                    }
                } label: {
                    CoolinarIconView(icon: .plus, size: CoolinarIconSize.toolbar)
                        .foregroundStyle(.primary)
                }
            }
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
                initialDraft: pendingImportedDraft,
                initialCategory: category
            ) { newRecipe in
                await viewModel.saveRecipe(newRecipe)
            }
        }
        .navigationDestination(item: $selectedRecipe) { recipe in
            RecipeDetailView(recipe: recipe, viewModel: viewModel)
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
}
