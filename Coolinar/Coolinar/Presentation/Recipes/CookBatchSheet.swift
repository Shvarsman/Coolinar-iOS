import SwiftUI

struct CookBatchSheet: View {
    @Environment(\.dismiss) private var dismiss

    let recipe: Recipe
    let productsByID: [UUID: Product]
    let fridgeItems: [FridgeItem]
    let onConfirm: (Int) async -> Bool

    @State private var servings: Int
    @State private var isSaving = false

    init(
        recipe: Recipe,
        initialServings: Int,
        productsByID: [UUID: Product],
        fridgeItems: [FridgeItem],
        onConfirm: @escaping (Int) async -> Bool
    ) {
        self.recipe = recipe
        self.productsByID = productsByID
        self.fridgeItems = fridgeItems
        self.onConfirm = onConfirm
        _servings = State(initialValue: max(1, initialServings))
    }

    private var fridgeByProduct: [UUID: Double] {
        Dictionary(
            fridgeItems.filter { $0.deletedAt == nil }.map { ($0.productID, $0.quantityInBaseUnit) },
            uniquingKeysWith: { max($0, $1) }
        )
    }

    private var scale: Double {
        Double(servings) / Double(max(1, recipe.baseServings))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    VStack(spacing: 12) {
                        Text("Сколько порций готовим?")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.secondary)

                        HStack(spacing: 24) {
                            Button {
                                servings = max(1, servings - 1)
                            } label: {
                                Image(systemName: "minus")
                                    .font(.title3.weight(.semibold))
                                    .frame(width: 44, height: 44)
                                    .background(CoolinarTheme.olive.opacity(0.12), in: Circle())
                                    .foregroundStyle(CoolinarTheme.olive)
                            }
                            .buttonStyle(.plain)

                            VStack(spacing: 2) {
                                Text("\(servings)")
                                    .font(.system(size: 34, weight: .bold))
                                Text("порций")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }

                            Button {
                                servings += 1
                            } label: {
                                Image(systemName: "plus")
                                    .font(.title3.weight(.semibold))
                                    .frame(width: 44, height: 44)
                                    .background(CoolinarTheme.olive, in: Circle())
                                    .foregroundStyle(.white)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .coolinarCardStyle()

                    VStack(alignment: .leading, spacing: 12) {
                        Text("Спишется из запасов")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.secondary)

                        ForEach(recipe.ingredients) { ingredient in
                            if let product = productsByID[ingredient.productID] {
                                ingredientRow(ingredient: ingredient, product: product)
                            }
                        }
                    }
                    .coolinarCardStyle()

                    Button {
                        isSaving = true
                        Task {
                            let ok = await onConfirm(servings)
                            isSaving = false
                            if ok { dismiss() }
                        }
                    } label: {
                        Text(isSaving ? "Сохраняем..." : "Приготовить и положить в холодильник")
                            .font(.body.weight(.semibold))
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                    }
                    .disabled(isSaving)
                    .buttonStyle(.borderedProminent)
                    .tint(CoolinarTheme.olive)
                }
                .padding()
            }
            .background(CoolinarTheme.warmBackground)
            .navigationTitle(recipe.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    @ViewBuilder
    private func ingredientRow(ingredient: RecipeIngredient, product: Product) -> some View {
        let neededBase = UnitConverter.toBaseUnit(
            quantity: ingredient.quantity * scale,
            from: ingredient.unit,
            expectedBaseUnit: product.baseUnit
        )
        let available = fridgeByProduct[product.id] ?? 0
        let isEnough = neededBase.map { available + 0.0001 >= $0 } ?? true

        HStack(spacing: 12) {
            ProductIconView(iconName: product.iconName, category: product.category, size: 28)
            Text(product.name)
                .font(.subheadline)
            Spacer()
            if let neededBase {
                Text(UnitConverter.formatBaseQuantity(neededBase, baseUnit: product.baseUnit))
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(isEnough ? .primary : CoolinarTheme.warmAmber)
            } else {
                Text(ingredient.unit.localizedShortTitle)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
    }
}
