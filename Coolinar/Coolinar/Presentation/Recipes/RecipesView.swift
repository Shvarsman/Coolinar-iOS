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
        VStack(spacing: 0) {
            filterBar

            if viewModel.filteredItems.isEmpty {
                ContentUnavailableView(
                    emptyTitle,
                    systemImage: "book.closed",
                    description: Text("Нажмите «+», чтобы добавить свой первый рецепт.")
                )
            } else {
                ScrollView {
                    if layoutMode == .grid {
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
                        LazyVStack(spacing: 12) {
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
        }
        .background(CoolinarTheme.warmBackground)
        .navigationTitle("Рецепты")
        .toolbarVisibility(isAtRoot ? .visible : .hidden, for: .tabBar)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button {
                    withAnimation(.snappy) {
                        layoutModeRaw = (layoutMode == .list ? RecipesLayoutMode.grid : RecipesLayoutMode.list).rawValue
                    }
                } label: {
                    Image(systemName: layoutMode == .list ? "square.grid.2x2" : "list.bullet")
                }
                .accessibilityLabel(layoutMode == .list ? "Вид плиткой" : "Вид списком")

                Button {
                    isShowingCreator = true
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
        .navigationDestination(isPresented: $isShowingCreator) {
            RecipeEditorView(
                householdID: viewModel.householdID,
                existingRecipe: nil,
                products: viewModel.allProducts,
                variantsByProductID: viewModel.variantsByProductID,
                fridgeProductIDs: viewModel.fridgeProductIDs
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
                            viewModel.onlyReadyToCook ? CoolinarTheme.olive : Color(uiColor: .secondarySystemGroupedBackground),
                            in: Capsule()
                        )
                        .foregroundStyle(viewModel.onlyReadyToCook ? .white : .primary)
                }
                .buttonStyle(.plain)

                Button {
                    viewModel.onlyFavorites.toggle()
                } label: {
                    Label("Избранное", systemImage: viewModel.onlyFavorites ? "heart.fill" : "heart")
                        .font(.subheadline.weight(viewModel.onlyFavorites ? .semibold : .regular))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(
                            viewModel.onlyFavorites ? CoolinarTheme.olive : Color(uiColor: .secondarySystemGroupedBackground),
                            in: Capsule()
                        )
                        .foregroundStyle(viewModel.onlyFavorites ? .white : .primary)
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
                    isSelected ? CoolinarTheme.olive : Color(uiColor: .secondarySystemGroupedBackground),
                    in: Capsule()
                )
                .foregroundStyle(isSelected ? .white : .primary)
        }
        .buttonStyle(.plain)
    }
}

private struct RecipeListCard: View {
    let item: RecipeDisplayItem
    let onToggleFavorite: () -> Void

    var body: some View {
        HStack(spacing: 14) {
            RecipeThumbnailView(
                imagePath: item.recipe.imagePath,
                category: item.recipe.category,
                width: 116,
                height: 92,
                cornerRadius: 14
            )

            VStack(alignment: .leading, spacing: 6) {
                HStack(alignment: .top, spacing: 8) {
                    Text(item.recipe.title)
                        .font(.headline)
                        .foregroundStyle(.primary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)

                    Spacer(minLength: 4)

                    Button(action: onToggleFavorite) {
                        Image(systemName: item.recipe.isFavorite ? "heart.fill" : "heart")
                            .font(.body)
                            .foregroundStyle(item.recipe.isFavorite ? CoolinarTheme.olive : .secondary)
                            .frame(width: 28, height: 28)
                    }
                    .buttonStyle(.plain)
                }

                HStack(spacing: 6) {
                    Text(item.recipe.category.localizedTitle)
                        .lineLimit(1)

                    if let time = item.recipe.prepTimeMinutes {
                        Text("• \(time) мин")
                    }

                    if let kcal = item.formattedCaloriesPerServing {
                        Text("• \(kcal)")
                    } else {
                        Text("• \(item.recipe.difficulty.localizedTitle)")
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)

                HStack(spacing: 8) {
                    Text(item.availabilityText)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(item.isReadyToCook ? CoolinarTheme.olive : CoolinarTheme.warmAmber)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(
                            (item.isReadyToCook ? CoolinarTheme.olive : CoolinarTheme.warmAmber).opacity(0.12),
                            in: Capsule()
                        )

                    Spacer()

                    if let cost = item.formattedCostPerServing {
                        Text(cost)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .padding(12)
        .background(
            CoolinarTheme.cardSurface,
            in: RoundedRectangle(cornerRadius: 18, style: .continuous)
        )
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
                        CoolinarTheme.olive.opacity(0.10)
                        DishCategoryIllustration(category: item.recipe.category, isAccent: true)
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 118)
                }

                Button(action: onToggleFavorite) {
                    Image(systemName: item.recipe.isFavorite ? "heart.fill" : "heart")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(item.recipe.isFavorite ? CoolinarTheme.olive : .primary)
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
                    .foregroundStyle(item.isReadyToCook ? CoolinarTheme.olive : CoolinarTheme.warmAmber)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(
                        (item.isReadyToCook ? CoolinarTheme.olive : CoolinarTheme.warmAmber).opacity(0.12),
                        in: Capsule()
                    )
            }
            .padding(10)
        }
        .background(
            CoolinarTheme.cardSurface,
            in: RoundedRectangle(cornerRadius: 18, style: .continuous)
        )
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

private struct RecipeThumbnailView: View {
    let imagePath: String?
    let category: RecipeCategory
    let width: CGFloat
    let height: CGFloat
    let cornerRadius: CGFloat

    var body: some View {
        if let path = imagePath, RecipeImageStorage.loadImage(at: path) != nil {
            RecipeImageView(path: path, contentMode: .fill)
                .frame(width: width, height: height)
                .clipped()
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        } else {
            ZStack {
                CoolinarTheme.olive.opacity(0.10)
                DishCategoryIllustration(category: category, isAccent: true)
                    .scaleEffect(min(width, height) / 72)
            }
            .frame(width: width, height: height)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        }
    }
}
