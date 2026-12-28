import SwiftUI

struct MultiRecipeCookingView: View {
    let selections: [CookingSelection]
    let productsByID: [UUID: Product]
    let onComplete: ([CookingSelection]) async -> Void
    let onFinishFlow: () -> Void

    @State private var activeID: UUID
    @State private var doneIDs: Set<UUID> = []
    @State private var isSaving = false
    @State private var isShowingExitAlert = false

    init(
        selections: [CookingSelection],
        productsByID: [UUID: Product],
        onComplete: @escaping ([CookingSelection]) async -> Void,
        onFinishFlow: @escaping () -> Void
    ) {
        self.selections = selections
        self.productsByID = productsByID
        self.onComplete = onComplete
        self.onFinishFlow = onFinishFlow
        _activeID = State(initialValue: selections.first?.id ?? UUID())
    }

    private var allMarkedDone: Bool {
        !selections.isEmpty && selections.allSatisfy { doneIDs.contains($0.id) }
    }

    var body: some View {
        VStack(spacing: 0) {
            if selections.count > 1 {
                dishTabStrip
            }

            ZStack {
                ForEach(selections) { selection in
                    let isDone = doneIDs.contains(selection.id)
                    RecipeCookingPane(
                        selection: selection,
                        productsByID: productsByID,
                        isDone: isDone,
                        onToggleDone: {
                            withAnimation(.snappy) {
                                if isDone {
                                    doneIDs.remove(selection.id)
                                } else {
                                    doneIDs.insert(selection.id)
                                }
                            }
                        }
                    )
                    .opacity(activeID == selection.id ? 1 : 0)
                    .allowsHitTesting(activeID == selection.id)
                }
            }
        }
        .background(CoolinarTheme.warmBackground)
        .navigationTitle("Идёт готовка")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Отмена") {
                    isShowingExitAlert = true
                }
                .foregroundStyle(.primary)
            }
        }
        .safeAreaInset(edge: .bottom) {
            Button {
                Task {
                    isSaving = true
                    let toFinish = doneIDs.isEmpty
                        ? selections
                        : selections.filter { doneIDs.contains($0.id) }
                    await onComplete(toFinish.isEmpty ? selections : toFinish)
                    isSaving = false
                    onFinishFlow()
                }
            } label: {
                HStack(spacing: 8) {
                    if isSaving {
                        ProgressView()
                            .tint(CoolinarTheme.accentForeground)
                    } else {
                        Image(systemName: "checkmark.circle.fill")
                    }
                    Text(finishButtonTitle)
                        .font(.body.weight(.semibold))
                }
                .foregroundStyle(CoolinarTheme.accentForeground)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(CoolinarTheme.accent, in: Capsule())
                .shadow(color: Color.black.opacity(0.14), radius: 8, y: 4)
            }
            .buttonStyle(.plain)
            .disabled(isSaving)
            .accessibilityIdentifier("cooking.finishButton")
            .padding(.horizontal)
            .padding(.bottom, 8)
        }
        .alert("Прервать готовку?", isPresented: $isShowingExitAlert) {
            Button("Продолжить готовить", role: .cancel) {}
            Button("Выйти", role: .destructive) {
                onFinishFlow()
            }
        } message: {
            Text("Продукты не будут списаны из запасов.")
        }
    }

    private var finishButtonTitle: String {
        if selections.count == 1 || allMarkedDone || doneIDs.isEmpty {
            return "Готово — списать продукты"
        }
        return "Завершить отмеченные (\(doneIDs.count) из \(selections.count))"
    }

    private var dishTabStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(selections) { selection in
                    let isActive = activeID == selection.id
                    let isDone = doneIDs.contains(selection.id)

                    Button {
                        withAnimation(.snappy) {
                            activeID = selection.id
                        }
                    } label: {
                        HStack(spacing: 6) {
                            if isDone {
                                Image(systemName: "checkmark.circle.fill")
                                    .font(.caption)
                            }
                            Text(selection.recipe.title)
                                .lineLimit(1)
                        }
                        .font(.subheadline.weight(isActive ? .semibold : .regular))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 7)
                        .background(
                            isActive
                                ? CoolinarTheme.accent
                                : Color(uiColor: .secondarySystemGroupedBackground),
                            in: Capsule()
                        )
                        .foregroundStyle(isActive ? CoolinarTheme.accentForeground : (isDone ? CoolinarTheme.positive : .primary))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 8)
        }
    }
}

private struct RecipeCookingPane: View {
    let selection: CookingSelection
    let productsByID: [UUID: Product]
    let isDone: Bool
    let onToggleDone: () -> Void

