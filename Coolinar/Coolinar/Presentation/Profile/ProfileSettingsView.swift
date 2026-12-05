import SwiftUI

struct ProfileSettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false
    @State private var viewModel: ProfileAndBudgetViewModel
    let onDidUpdateSettings: (() async -> Void)?

    private let weekdays: [(id: Int, short: String)] = [
        (1, "Пн"), (2, "Вт"), (3, "Ср"), (4, "Чт"), (5, "Пт"), (6, "Сб"), (7, "Вс")
    ]

    init(dependencies: AppDependencies, onDidUpdateSettings: (() async -> Void)? = nil) {
        _viewModel = State(initialValue: ProfileAndBudgetViewModel(dependencies: dependencies))
        self.onDidUpdateSettings = onDidUpdateSettings
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Аккаунт и облако") {
                    HStack(spacing: 12) {
                        Image(systemName: "person.crop.circle.fill")
                            .font(.largeTitle)
                            .foregroundStyle(CoolinarTheme.olive)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Локальное пространство")
                                .font(.headline)
                            Text("Офлайн-режим (Supabase синхронизация готовится)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.vertical, 4)
                }

                Section("Финансы") {
                    NavigationLink {
                        BudgetAnalyticsView(viewModel: viewModel)
                    } label: {
                        HStack {
                            Label("Бюджет и статистика", systemImage: "chart.bar.fill")
                            Spacer()
                            if viewModel.actualMonthlySpent > 0 {
                                Text("\(Int(viewModel.actualMonthlySpent.rounded())) \(viewModel.currencySymbol)")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                Section("Настройки планировщика") {
                    Stepper(
                        "Порций по умолчанию: \(viewModel.settings.defaultServings)",
                        value: Binding(
                            get: { viewModel.settings.defaultServings },
                            set: { newValue in
                                viewModel.settings.defaultServings = newValue
                                Task {
                                    await viewModel.saveSettings()
                                    await onDidUpdateSettings?()
                                }
                            }
                        ),
                        in: 1...12
                    )

                    VStack(alignment: .leading, spacing: 8) {
                        Text("Дни готовки")
                            .font(.subheadline)
                        HStack(spacing: 6) {
                            ForEach(weekdays, id: \.id) { day in
                                let active = viewModel.settings.cookingWeekdays.contains(day.id)
                                Button {
                                    Task {
                                        await viewModel.toggleCookingWeekday(day.id)
                                        await onDidUpdateSettings?()
                                    }
                                } label: {
                                    Text(day.short)
                                        .font(.caption.weight(.semibold))
                                        .frame(maxWidth: .infinity)
                                        .padding(.vertical, 8)
                                        .background(
                                            active ? CoolinarTheme.olive : Color(uiColor: .tertiarySystemFill),
                                            in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        )
                                        .foregroundStyle(active ? .white : .primary)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(.vertical, 4)

                    Picker("Валюта", selection: Binding(
                        get: { viewModel.settings.currency },
                        set: { newValue in
                            viewModel.settings.currency = newValue
                            Task {
                                await viewModel.saveSettings()
                                await onDidUpdateSettings?()
                            }
                        }
                    )) {
                        Text("BYN").tag("BYN")
                        Text("₽ (RUB)").tag("RUB")
                        Text("$ (USD)").tag("USD")
                        Text("€ (EUR)").tag("EUR")
                    }
                }

                Section("Приёмы пищи") {
                    ForEach(MealType.allCases, id: \.self) { type in
                        Toggle(
                            type.localizedTitle,
                            isOn: Binding(
                                get: { viewModel.settings.enabledMealTypes.contains(type) },
                                set: { _ in
                                    Task {
                                        await viewModel.toggleMealType(type)
                                        await onDidUpdateSettings?()
                                    }
                                }
                            )
                        )
                    }
                }

                Section {
                    Button {
                        hasCompletedOnboarding = false
                        dismiss()
                    } label: {
                        Label("Пройти онбординг заново", systemImage: "sparkles.rectangle.stack")
                            .foregroundStyle(CoolinarTheme.olive)
                    }
                }
            }
            .navigationTitle("Профиль")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Готово") {
                        Task { await onDidUpdateSettings?() }
                        dismiss()
                    }
                }
            }
            .task {
                await viewModel.load()
            }
        }
    }
}
