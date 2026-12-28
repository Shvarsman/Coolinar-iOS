import SwiftUI
import UIKit

private enum RecipesLayoutMode: String {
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
    @AppStorage("recipesLayoutMode") private var layoutModeRaw: String = RecipesLayoutMode.list.rawValue

    init(dependencies: AppDependencies) {
        _viewModel = State(initialValue: RecipesViewModel(dependencies: dependencies))
    }

    private var layoutMode: RecipesLayoutMode {
        RecipesLayoutMode(rawValue: layoutModeRaw) ?? .list
    }

    private var isAtRoot: Bool {
        selectedRecipe == nil && !isShowingCreator
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                filterBar

                if viewModel.filteredItems.isEmpty {
                    ContentUnavailableView(
                        emptyTitle,
                        systemImage: "book.closed",
                        description: Text("Нажмите «+», чтобы добавить свой первый рецепт.")
                    )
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
                    Image(systemName: layoutMode == .list ? "square.grid.2x2" : "list.bullet")
                }
                .accessibilityLabel(layoutMode == .list ? "Вид плиткой" : "Вид списком")
            }

            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        pendingImportedDraft = nil
                        isShowingCreator = true
                    } label: {
                        Label("Создать вручную", systemImage: "square.and.pencil")
                    }
                    .accessibilityIdentifier("recipes.addManualButton")

                    Button {
                        isShowingImportTextSheet = true
                    } label: {
                        Label("Импортировать из текста", systemImage: "doc.on.clipboard")
                    }
                    .accessibilityIdentifier("recipes.importTextButton")
                } label: {
                    Image(systemName: "plus")
                }
                .accessibilityIdentifier("recipes.addButton")
            }
        }
        .searchable(text: $viewModel.searchText, prompt: "Поиск рецепта...")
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
                initialDraft: pendingImportedDraft
            ) { newRecipe in
                await viewModel.saveRecipe(newRecipe)
            }
        }
        .navigationDestination(item: $selectedRecipe) { recipe in
            RecipeDetailView(recipe: recipe, viewModel: viewModel)
        }
    }

    @ViewBuilder
    private func recipeContextMenu(for recipe: Recipe) -> some View {
        Button {
            Task { await viewModel.toggleFavorite(recipe) }
        } label: {
            Label(
                recipe.isFavorite ? "Убрать из избранного" : "В избранное",
                systemImage: recipe.isFavorite ? "heart.slash" : "heart"
            )
        }

        Button(role: .destructive) {
            Task { await viewModel.deleteRecipe(id: recipe.id) }
        } label: {
            Label("Удалить", systemImage: "trash")
        }
    }

    private var emptyTitle: String {
        if viewModel.onlyFavorites { return "Нет избранных рецептов" }
        if viewModel.onlyReadyToCook { return "Нет рецептов из текущих запасов" }
        return "Коллекция рецептов пуста"
    }

    private var filterBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                Button {
                    viewModel.onlyReadyToCook.toggle()
                } label: {
                    Label("Могу сейчас", systemImage: viewModel.onlyReadyToCook ? "checkmark.circle.fill" : "circle")
                        .font(.subheadline.weight(viewModel.onlyReadyToCook ? .semibold : .regular))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(
                            viewModel.onlyReadyToCook ? CoolinarTheme.accent : Color(uiColor: .secondarySystemGroupedBackground),
                            in: Capsule()
                        )
                        .foregroundStyle(viewModel.onlyReadyToCook ? CoolinarTheme.accentForeground : .primary)
                }
                .buttonStyle(.plain)

                Button {
                    viewModel.onlyFavorites.toggle()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: viewModel.onlyFavorites ? "heart.fill" : "heart")
                            .foregroundStyle(viewModel.onlyFavorites ? CoolinarTheme.favorite : .primary)
                        Text("Избранное")
                    }
                        .font(.subheadline.weight(viewModel.onlyFavorites ? .semibold : .regular))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(
                            viewModel.onlyFavorites ? CoolinarTheme.accent : Color(uiColor: .secondarySystemGroupedBackground),
                            in: Capsule()
                        )
                        .foregroundStyle(viewModel.onlyFavorites ? CoolinarTheme.accentForeground : .primary)
                }
                .buttonStyle(.plain)

                categoryChip(title: "Все", category: nil)
                ForEach(RecipeCategory.allCases, id: \.self) { category in
                    categoryChip(title: category.localizedTitle, category: category)
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
        }
    }

    private func categoryChip(title: String, category: RecipeCategory?) -> some View {
        let isSelected = viewModel.selectedCategory == category
        return Button {
            viewModel.selectedCategory = category
        } label: {
            Text(title)
                .font(.subheadline.weight(isSelected ? .semibold : .regular))
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(
                    isSelected ? CoolinarTheme.accent : Color(uiColor: .secondarySystemGroupedBackground),
                    in: Capsule()
                )
                .foregroundStyle(isSelected ? CoolinarTheme.accentForeground : .primary)
        }
        .buttonStyle(.plain)
    }
}

private struct RecipeListCard: View {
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
                    ZStack {
                        item.recipe.category.accentColor.opacity(0.11)
                        DishCategoryIllustration(category: item.recipe.category, isAccent: true)
                            .scaleEffect(1.25)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 140)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: 140)
            .overlay(alignment: .topLeading) {
                HStack(spacing: 4) {
                    Image(systemName: item.isReadyToCook ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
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
                    Image(systemName: item.recipe.isFavorite ? "heart.fill" : "heart")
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
            return "\(item.recipe.category.localizedTitle) • \(time) мин"
        }
        return "\(item.recipe.category.localizedTitle) • \(item.recipe.difficulty.localizedTitle)"
    }
}

private struct RecipeGridCard: View {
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
                    ZStack {
                        item.recipe.category.accentColor.opacity(0.11)
                        DishCategoryIllustration(category: item.recipe.category, isAccent: true)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 118)
                }

                Button(action: onToggleFavorite) {
                    Image(systemName: item.recipe.isFavorite ? "heart.fill" : "heart")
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
                        Label("\(time) мин", systemImage: "clock")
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
