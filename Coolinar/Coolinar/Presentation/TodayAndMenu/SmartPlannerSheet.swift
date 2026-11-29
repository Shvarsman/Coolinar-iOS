import SwiftUI

struct SmartPlannerSheet: View {
    @Environment(\.dismiss) private var dismiss

    let recipes: [Recipe]
    let recipesByID: [UUID: Recipe]
    let defaultServings: Int
    let onGenerate: (Int, [MealType], Int, SmartPlannerMode) -> [MealSlot]
    let onApply: ([MealSlot]) async -> Void

    @State private var daysCount = 7
    @State private var selectedMealTypes: Set<MealType> = [.breakfast, .lunch, .dinner]
    @State private var servings: Int
    @State private var mode: SmartPlannerMode = .maxFromFridge
    @State private var draftSlots: [MealSlot] = []

    init(
        recipes: [Recipe],
        recipesByID: [UUID: Recipe],
        defaultServings: Int,
        onGenerate: @escaping (Int, [MealType], Int, SmartPlannerMode) -> [MealSlot],
        onApply: @escaping ([MealSlot]) async -> Void
    ) {
        self.recipes = recipes
        self.recipesByID = recipesByID
        self.defaultServings = defaultServings
        self.onGenerate = onGenerate
        self.onApply = onApply
        _servings = State(initialValue: defaultServings)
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
                    let orderedTypes = MealType.allCases.filter { selectedMealTypes.contains($0) }
                    draftSlots = onGenerate(daysCount, orderedTypes, servings, mode)
                } label: {
                    Label("Подобрать меню", systemImage: "sparkles")
                        .font(.body.weight(.semibold))
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(CoolinarTheme.olive)
            }
        }
    }

    private var previewList: some View {
        VStack(spacing: 0) {
            List {
                ForEach(groupedDraft, id: \.date) { group in
                    Section(group.date.formatted(.dateTime.weekday(.abbreviated).day().month())) {
                        ForEach(group.slots) { slot in
                            HStack {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(slot.mealType.localizedTitle)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                    Text(recipesByID[slot.recipeID]?.title ?? "Блюдо")
                                        .font(.body.weight(.medium))
                                }
                                Spacer()
                                if recipes.count > 1 {
                                    Button {
                                        swapSlot(slot)
                                    } label: {
                                        Image(systemName: "arrow.triangle.2.circlepath")
                                            .foregroundStyle(CoolinarTheme.olive)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)

            Button {
                Task {
                    await onApply(draftSlots)
                    dismiss()
                }
            } label: {
                Text("Применить к меню (\(draftSlots.count))")
                    .font(.body.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .tint(CoolinarTheme.olive)
            .padding()
            .background(.ultraThinMaterial)
        }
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
