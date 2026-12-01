import SwiftUI
import UIKit

struct RecipesView: View {
    @State private var viewModel: RecipesViewModel
    @State private var isShowingCreator = false

    init(dependencies: AppDependencies) {
        _viewModel = State(initialValue: RecipesViewModel(dependencies: dependencies))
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
                List {
                    ForEach(viewModel.filteredItems) { item in
                        NavigationLink {
                            RecipeDetailView(recipe: item.recipe, viewModel: viewModel)
                        } label: {
                            RecipeRow(item: item) {
                                Task { await viewModel.toggleFavorite(item.recipe) }
                            }
                        }
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) {
                                Task { await viewModel.deleteRecipe(id: item.recipe.id) }
                            } label: {
                                Label("Удалить", systemImage: "trash")
                            }
                        }
                    }
                }
                .listStyle(.insetGrouped)
            }
        }
        .background(CoolinarTheme.warmBackground)
        .navigationTitle("Рецепты")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    isShowingCreator = true
                } label: {
                    Image(systemName: "plus")
                }
            }
        }
        .searchable(text: $viewModel.searchText, prompt: "Поиск рецепта...")
        .task {
            await viewModel.load()
        }
        .sheet(isPresented: $isShowingCreator) {
            RecipeEditorView(
                householdID: viewModel.householdID,
                existingRecipe: nil,
                products: viewModel.allProducts,
                fridgeProductIDs: viewModel.fridgeProductIDs
            ) { newRecipe in
                await viewModel.saveRecipe(newRecipe)
            }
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

private struct RecipeRow: View {
    let item: RecipeDisplayItem
    let onToggleFavorite: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            if let path = item.recipe.imagePath, RecipeImageStorage.loadImage(at: path) != nil {
                RecipeImageView(path: path, contentMode: .fill)
                    .frame(width: 48, height: 48)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            } else if let catImg = UIImage(named: item.recipe.category.iconAssetName) {
                Image(uiImage: catImg)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 34, height: 34)
            }

            VStack(alignment: .leading, spacing: 5) {
                HStack {
                    Text(item.recipe.title)
                        .font(.headline)
                    Spacer()
                    if let cost = item.formattedCostPerServing {
                        Text(cost)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.secondary)
                    }
                    Button(action: onToggleFavorite) {
                        Image(systemName: item.recipe.isFavorite ? "heart.fill" : "heart")
                            .font(.subheadline)
                            .foregroundStyle(item.recipe.isFavorite ? CoolinarTheme.olive : .secondary)
                    }
                    .buttonStyle(.plain)
                }

                HStack(spacing: 8) {
                    Text(item.recipe.category.localizedTitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    if let time = item.recipe.prepTimeMinutes {
                        Text("• \(time) мин")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Text("• \(item.recipe.difficulty.localizedTitle)")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    Spacer()

                    Text(item.availabilityText)
                        .font(.caption.weight(.medium))
                        .foregroundStyle(item.isReadyToCook ? CoolinarTheme.olive : CoolinarTheme.warmAmber)
                }
            }
        }
        .padding(.vertical, 4)
    }
}
