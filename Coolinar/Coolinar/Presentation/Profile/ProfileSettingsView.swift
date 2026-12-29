import SwiftUI
import UIKit
import UserNotifications

struct ProfileSettingsView: View {
    @Environment(\.coolinarAccent) private var sectionAccent
    @Environment(\.dismiss) private var dismiss
    @AppStorage("hasCompletedOnboarding") private var hasCompletedOnboarding = false
    let dependencies: AppDependencies
    @State private var viewModel: ProfileAndBudgetViewModel
    @State private var showAuthSheet = false
    @State private var showRenameHouseholdAlert = false
    @State private var householdNameDraft = ""
    @State private var showJoinHouseholdAlert = false
    @State private var inviteCodeDraft = ""
    @State private var showSignOutConfirm = false
    @State private var copiedInviteCode = false
    @State private var isShowingCalorieLimitEditor = false
    let onDidUpdateSettings: (() async -> Void)?

    private let weekdays: [(id: Int, short: String)] = [
        (1, "Пн"), (2, "Вт"), (3, "Ср"), (4, "Чт"), (5, "Пт"), (6, "Сб"), (7, "Вс")
    ]

    init(dependencies: AppDependencies, onDidUpdateSettings: (() async -> Void)? = nil) {
        self.dependencies = dependencies
        _viewModel = State(initialValue: ProfileAndBudgetViewModel(dependencies: dependencies))
        self.onDidUpdateSettings = onDidUpdateSettings
    }

    private var authManager: AuthManager { dependencies.authManager }
    private var notificationManager: ExpirationNotificationManager { dependencies.notificationManager }

