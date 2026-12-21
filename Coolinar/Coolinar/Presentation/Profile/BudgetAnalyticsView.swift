import SwiftUI

struct BudgetAnalyticsView: View {
    @Bindable var viewModel: ProfileAndBudgetViewModel
    private let ruLocale = Locale(identifier: "ru_RU")

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                weeklyComparisonCard
                monthlyComparisonCard
                categoriesCard
                recentPurchasesCard
            }
            .padding()
        }
        .background(CoolinarTheme.warmBackground)
        .navigationTitle("Бюджет и статистика")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarVisibility(.hidden, for: .tabBar)
        .task {
            await viewModel.load()
        }
    }

    private var weeklyComparisonCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Неделя")
                .font(.headline)

            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("План по меню")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text("~\(Int(viewModel.plannedWeeklyCost.rounded())) \(viewModel.currencySymbol)")
                        .font(.title2.weight(.bold))
                        .foregroundStyle(CoolinarTheme.olive)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                VStack(alignment: .leading, spacing: 4) {
                    Text("Факт за 7 дней")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text("\(Int(viewModel.actualWeeklySpent.rounded())) \(viewModel.currencySymbol)")
                        .font(.title2.weight(.bold))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .coolinarCardStyle()
    }

    private var monthlyComparisonCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Месяц")
                    .font(.headline)
                Spacer()
                if viewModel.previousMonthSpent > 0 {
                    let delta = viewModel.actualMonthlySpent - viewModel.previousMonthSpent
                    let percent = Int(((delta / viewModel.previousMonthSpent) * 100).rounded())
                    Text(percent >= 0 ? "+\(percent)%" : "\(percent)%")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(percent > 0 ? CoolinarTheme.warmAmber : CoolinarTheme.olive)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(
                            (percent > 0 ? CoolinarTheme.warmAmber : CoolinarTheme.olive).opacity(0.14),
                            in: Capsule()
                        )
                }
            }

            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Текущий месяц")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text("\(Int(viewModel.actualMonthlySpent.rounded())) \(viewModel.currencySymbol)")
                        .font(.title2.weight(.bold))
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                VStack(alignment: .leading, spacing: 4) {
                    Text("Прошлый месяц")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text("\(Int(viewModel.previousMonthSpent.rounded())) \(viewModel.currencySymbol)")
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .coolinarCardStyle()
    }

    private var categoriesCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Траты по категориям (месяц)")
                .font(.headline)

            if viewModel.spendingByCategory.isEmpty {
                Text("Пока нет записей о покупках за этот месяц")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(viewModel.spendingByCategory) { entry in
                    VStack(alignment: .leading, spacing: 6) {
                        HStack {
                            Text(entry.category.localizedTitle)
                                .font(.subheadline)
                            Spacer()
                            Text("\(Int(entry.amount.rounded())) \(viewModel.currencySymbol)")
                                .font(.subheadline.weight(.semibold))
                        }
                        ProgressView(value: min(1, max(0, entry.share)))
                            .tint(CoolinarTheme.olive)
                    }
                }
            }
        }
        .coolinarCardStyle()
    }

    private var recentPurchasesCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("История покупок")
                .font(.headline)

            if viewModel.recentPurchases.isEmpty {
                Text("Покупки с ценами появятся здесь после переноса из списка покупок в холодильник.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(viewModel.recentPurchases.prefix(15)) { record in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(record.itemName)
                                .font(.subheadline.weight(.medium))
                            Text(record.purchasedAt.formatted(.dateTime.day().month(.abbreviated).hour().minute().locale(ruLocale)))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text("\(Int(record.totalPrice.rounded())) \(viewModel.currencySymbol)")
                            .font(.subheadline.weight(.semibold))
                    }
                    if record.id != viewModel.recentPurchases.prefix(15).last?.id {
                        Divider()
                    }
                }
            }
        }
        .coolinarCardStyle()
    }
}