    @State private var isIngredientsExpanded = true

    private var scale: Double {
        Double(selection.servings) / Double(max(1, selection.recipe.baseServings))
    }

    private var sortedSteps: [RecipeStep] {
        selection.recipe.steps.sorted { $0.order < $1.order }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                headerCard
                ingredientsSection
                stepsSection
            }
            .padding()
        }
    }

    private var headerCard: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text(selection.recipe.title)
                    .font(.title3.weight(.bold))
                Text("\(selection.servings) порц.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button(action: onToggleDone) {
                Label(
                    isDone ? "Готово" : "Отметить",
                    systemImage: isDone ? "checkmark.circle.fill" : "circle"
                )
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(isDone ? Color.white : .primary)
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .background(
                    isDone ? CoolinarTheme.positive : CoolinarTheme.neutralSoft,
                    in: Capsule()
                )
            }
            .buttonStyle(.plain)
        }
        .coolinarCardStyle()
    }

    private var ingredientsSection: some View {
        let visibleIngredients = selection.recipe.ingredients.filter { productsByID[$0.productID] != nil }
        let groups = Recipe.groupIngredientsByCategory(visibleIngredients, productsByID: productsByID)

        return VStack(alignment: .leading, spacing: 10) {
            DisclosureGroup(
                "Ингредиенты (\(selection.recipe.ingredients.count))",
                isExpanded: $isIngredientsExpanded
            ) {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(Array(groups.enumerated()), id: \.element.id) { groupIndex, group in
                        if groupIndex > 0 {
                            Divider()
                                .padding(.vertical, 2)
                        }

                        VStack(alignment: .leading, spacing: 8) {
                            Text(group.category.localizedTitle)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)

                            ForEach(group.ingredients) { ing in
                                if let product = productsByID[ing.productID] {
                                    let exactNeeded = UnitConverter.toBaseUnit(
                                        quantity: ing.quantity * scale,
                                        from: ing.unit,
                                        expectedBaseUnit: product.baseUnit,
                                        gramsPerPiece: product.gramsPerPiece,
                                        gramsPerPackage: product.gramsPerPackage
                                    )

                                    HStack(spacing: 10) {
                                        ProductIconView(iconName: product.iconName, category: product.category, size: 26)
                                        Text(product.name)
                                            .font(.subheadline)
                                        Spacer()
                                        Text(
                                            UnitConverter.formatIngredientQuantity(
                                                quantity: ing.quantity * scale,
                                                unit: ing.unit,
                                                baseUnit: product.baseUnit,
                                                gramsPerPiece: product.gramsPerPiece,
                                                gramsPerPackage: product.gramsPerPackage
                                            )
                                        )
                                        .font(exactNeeded != nil ? .subheadline.weight(.medium) : .caption)
                                        .foregroundStyle(.secondary)
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(.top, 8)
            }
            .font(.headline)
            .tint(CoolinarTheme.accent)
        }
        .coolinarCardStyle()
    }

    private var stepsSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Приготовление")
                .font(.headline)

            if sortedSteps.isEmpty {
                Text("У этого рецепта пока нет пошаговой инструкции — можно сразу отметить готовность и списать ингредиенты.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                let indexed = Self.indexedSteps(sortedSteps)
                ForEach(Array(indexed.enumerated()), id: \.element.step.id) { idx, entry in
                    let step = entry.step
                    if idx > 0 && step.kind == .text {
                        Divider()
                    }
                    if step.kind == .image {
                        if let path = step.imagePath, RecipeImageStorage.loadImage(at: path) != nil {
                            RecipeImageView(path: path, contentMode: .fill)
                                .frame(maxWidth: .infinity)
                                .frame(height: 190)
                                .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        }
                    } else if step.kind == .timer {
                        if let sec = step.timerSeconds, sec > 0 {
                            StepTimerCard(totalSeconds: sec)
                        }
                    } else {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack(alignment: .top, spacing: 12) {
                                Text("\(entry.displayNumber)")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(.primary)
                                    .frame(width: 26, height: 26)
                                    .background(CoolinarTheme.neutralSoft, in: Circle())

                                Text(step.text)
                                    .font(.body)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }

                            if let sec = step.timerSeconds, sec > 0 {
                                StepTimerCard(totalSeconds: sec)
                            }
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .coolinarCardStyle()
    }

    private static func indexedSteps(_ steps: [RecipeStep]) -> [(step: RecipeStep, displayNumber: Int)] {
        var counter = 0
        return steps.map { step in
            if step.kind == .text && !step.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                counter += 1
                return (step, counter)
            }
            return (step, 0)
        }
    }
}