    private var appVersionText: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.3"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String
        if let build, !build.isEmpty {
            return "Coolinar · Версия \(version) (\(build))"
        }
        return "Coolinar · Версия \(version)"
    }

    private var reminderTimeBinding: Binding<Date> {
        Binding(
            get: {
                Calendar.current.date(
                    bySettingHour: notificationManager.settings.reminderHour,
                    minute: notificationManager.settings.reminderMinute,
                    second: 0,
                    of: Date()
                ) ?? Date()
            },
            set: { newDate in
                let comps = Calendar.current.dateComponents([.hour, .minute], from: newDate)
                let hour = comps.hour ?? 10
                let minute = comps.minute ?? 0
                Task {
                    await notificationManager.updateReminderTime(
                        hour: hour,
                        minute: minute,
                        householdID: dependencies.currentHouseholdID,
                        fridgeRepository: dependencies.fridgeRepository,
                        productRepository: dependencies.productRepository
                    )
                }
            }
        )
    }

    var body: some View {
        Form {
            accountSection

            Section("Финансы") {
                NavigationLink {
                    BudgetAnalyticsView(viewModel: viewModel)
                } label: {
                    HStack {
                        CoolinarLabel("Бюджет и статистика", icon: .chart, size: CoolinarIconSize.listRow, spacing: 12, iconFrameWidth: 24)
                        Spacer()
                        if let limit = viewModel.budgetSummary.limit {
                            Text("\(Int(viewModel.budgetSummary.actualSpent.rounded())) / \(Int(limit.rounded())) \(viewModel.currencySymbol)")
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(budgetSummaryTint(viewModel.budgetSummary.healthState))
                        } else if viewModel.actualMonthlySpent > 0 {
                            Text("\(Int(viewModel.actualMonthlySpent.rounded())) \(viewModel.currencySymbol)")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .accessibilityIdentifier("profile.budgetLink")
            }

            notificationsSection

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
                                        active ? sectionAccent.accent : CoolinarTheme.neutralSoft,
                                        in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    )
                                    .foregroundStyle(active ? sectionAccent.foreground : .primary)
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

                Picker("Магазин для цен", selection: Binding(
                    get: { viewModel.settings.preferredStoreID },
                    set: { newValue in
                        Task {
                            await viewModel.setPreferredStore(newValue)
                            await onDidUpdateSettings?()
                        }
                    }
                )) {
                    Text("Средняя по всем").tag(UUID?.none)
                    ForEach(viewModel.stores) { store in
                        Text(store.name).tag(UUID?.some(store.id))
                    }
                }
                .accessibilityIdentifier("profile.preferredStorePicker")

                Button {
                    isShowingCalorieLimitEditor = true
                } label: {
                    HStack {
                        Text("Лимит калорий на день")
                            .foregroundStyle(.primary)
                        Spacer()
                        if let limit = viewModel.settings.dailyCalorieLimit {
                            Text("\(NutritionFormatter.kcal(limit)) ккал")
                                .foregroundStyle(.secondary)
                                .monospacedDigit()
                        } else {
                            Text("Не задан")
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .accessibilityIdentifier("profile.calorieLimitButton")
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
                    CoolinarLabel("Пройти онбординг заново", icon: .sparkles, size: CoolinarIconSize.listRow, spacing: 12, iconFrameWidth: 24)
                        .foregroundStyle(.primary)
                }
            } footer: {
                Text(appVersionText)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.top, 12)
                    .padding(.bottom, 8)
                    .accessibilityIdentifier("profile.appVersionLabel")
            }
        }
        .navigationTitle("Профиль")
        .navigationBarTitleDisplayMode(.inline)
        .coolinarBackButton()
        .coolinarKeyboardDismissable()
        .onDisappear {
            Task { await onDidUpdateSettings?() }
        }
        .sheet(isPresented: $showAuthSheet) {
            AuthView(authManager: authManager)
        }
        .sheet(isPresented: $isShowingCalorieLimitEditor) {
            DailyCalorieLimitEditorSheet(currentLimit: viewModel.settings.dailyCalorieLimit) { newLimit in
                Task {
                    await viewModel.setDailyCalorieLimit(newLimit)
                    await onDidUpdateSettings?()
                }
            }
        }
        .alert("Название дома", isPresented: $showRenameHouseholdAlert) {
            TextField("Например, Дом на Немиге", text: $householdNameDraft)
            Button("Сохранить") {
                let targetName = householdNameDraft
                Task {
                    _ = await authManager.updateHouseholdName(targetName)
                }
            }
            Button("Отмена", role: .cancel) {}
        } message: {
            Text("Название видят все участники этого дома.")
        }
        .alert("Присоединиться к дому", isPresented: $showJoinHouseholdAlert) {
            TextField("Код приглашения (8 символов)", text: $inviteCodeDraft)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
            Button("Присоединиться") {
                let code = inviteCodeDraft
                Task {
                    if await authManager.joinHousehold(code: code) {
                        await viewModel.load()
                        await onDidUpdateSettings?()
                    }
                }
            }
            Button("Отмена", role: .cancel) {}
        } message: {
            Text("Введите код приглашения, который создал владелец дома.")
        }
        .confirmationDialog(
            "Выйти в офлайн-режим?",
            isPresented: $showSignOutConfirm,
            titleVisibility: .visible
        ) {
            Button("Выйти из аккаунта", role: .destructive) {
                Task {
                    await authManager.signOut()
                    await viewModel.load()
                    await onDidUpdateSettings?()
                }
            }
            Button("Отмена", role: .cancel) {}
        } message: {
            Text("Локальные данные останутся на этом устройстве. Вы всегда сможете войти снова.")
        }
        .task {
            await viewModel.load()
            await notificationManager.refreshAuthorizationStatus()
            await dependencies.rescheduleExpirationNotifications()
        }
        .onChange(of: authManager.state) { _, _ in
            Task {
                await viewModel.load()
                await onDidUpdateSettings?()
            }
        }
        .onChange(of: dependencies.syncEngine.remoteRevision) { _, _ in
            Task {
                await viewModel.load()
                await onDidUpdateSettings?()
            }
        }
    }

    @ViewBuilder
    private var accountSection: some View {
        Section {
            switch authManager.state {
            case .offline:
                HStack(spacing: 12) {
                    CoolinarIconView(icon: .profile, size: CoolinarIconSize.avatar)
                        .font(.largeTitle)
                        .foregroundStyle(.primary)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Локальное пространство")
                            .font(.headline)
                        Text("Офлайн-режим: данные только на этом устройстве")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 4)

                Button {
                    showAuthSheet = true
                } label: {
                    CoolinarLabel("Войти или создать аккаунт", icon: .cloud, size: CoolinarIconSize.listRow, spacing: 12, iconFrameWidth: 24)
                        .foregroundStyle(.primary)
                }

            case .authenticated(_, let email, let displayName, _, let householdName, let inviteCode):
                HStack(spacing: 12) {
                    CoolinarIconView(icon: .profile, size: CoolinarIconSize.avatar)
                        .font(.largeTitle)
                        .foregroundStyle(.primary)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(displayName.isEmpty ? email : displayName)
                            .font(.headline)
                        if !email.isEmpty && displayName != email {
                            Text(email)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Text("Облако Supabase подключено")
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(CoolinarTheme.positive)
                    }
                }
                .padding(.vertical, 4)

                HStack(spacing: 10) {
                    syncStatusView
                    Spacer()
                    Button {
                        Task {
                            await dependencies.syncEngine.syncNow(force: true)
                            await viewModel.load()
                            await onDidUpdateSettings?()
                        }
                    } label: {
                        if dependencies.syncEngine.status == .syncing {
                            ProgressView()
                                .controlSize(.small)
                        } else {
                            Text("Синхронизировать")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(.primary)
                        }
                    }
                    .disabled(dependencies.syncEngine.status == .syncing)
                }

                HStack {
                    CoolinarLabel("Дом: \(householdName)", icon: .tabHome, size: CoolinarIconSize.listRow, spacing: 12, iconFrameWidth: 24)
                    Spacer()
                    Button("Изменить") {
                        householdNameDraft = householdName
                        showRenameHouseholdAlert = true
                    }
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.primary)
                }

                if let inviteCode, !inviteCode.isEmpty {
                    HStack {
                        CoolinarLabel("Код семьи: \(inviteCode)", icon: .key, size: CoolinarIconSize.listRow, spacing: 12, iconFrameWidth: 24)
                            .font(.subheadline)
                        Spacer()
                        Button(copiedInviteCode ? "Скопировано" : "Копировать") {
                            UIPasteboard.general.string = inviteCode
                            copiedInviteCode = true
                            Task {
                                try? await Task.sleep(for: .seconds(2))
                                copiedInviteCode = false
                            }
                        }
                        .font(.caption.weight(.medium))
                        .foregroundStyle(copiedInviteCode ? CoolinarTheme.positive : .primary)
                    }
                }

                Button {
                    inviteCodeDraft = ""
                    showJoinHouseholdAlert = true
                } label: {
                    CoolinarLabel("Присоединиться к дому по коду", icon: .key, size: CoolinarIconSize.listRow, spacing: 12, iconFrameWidth: 24)
                        .foregroundStyle(.primary)
                }

                Button(role: .destructive) {
                    showSignOutConfirm = true
                } label: {
                    CoolinarLabel("Выйти из аккаунта", icon: .signOut, size: CoolinarIconSize.listRow, spacing: 12, iconFrameWidth: 24)
                }
            }

            if let error = authManager.errorMessage {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(CoolinarTheme.destructive)
            } else if let info = authManager.infoMessage {
                Text(info)
                    .font(.caption)
                    .foregroundStyle(CoolinarTheme.positive)
            }
        } header: {
            Text("Аккаунт и облако")
        }
    }

    @ViewBuilder
    private var notificationsSection: some View {
        Section("Уведомления") {
            Toggle(
                "Напоминания о сроке годности",
                isOn: Binding(
                    get: { notificationManager.settings.isEnabled },
                    set: { enabled in
                        Task {
                            await notificationManager.setEnabled(
                                enabled,
                                householdID: dependencies.currentHouseholdID,
                                fridgeRepository: dependencies.fridgeRepository,
                                productRepository: dependencies.productRepository
                            )
                        }
                    }
                )
            )
            .accessibilityIdentifier("profile.expiryNotificationsToggle")

            if notificationManager.authorizationStatus == .denied {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Уведомления отключены в настройках iOS. Разрешите их, чтобы не пропускать истекающие продукты.")
                        .font(.caption)
                        .foregroundStyle(CoolinarTheme.warning)
                    Button("Открыть настройки iOS") {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    }
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.primary)
                }
            }

            if notificationManager.settings.isEnabled {
                Picker(
                    "Предупреждать за",
                    selection: Binding(
                        get: { notificationManager.settings.leadDays },
                        set: { days in
                            Task {
                                await notificationManager.updateLeadDays(
                                    days,
                                    householdID: dependencies.currentHouseholdID,
                                    fridgeRepository: dependencies.fridgeRepository,
                                    productRepository: dependencies.productRepository
                                )
                            }
                        }
                    )
                ) {
                    Text("1 день").tag(1)
                    Text("2 дня").tag(2)
                    Text("3 дня").tag(3)
                }
                .accessibilityIdentifier("profile.expiryLeadDaysPicker")

                DatePicker(
                    "Время напоминания",
                    selection: reminderTimeBinding,
                    displayedComponents: .hourAndMinute
                )
                .accessibilityIdentifier("profile.expiryTimePicker")

                Text("Запланировано уведомлений: \(notificationManager.scheduledCount)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .accessibilityIdentifier("profile.scheduledNotificationsLabel")

                Button {
                    Task {
                        await notificationManager.scheduleTestNotification()
                    }
                } label: {
                    CoolinarLabel("Проверить уведомление (через 5 сек)", icon: .bell, size: CoolinarIconSize.listRow, spacing: 12, iconFrameWidth: 24)
                        .foregroundStyle(.primary)
                }
                .accessibilityIdentifier("profile.testNotificationButton")

                if let msg = notificationManager.testNotificationSentMessage {
                    Text(msg)
                        .font(.caption)
                        .foregroundStyle(CoolinarTheme.positive)
                }
            }
        }
    }

    private func budgetSummaryTint(_ state: BudgetHealthState) -> Color {
        switch state {
        case .noLimit: return .secondary
        case .onTrack: return CoolinarTheme.positive
        case .warning: return CoolinarTheme.warning
        case .exceeded: return CoolinarTheme.destructive
        }
    }

    @ViewBuilder
    private var syncStatusView: some View {
        switch dependencies.syncEngine.status {
        case .idle:
            if dependencies.syncEngine.hasPendingChanges {
                CoolinarLabel("Есть несинхронизированные изменения", icon: .cloud, size: CoolinarIconSize.control, spacing: 8)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                CoolinarLabel("Ожидает синхронизации", icon: .cloud, size: CoolinarIconSize.control, spacing: 8)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        case .syncing:
            CoolinarLabel("Синхронизация…", icon: .sync, size: CoolinarIconSize.control, spacing: 8)
                .font(.caption)
                .foregroundStyle(.secondary)
        case .synced(let date):
            CoolinarLabel("Синхронизировано в \(date.formatted(date: .omitted, time: .shortened))", icon: .cloudCheck, size: CoolinarIconSize.control, spacing: 8)
                .font(.caption)
                .foregroundStyle(CoolinarTheme.positive)
        case .offlinePending:
            CoolinarLabel("Ожидает сети для синхронизации", icon: .cloudOff, size: CoolinarIconSize.control, spacing: 8)
                .font(.caption)
                .foregroundStyle(CoolinarTheme.warning)
        case .failed(let message):
            CoolinarLabel(message, icon: .cloudOff, size: CoolinarIconSize.control, spacing: 8)
                .font(.caption)
                .foregroundStyle(CoolinarTheme.destructive)
                .lineLimit(2)
        }
    }
}
