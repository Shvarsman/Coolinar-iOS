import SwiftUI

struct SmartPlannerSheet: View {
    @Environment(\.dismiss) private var dismiss

    let recipes: [Recipe]
    let recipesByID: [UUID: Recipe]
    let defaultServings: Int
    let initialMealTypes: [MealType]
    let onGenerate: (Int, [MealType], Int, SmartPlannerMode) -> [MealSlot]
    let onApply: ([MealSlot]) async -> Void

    @State private var daysCount = 7
    @State private var selectedMealTypes: Set<MealType>
    @State private var servings: Int
    @State private var mode: SmartPlannerMode = .maxFromFridge
    @State private var draftSlots: [MealSlot] = []

    private let ruLocale = Locale(identifier: "ru_RU")

    init(
        recipes: [Recipe],
        recipesByID: [UUID: Recipe],
        defaultServings: Int,
        initialMealTypes: [MealType] = [.breakfast, .lunch, .dinner],
        onGenerate: @escaping (Int, [MealType], Int, SmartPlannerMode) -> [MealSlot],
        onApply: @escaping ([MealSlot]) async -> Void
    ) {
        self.recipes = recipes
        self.recipesByID = recipesByID
        self.defaultServings = defaultServings
        self.initialMealTypes = initialMealTypes.isEmpty ? [.breakfast, .lunch, .dinner] : initialMealTypes
        self.onGenerate = onGenerate
        self.onApply = onApply
        _servings = State(initialValue: defaultServings)
        _selectedMealTypes = State(initialValue: Set(self.initialMealTypes))
    }

    var body: some View {
        NavigationStack {
            Group {
                if recipes.isEmpty {
                    ContentUnavailableView(
                        "Сначала добавьте рецепты",
                        systemImage: "book.closed",
                        description: Text("Умный помощник подбирает меню из вашей личной коллекции рецептов.")
                    )
                } else if draftSlots.isEmpty {
                    configurationForm
                } else {
                    previewList
                }
            }
            .navigationTitle("Умный помощник")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(draftSlots.isEmpty ? "Закрыть" : "Назад") {
                        if !draftSlots.isEmpty {
                            draftSlots = []
                        } else {
                            dismiss()
                        }
                    }
                    .foregroundStyle(.primary)
                }

                if !draftSlots.isEmpty {
                    ToolbarItem(placement: .primaryAction) {
                        Button("Заново") {
                            generateDraft()
                        }
                        .foregroundStyle(CoolinarTheme.plum)
                    }
                }
            }
        }
    }

    private var configurationForm: some View {
        Form {
            Section("Параметры подбора") {
                Picker("Горизонт", selection: $daysCount) {
                    Text("3 дня").tag(3)
                    Text("7 дней").tag(7)
                    Text("14 дней").tag(14)
                }
                Stepper("Порций: \(servings)", value: $servings, in: 1...12)
            }

            Section("Приёмы пищи") {
                ForEach(MealType.allCases, id: \.self) { type in
                    Toggle(type.localizedTitle, isOn: Binding(
                        get: { selectedMealTypes.contains(type) },
                        set: { enabled in
                            if enabled {
                                selectedMealTypes.insert(type)
                            } else if selectedMealTypes.count > 1 {
                                selectedMealTypes.remove(type)
                            }
                        }
                    ))
                    .tint(CoolinarTheme.plum)
                }
            }

            Section("Цель подбора") {
                Picker("Режим", selection: $mode) {
                    ForEach(SmartPlannerMode.allCases, id: \.self) { m in
                        Text(m.localizedTitle).tag(m)
                    }
                }
                .pickerStyle(.inline)
            }

            Section {
                Button {
                    generateDraft()
                } label: {
                    Label("Подобрать меню", systemImage: "sparkles")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 4)
                }
                .buttonStyle(.borderedProminent)
                .tint(CoolinarTheme.plum)
            }
        }
    }

    private var previewList: some View {
        List {
            ForEach(groupedDraft, id: \.date) { group in
                Section(group.date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated).locale(ruLocale)).capitalized) {
                    ForEach(group.slots) { slot in
                        let recipe = slot.recipeID.flatMap { recipesByID[$0] }
                        HStack(spacing: 12) {
                            if let recipe {
                                if let path = recipe.imagePath, RecipeImageStorage.loadImage(at: path) != nil {
                                    RecipeImageView(path: path, contentMode: .fill)
                                        .frame(width: 38, height: 38)
                                        .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                                } else {
                                    ZStack {
                                        recipe.category.accentColor.opacity(0.12)
                                        DishCategoryIllustration(category: recipe.category, isAccent: true)
                                            .scaleEffect(0.5)
                                    }
                                    .frame(width: 38, height: 38)
                                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                                }
                            }

                            VStack(alignment: .leading, spacing: 2) {
                                Text("\(slot.mealType.localizedTitle) • \(slot.servings) порц.")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Text(recipe?.title ?? "Блюдо")
                                    .font(.body.weight(.medium))
                                    .lineLimit(1)
                            }

                            Spacer()

                            if recipes.count > 1 {
                                Button {
                                    swapSlot(slot)
                                } label: {
                                    Image(systemName: "arrow.triangle.2.circlepath")
                                        .font(.subheadline)
                                        .foregroundStyle(CoolinarTheme.plum)
                                        .frame(width: 32, height: 32)
                                        .background(CoolinarTheme.plum.opacity(0.12), in: Circle())
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("Заменить блюдо")
                            }
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .safeAreaInset(edge: .bottom) {
            Button {
                Task {
                    await onApply(draftSlots)
                    dismiss()
                }
            } label: {
                Text("Применить к меню (\(draftSlots.count))")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(CoolinarTheme.plum, in: Capsule())
                    .shadow(color: Color.black.opacity(0.14), radius: 8, y: 4)
            }
            .buttonStyle(.plain)
            .padding(.horizontal)
            .padding(.bottom, 8)
        }
    }

    private func generateDraft() {
        let orderedTypes = MealType.allCases.filter { selectedMealTypes.contains($0) }
        draftSlots = onGenerate(daysCount, orderedTypes, servings, mode)
    }

    private var groupedDraft: [(date: Date, slots: [MealSlot])] {
        let grouped = Dictionary(grouping: draftSlots, by: { Calendar.current.startOfDay(for: $0.date) })
        return grouped.keys.sorted().map { ($0, grouped[$0] ?? []) }
    }

    private func swapSlot(_ slot: MealSlot) {
        guard let idx = draftSlots.firstIndex(where: { $0.id == slot.id }) else { return }
        let alternatives = recipes.filter { $0.id != slot.recipeID }
        guard let nextRecipe = alternatives.randomElement() else { return }
        draftSlots[idx] = MealSlot(
            id: slot.id,
            householdID: slot.householdID,
            date: slot.date,
            mealType: slot.mealType,
            recipeID: nextRecipe.id,
            servings: slot.servings,
            status: slot.status
        )
    }
}
