import SwiftUI

private enum PrimaryWeightGoal: String, CaseIterable, Identifiable {
    case lose
    case maintain
    case recomp
    case gain

    var id: String { rawValue }

    var title: String {
        switch self {
        case .lose: return "Похудение"
        case .maintain: return "Поддержание"
        case .recomp: return "Рекомпозиция"
        case .gain: return "Набор массы"
        }
    }

    var badge: String {
        switch self {
        case .lose: return "Дефицит"
        case .maintain: return "0%"
        case .recomp: return "−10%"
        case .gain: return "Профицит"
        }
    }

    static func from(_ goal: WeightGoal) -> PrimaryWeightGoal {
        switch goal {
        case .loseMild, .loseActive: return .lose
        case .maintain: return .maintain
        case .recomp: return .recomp
        case .gainMild, .gainActive: return .gain
        }
    }
}

struct NutritionGoalSettingsView: View {
    @Environment(\.coolinarAccent) private var sectionAccent
    @Environment(\.dismiss) private var dismiss

    let store: PersonalNutritionStore

    @State private var mode: NutritionGoalMode
    @State private var sex: BiologicalSex
    @State private var ageText: String
    @State private var heightText: String
    @State private var weightText: String
    @State private var activity: ActivityLevel
    @State private var weightGoal: WeightGoal
    @State private var macroPreset: MacroPreset

    @State private var manualCaloriesText: String
    @State private var manualProteinText: String
    @State private var manualFatText: String
    @State private var manualCarbsText: String
    @State private var manualCalorieMode: CalorieTargetMode

    @FocusState private var focusedField: Field?

    private enum Field: Hashable {
        case age, height, weight
        case manualCalories, manualProtein, manualFat, manualCarbs
    }

    init(store: PersonalNutritionStore) {
        self.store = store
        let existing = store.profile ?? PersonalNutritionProfile()

        _mode = State(initialValue: existing.mode)
        _sex = State(initialValue: existing.body.sex)
        _ageText = State(initialValue: "\(existing.body.age)")
        _heightText = State(initialValue: Self.cleanNumber(existing.body.heightCm))
        _weightText = State(initialValue: Self.cleanNumber(existing.body.weightKg))
        _activity = State(initialValue: existing.body.activity)
        _weightGoal = State(initialValue: existing.weightGoal)
        _macroPreset = State(initialValue: existing.macroPreset)

        let manual = existing.manualTargets
        _manualCaloriesText = State(initialValue: manual.calories.map(Self.cleanNumber) ?? "")
        _manualProteinText = State(initialValue: manual.protein.map(Self.cleanNumber) ?? "")
        _manualFatText = State(initialValue: manual.fat.map(Self.cleanNumber) ?? "")
        _manualCarbsText = State(initialValue: manual.carbs.map(Self.cleanNumber) ?? "")
        _manualCalorieMode = State(initialValue: manual.calorieMode)
    }

    private var currentBody: BodyMetrics {
        BodyMetrics(
            sex: sex,
            age: Int(Self.parseDouble(ageText) ?? 28),
            heightCm: Self.parseDouble(heightText) ?? 175,
            weightKg: Self.parseDouble(weightText) ?? 72,
            activity: activity
        )
    }

    private var calculatedBMR: Double {
        NutritionGoalEngine.calculateBMR(body: currentBody)
    }

    private var calculatedTDEE: Double {
        NutritionGoalEngine.calculateTDEE(body: currentBody)
    }

    private var calculatedTargets: NutritionTargets {
        NutritionGoalEngine.calculate(
            body: currentBody,
            weightGoal: weightGoal,
            macroPreset: macroPreset
        )
    }

    private var manualTargets: NutritionTargets {
        NutritionTargets(
            calories: Self.parseDouble(manualCaloriesText),
            protein: Self.parseDouble(manualProteinText),
            fat: Self.parseDouble(manualFatText),
            carbs: Self.parseDouble(manualCarbsText),
            calorieMode: manualCalorieMode
        )
    }

    private var canSave: Bool {
        switch mode {
        case .calculator:
            return calculatedTargets.hasAnyTarget
        case .manual:
            return manualTargets.hasAnyTarget
        }
    }

