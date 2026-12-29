import SwiftUI

struct CookingSelection: Identifiable, Hashable {
    let id: UUID
    let slot: MealSlot?
    let recipe: Recipe
    var servings: Int
    var isSelected: Bool
    let subtitle: String?
}

struct CookingSetupView: View {
    @Environment(\.coolinarAccent) private var sectionAccent
    let viewModel: TodayAndMenuViewModel
    let onFinishFlow: () -> Void

    @State private var menuItems: [CookingSelection] = []
    @State private var extraItems: [CookingSelection] = []
    @State private var isStartingCooking = false
    @State private var didInitialize = false

    private let ruLocale = Locale(identifier: "ru_RU")

    private var selectedSelections: [CookingSelection] {
        (menuItems + extraItems).filter(\.isSelected)
    }

    var body: some View {
        Group {
            if menuItems.isEmpty && extraItems.isEmpty {
                ContentUnavailableView {
                    VStack(spacing: 12) {
                        CoolinarIconView(icon: .flame, size: CoolinarIconSize.empty)
                            .foregroundStyle(.secondary)
                        Text("Нет блюд для готовки")
                    }
                } description: {
                    Text("Добавьте рецепты в меню или проверьте наличие продуктов на экране рецептов.")
                }
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        if !menuItems.isEmpty {
                            sectionHeader("Из меню")
                            ForEach($menuItems) { $item in
                                selectionCard($item)
                            }
                        }

                        if !extraItems.isEmpty {
                            sectionHeader("Можно приготовить сейчас")
                            ForEach($extraItems) { $item in
                                selectionCard($item)
                            }
                        }
                    }
                    .padding()
                }
            }
        }
        .background(CoolinarTheme.warmBackground)
        .navigationTitle("Выбор блюд")
        .navigationBarTitleDisplayMode(.inline)
        .coolinarBackButton()
        .safeAreaInset(edge: .bottom) {
            if !selectedSelections.isEmpty {
                Button {
                    isStartingCooking = true
                } label: {
                CoolinarLabel("Начать готовку (\(selectedSelections.count))", icon: .flame, size: CoolinarIconSize.control)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(sectionAccent.foreground)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(sectionAccent.accent, in: Capsule())
                        .shadow(color: Color.black.opacity(0.14), radius: 8, y: 4)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("cooking.startButton")
                .padding(.horizontal)
                .padding(.bottom, 8)
            }
        }
        .navigationDestination(isPresented: $isStartingCooking) {
            MultiRecipeCookingView(
                selections: selectedSelections,
                productsByID: viewModel.productsByID,
                onComplete: { finished in
                    await viewModel.markSlotsCooked(
                        selections: finished.map { ($0.slot, $0.recipe, $0.servings) }
                    )
                },
                onFinishFlow: onFinishFlow
            )
        }
        .onAppear {
            if !didInitialize {
                buildInitialSelections()
                didInitialize = true
            }
        }
    }

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 4)
    }

    private func selectionCard(_ binding: Binding<CookingSelection>) -> some View {
        let item = binding.wrappedValue
        let estimate = CostAndDeductionEngine.estimateRecipeCost(
            recipe: item.recipe,
            servings: item.servings,
            productsByID: viewModel.productsByID,
            fridgeItems: viewModel.fridgeItems
        )

        return HStack(spacing: 12) {
            Button {
                withAnimation(.snappy) {
                    binding.isSelected.wrappedValue.toggle()
                }
            } label: {
                CoolinarIconView(icon: item.isSelected ? .checkmarkCircle : .circle, size: CoolinarIconSize.toolbar)
                    .foregroundStyle(item.isSelected ? sectionAccent.accent : .secondary)
            }
            .buttonStyle(.plain)

            if let path = item.recipe.imagePath, RecipeImageStorage.loadImage(at: path) != nil {
                RecipeImageView(path: path, contentMode: .fill)
                    .frame(width: 50, height: 50)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            } else {
                ZStack {
                    CoolinarTheme.neutralSoft
                    DishCategoryIllustration(category: item.recipe.category, isAccent: true)
                        .scaleEffect(0.68)
                }
                .frame(width: 50, height: 50)
                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(item.recipe.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(2)

                if let subtitle = item.subtitle {
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                availabilityLabel(estimate.availability)
            }
            .contentShape(Rectangle())
            .onTapGesture {
                withAnimation(.snappy) {
                    binding.isSelected.wrappedValue.toggle()
                }
            }

            Spacer(minLength: 4)

            HStack(spacing: 8) {
                Button {
                    binding.servings.wrappedValue = max(1, item.servings - 1)
                } label: {
                    CoolinarIconView(icon: .minus, size: CoolinarIconSize.control)
                        .font(.caption.weight(.bold))
                        .frame(width: 26, height: 26)
                        .background(CoolinarTheme.neutralSoft, in: Circle())
                        .foregroundStyle(.primary)
                }
                .buttonStyle(.plain)

                Text("\(item.servings)")
                    .font(.subheadline.weight(.bold).monospacedDigit())
                    .frame(minWidth: 18)

                Button {
                    binding.servings.wrappedValue = min(20, item.servings + 1)
                } label: {
                    CoolinarIconView(icon: .plus, size: CoolinarIconSize.control)
                        .font(.caption.weight(.bold))
                        .frame(width: 26, height: 26)
                        .background(sectionAccent.accent, in: Circle())
                        .foregroundStyle(sectionAccent.foreground)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(12)
        .background(
            CoolinarTheme.cardSurface,
            in: RoundedRectangle(cornerRadius: 18, style: .continuous)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(item.isSelected ? sectionAccent.accent.opacity(0.45) : Color.clear, lineWidth: 1.5)
        )
    }

    @ViewBuilder
    private func availabilityLabel(_ availability: RecipeAvailability) -> some View {
        switch availability {
        case .readyToCook:
            Text("Продукты есть")
                .font(.caption2.weight(.medium))
                .foregroundStyle(CoolinarTheme.positive)
        case .missingIngredients(let count):
            Text("Не хватает: \(count)")
                .font(.caption2.weight(.medium))
                .foregroundStyle(CoolinarTheme.warning)
        }
    }

    private func buildInitialSelections() {
        let selectedDayPending = viewModel.slotsForSelectedDate.filter { !$0.slot.status.isCooked }
        let upcomingPending = viewModel.pendingSlotsForCooking

        var seenSlotIDs = Set<UUID>()
        var seenRecipeIDs = Set<UUID>()
        var builtMenu: [CookingSelection] = []

        // Сначала неприготовленные блюда выбранного дня — выбраны по умолчанию
        for item in selectedDayPending {
            guard let recipe = item.recipe else { continue }
            seenSlotIDs.insert(item.slot.id)
            seenRecipeIDs.insert(recipe.id)
            builtMenu.append(
                CookingSelection(
                    id: item.slot.id,
                    slot: item.slot,
                    recipe: recipe,
                    servings: item.slot.servings,
                    isSelected: true,
                    subtitle: "\(item.slot.mealType.localizedTitle) • \(item.slot.date.formatted(.dateTime.day().month(.abbreviated).locale(ruLocale)))"
                )
            )
        }

        // Затем ближайшие запланированные слоты других дней
        for item in upcomingPending where !seenSlotIDs.contains(item.slot.id) {
            guard let recipe = item.recipe else { continue }
            seenSlotIDs.insert(item.slot.id)
            seenRecipeIDs.insert(recipe.id)
            builtMenu.append(
                CookingSelection(
                    id: item.slot.id,
                    slot: item.slot,
                    recipe: recipe,
                    servings: item.slot.servings,
                    isSelected: selectedDayPending.isEmpty && builtMenu.isEmpty,
                    subtitle: "\(item.slot.mealType.localizedTitle) • \(item.slot.date.formatted(.dateTime.day().month(.abbreviated).locale(ruLocale)))"
                )
            )
        }

        var builtExtra: [CookingSelection] = []
        for recipe in viewModel.readyToCookRecipes where !seenRecipeIDs.contains(recipe.id) {
            builtExtra.append(
                CookingSelection(
                    id: recipe.id,
                    slot: nil,
                    recipe: recipe,
                    servings: recipe.baseServings,
                    isSelected: false,
                    subtitle: recipe.category.localizedTitle
                )
            )
        }

        self.menuItems = builtMenu
        self.extraItems = builtExtra
    }
}
