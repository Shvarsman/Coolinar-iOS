import SwiftUI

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
                    viewModel.onlyReadyToCook ? "Нет рецептов из текущих запасов" : "Коллекция рецептов пуста",
                    systemImage: "book.closed",
                    description: Text("Нажмите «+», чтобы добавить свой первый рецепт.")
                )
            } else {
                List {
                    ForEach(viewModel.filteredItems) { item in
                        NavigationLink {
                            RecipeDetailView(recipe: item.recipe, viewModel: viewModel)
                        } label: {
                            RecipeRow(item: item)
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
                products: viewModel.allProducts
            ) { newRecipe in
                await viewModel.saveRecipe(newRecipe)
            }
        }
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

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(item.recipe.title)
                    .font(.headline)
                Spacer()
                if let cost = item.formattedCostPerServing {
                    Text(cost)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                }
            }

            HStack(spacing: 10) {
                Text(item.recipe.category.localizedTitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)

                if let time = item.recipe.prepTimeMinutes {
                    Text("• \(time) мин")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Text(item.availabilityText)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(item.isReadyToCook ? CoolinarTheme.olive : CoolinarTheme.warmAmber)
            }
        }
        .padding(.vertical, 4)
    }
}