    private var primaryGoal: PrimaryWeightGoal {
        PrimaryWeightGoal.from(weightGoal)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                Picker("Режим", selection: $mode) {
                    ForEach(NutritionGoalMode.allCases, id: \.self) { option in
                        Text(option.localizedTitle).tag(option)
                    }
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("nutritionGoal.modePicker")

                if mode == .calculator {
                    calculatorContent
                } else {
                    manualContent
                }

                actionButtons
            }
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 28)
        }
        .scrollDismissesKeyboard(.interactively)
        .background(CoolinarTheme.warmBackground)
        .navigationTitle("Цели КБЖУ")
        .navigationBarTitleDisplayMode(.inline)
        .coolinarBackButton()
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Сохранить") { saveAndDismiss() }
                    .fontWeight(.semibold)
                    .foregroundStyle(canSave ? sectionAccent.accent : .secondary)
                    .disabled(!canSave)
            }

            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Готово") { focusedField = nil }
                    .fontWeight(.semibold)
            }
        }
    }

    // MARK: - Calculator Mode

    private var calculatorContent: some View {
        VStack(spacing: 14) {
            previewCard
            bodyMetricsCard
            weightGoalCard
            macroPresetCard

            Button {
                applyCalculatedToManual()
            } label: {
                Text("Подправить вручную")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(CoolinarTheme.neutralSoft, in: Capsule())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("nutritionGoal.tweakManuallyButton")
        }
    }

    private var previewCard: some View {
        let targets = calculatedTargets
        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 8) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("РАСЧЁТ НА ДЕНЬ")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.primary)
                        .tracking(0.3)

                    Text("Базовый обмен \(NutritionFormatter.kcal(calculatedBMR)) · норма \(NutritionFormatter.kcal(calculatedTDEE)) ккал")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }

                Spacer(minLength: 8)

                if let calories = targets.calories {
                    VStack(alignment: .trailing, spacing: 3) {
                        HStack(alignment: .firstTextBaseline, spacing: 3) {
                            Text(NutritionFormatter.kcal(calories))
                                .font(.system(size: 28, weight: .bold, design: .rounded).monospacedDigit())
                                .foregroundStyle(.primary)
                            Text("ккал")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.secondary)
                        }
                        Text(targets.calorieMode.localizedTitle)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(sectionAccent.accent)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .background(sectionAccent.soft, in: Capsule())
                    }
                } else if let protein = targets.protein {
                    VStack(alignment: .trailing, spacing: 3) {
                        HStack(alignment: .firstTextBaseline, spacing: 3) {
                            Text(NutritionFormatter.grams(protein))
                                .font(.system(size: 28, weight: .bold, design: .rounded).monospacedDigit())
                                .foregroundStyle(CoolinarTheme.macroProtein)
                            Text("г белка")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.secondary)
                        }
                        Text("Только белок")
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(sectionAccent.accent)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .background(sectionAccent.soft, in: Capsule())
                    }
                }
            }

            Divider()

            HStack(spacing: 0) {
                previewMacroColumn("Белки", value: targets.protein, color: CoolinarTheme.macroProtein)
                previewMacroColumn("Жиры", value: targets.fat, color: CoolinarTheme.macroFat)
                previewMacroColumn("Углеводы", value: targets.carbs, color: CoolinarTheme.macroCarbs)
            }
        }
        .coolinarCardStyle()
    }

    private func previewMacroColumn(_ label: String, value: Double?, color: Color) -> some View {
        VStack(spacing: 3) {
            Text(value.map { "\(NutritionFormatter.grams($0)) г" } ?? "—")
                .font(.callout.weight(.bold).monospacedDigit())
                .foregroundStyle(value != nil ? color : .secondary)
            Text(label)
                .font(.caption.weight(.medium))
                .foregroundStyle(value != nil ? color.opacity(0.75) : .secondary)
        }
        .frame(maxWidth: .infinity)
    }

    private var bodyMetricsCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Параметры тела")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)

            Picker("Пол", selection: $sex) {
                ForEach(BiologicalSex.allCases, id: \.self) { item in
                    Text(item.localizedTitle).tag(item)
                }
            }
            .pickerStyle(.segmented)

            HStack(spacing: 10) {
                metricInputField(title: "Возраст", unit: "лет", text: $ageText, field: .age, keyboard: .numberPad)
                metricInputField(title: "Рост", unit: "см", text: $heightText, field: .height, keyboard: .decimalPad)
                metricInputField(title: "Вес", unit: "кг", text: $weightText, field: .weight, keyboard: .decimalPad)
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Активность")
                        .font(.subheadline.weight(.medium))
                    Spacer()
                    Picker("Активность", selection: $activity) {
                        ForEach(ActivityLevel.allCases, id: \.self) { level in
                            Text(level.localizedTitle).tag(level)
                        }
                    }
                    .pickerStyle(.menu)
                    .tint(sectionAccent.accent)
                }

                Text(activity.localizedSubtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .coolinarCardStyle()
    }

    private func metricInputField(
        title: String,
        unit: String,
        text: Binding<String>,
        field: Field,
        keyboard: UIKeyboardType
    ) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            HStack(spacing: 4) {
                TextField("—", text: text)
                    .keyboardType(keyboard)
                    .focused($focusedField, equals: field)
                    .font(.body.weight(.semibold).monospacedDigit())
                    .multilineTextAlignment(.leading)
                Text(unit)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 9)
            .background(CoolinarTheme.neutralSoft, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        }
        .frame(maxWidth: .infinity)
    }

    private var weightGoalCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Цель")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)

            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                ForEach(PrimaryWeightGoal.allCases) { item in
                    let isSelected = (primaryGoal == item)
                    Button {
                        selectPrimaryGoal(item)
                    } label: {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.title)
                                .font(.subheadline.weight(.semibold))
                                .lineLimit(1)
                            Text(isSelected ? weightGoal.shortDeltaLabel : item.badge)
                                .font(.caption2.weight(.medium))
                                .opacity(isSelected ? 0.9 : 0.7)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .background(
                            isSelected ? sectionAccent.accent : CoolinarTheme.neutralSoft,
                            in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                        )
                        .foregroundStyle(isSelected ? sectionAccent.foreground : .primary)
                    }
                    .buttonStyle(.plain)
                }
            }

            if primaryGoal == .lose {
                Picker("Темп похудения", selection: $weightGoal) {
                    Text("Мягко (−15%)").tag(WeightGoal.loseMild)
                    Text("Активно (−20%)").tag(WeightGoal.loseActive)
                }
                .pickerStyle(.segmented)
            } else if primaryGoal == .gain {
                Picker("Темп набора", selection: $weightGoal) {
                    Text("Плавно (+10%)").tag(WeightGoal.gainMild)
                    Text("Активно (+15%)").tag(WeightGoal.gainActive)
                }
                .pickerStyle(.segmented)
            }
        }
        .coolinarCardStyle()
    }

    private var macroPresetCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Формат БЖУ")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(.bottom, 2)

            ForEach(Array(MacroPreset.allCases.enumerated()), id: \.element) { index, preset in
                if index > 0 {
                    Divider()
                }
                let isSelected = (macroPreset == preset)
                Button {
                    macroPreset = preset
                } label: {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(preset.localizedTitle)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.primary)
                            Text(preset.localizedSubtitle)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        CoolinarIconView(
                            icon: isSelected ? .checkmarkCircle : .circle,
                            size: CoolinarIconSize.control
                        )
                        .foregroundStyle(isSelected ? sectionAccent.accent : Color.secondary.opacity(0.45))
                    }
                    .padding(.vertical, 6)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .coolinarCardStyle()
    }

    // MARK: - Manual Mode

    private var manualContent: some View {
        VStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 12) {
                Text("Свои значения на день")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)

                Text("Заполните только те показатели, которые хотите отслеживать. Пустые поля не ограничиваются.")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                manualRow(title: "Калории", unit: "ккал", text: $manualCaloriesText, color: .primary, field: .manualCalories, id: "nutritionGoal.manualCaloriesField")
                Divider()
                manualRow(title: "Белки", unit: "г", text: $manualProteinText, color: CoolinarTheme.macroProtein, field: .manualProtein, id: "nutritionGoal.manualProteinField")
                Divider()
                manualRow(title: "Жиры", unit: "г", text: $manualFatText, color: CoolinarTheme.macroFat, field: .manualFat, id: "nutritionGoal.manualFatField")
                Divider()
                manualRow(title: "Углеводы", unit: "г", text: $manualCarbsText, color: CoolinarTheme.macroCarbs, field: .manualCarbs, id: "nutritionGoal.manualCarbsField")
            }
            .coolinarCardStyle()

            VStack(alignment: .leading, spacing: 10) {
                Text("Как считать калории")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)

                Picker("Режим калорий", selection: $manualCalorieMode) {
                    ForEach(CalorieTargetMode.allCases, id: \.self) { option in
                        Text(option.localizedTitle).tag(option)
                    }
                }
                .pickerStyle(.segmented)

                Text(
                    manualCalorieMode == .limit
                        ? "При 85% полоса станет жёлтой, при 100% и выше — красной. Белок по умолчанию считается как минимум для добора."
                        : "Полоса станет зелёной в диапазоне 90–115% нормы. Белок по умолчанию считается как минимум для добора."
                )
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            .coolinarCardStyle()
        }
    }

    private func manualRow(
        title: String,
        unit: String,
        text: Binding<String>,
        color: Color,
        field: Field,
        id: String
    ) -> some View {
        HStack {
            HStack(spacing: 8) {
                Circle()
                    .fill(color)
                    .frame(width: 8, height: 8)
                Text(title)
                    .font(.body.weight(.medium))
            }

            Spacer()

            TextField("Не задано", text: text)
                .keyboardType(.decimalPad)
                .focused($focusedField, equals: field)
                .multilineTextAlignment(.trailing)
                .font(.body.weight(.semibold).monospacedDigit())
                .frame(width: 110)
                .accessibilityIdentifier(id)

            Text(unit)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .frame(width: 38, alignment: .leading)
        }
        .padding(.vertical, 2)
    }

    // MARK: - Actions

    private var actionButtons: some View {
        VStack(spacing: 10) {
            Button {
                saveAndDismiss()
            } label: {
                Text("Сохранить цели")
                    .font(.body.weight(.semibold))
                    .foregroundStyle(canSave ? sectionAccent.foreground : .white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 13)
                    .background(canSave ? sectionAccent.accent : Color.gray.opacity(0.4), in: Capsule())
            }
            .buttonStyle(.plain)
            .disabled(!canSave)
            .accessibilityIdentifier("nutritionGoal.saveButton")

            if store.profile?.isEnabled == true && store.effectiveTargets.hasAnyTarget {
                Button(role: .destructive) {
                    store.clearGoals()
                    dismiss()
                } label: {
                    Text("Сбросить цели")
                        .font(.subheadline.weight(.medium))
                }
                .accessibilityIdentifier("nutritionGoal.clearButton")
            }
        }
        .padding(.top, 4)
    }

    // MARK: - Helpers

    private func selectPrimaryGoal(_ item: PrimaryWeightGoal) {
        switch item {
        case .lose:
            if weightGoal != .loseMild && weightGoal != .loseActive {
                weightGoal = .loseMild
            }
        case .maintain:
            weightGoal = .maintain
        case .recomp:
            weightGoal = .recomp
        case .gain:
            if weightGoal != .gainMild && weightGoal != .gainActive {
                weightGoal = .gainMild
            }
        }
    }

    private func applyCalculatedToManual() {
        let targets = calculatedTargets
        manualCaloriesText = targets.calories.map(Self.cleanNumber) ?? ""
        manualProteinText = targets.protein.map(Self.cleanNumber) ?? ""
        manualFatText = targets.fat.map(Self.cleanNumber) ?? ""
        manualCarbsText = targets.carbs.map(Self.cleanNumber) ?? ""
        manualCalorieMode = targets.calorieMode
        withAnimation(.snappy(duration: 0.22)) {
            mode = .manual
        }
    }

    private func saveAndDismiss() {
        focusedField = nil
        let updated = PersonalNutritionProfile(
            mode: mode,
            body: currentBody,
            weightGoal: weightGoal,
            macroPreset: macroPreset,
            manualTargets: mode == .manual ? manualTargets : (store.profile?.manualTargets ?? .empty),
            isEnabled: true,
            updatedAt: Date()
        )
        store.save(updated)
        dismiss()
    }

    private static func parseDouble(_ raw: String) -> Double? {
        let normalized = raw
            .replacingOccurrences(of: "\u{00A0}", with: "")
            .replacingOccurrences(of: " ", with: "")
            .replacingOccurrences(of: ",", with: ".")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard let value = Double(normalized), value > 0 else { return nil }
        return value
    }

    private static func cleanNumber(_ value: Double) -> String {
        let rounded = (value * 10).rounded() / 10
        if rounded.truncatingRemainder(dividingBy: 1) == 0 {
            return "\(Int(rounded.rounded()))"
        }
        return String(format: "%.1f", rounded)
    }
}
