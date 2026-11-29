import SwiftUI

struct ShoppingListView: View {
    @State private var viewModel: ShoppingListViewModel
    @State private var activeRequirement: ShoppingRequirement?
    @State private var isShowingAddManual = false
    @State private var manualItemName = ""

    init(dependencies: AppDependencies) {
        _viewModel = State(initialValue: ShoppingListViewModel(dependencies: dependencies))
    }

    var body: some View {
        VStack(spacing: 0) {
            if isCompletelyEmpty {
                ContentUnavailableView(
                    "Список покупок пуст",
                    systemImage: "cart",
                    description: Text("Когда вы запланируете блюда в меню, недостающие продукты появятся здесь автоматически.")
                )
            } else {
                List {
                    if !viewModel.calculation.requirements.isEmpty {
                        Section {
                            ForEach(viewModel.calculation.requirements) { req in
                                requirementRow(req)
                            }
                        } header: {
                            HStack {
                                Text("Нужно купить")
                                Spacer()
                                if viewModel.calculation.estimatedTotalCost > 0 {
                                    Text("План: ~\(Int(viewModel.calculation.estimatedTotalCost.rounded())) \(CoolinarCurrency.defaultCode)")
                                        .font(.caption.weight(.medium))
                                        .foregroundStyle(CoolinarTheme.olive)
                                }
                            }
                        }
                    }

                    if !viewModel.calculation.manualItems.isEmpty {
                        Section("Добавлено вручную") {
                            ForEach(viewModel.calculation.manualItems) { item in
                                manualRow(item)
                            }
                        }
                    }

                    if !viewModel.calculation.tasteReminders.isEmpty {
                        Section("Проверить дома (по вкусу)") {
                            ForEach(viewModel.calculation.tasteReminders) { reminder in
                                HStack(spacing: 12) {
                                    ProductIconView(
                                        iconName: reminder.product.iconName,
                                        category: reminder.product.category,
                                        size: 28
                                    )
                                    Text(reminder.product.name)
                                        .foregroundStyle(.secondary)
                                    Spacer()
                                    Text(reminder.unit.localizedShortTitle)
                                        .font(.caption)
                                        .foregroundStyle(.tertiary)
                                }
                            }
                        }
                    }
                }
                .listStyle(.insetGrouped)
            }

            if viewModel.checkedCount > 0 {
                commitBar
            }
        }
        .background(CoolinarTheme.warmBackground)
        .navigationTitle("Покупки")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    manualItemName = ""
                    isShowingAddManual = true
                } label: {
                    Image(systemName: "plus")
                }
            }
        }
        .task {
            await viewModel.load()
        }
        .sheet(item: $activeRequirement) { req in
            PurchasePriceSheet(
                requirement: req,
                existingPending: viewModel.checkedRequirements[req.product.id]
            ) { qtyInBase, totalPrice in
                viewModel.markRequirementPurchased(
                    product: req.product,
                    quantityInBaseUnit: qtyInBase,
                    totalPrice: totalPrice
                )
            }
        }
        .alert("Добавить в список", isPresented: $isShowingAddManual) {
            TextField("Например: Губки для посуды", text: $manualItemName)
            Button("Отмена", role: .cancel) {}
            Button("Добавить") {
                Task { await viewModel.addManualItem(name: manualItemName) }
            }
        }
    }

    private var isCompletelyEmpty: Bool {
        viewModel.calculation.requirements.isEmpty &&
        viewModel.calculation.manualItems.isEmpty &&
        viewModel.calculation.tasteReminders.isEmpty
    }

    private func requirementRow(_ req: ShoppingRequirement) -> some View {
        let pending = viewModel.checkedRequirements[req.product.id]
        let isChecked = pending != nil

        return HStack(spacing: 12) {
            Button {
                if isChecked {
                    viewModel.uncheckRequirement(productID: req.product.id)
                } else {
                    activeRequirement = req
                }
            } label: {
                Image(systemName: isChecked ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isChecked ? CoolinarTheme.olive : .secondary)
            }
            .buttonStyle(.plain)

            ProductIconView(iconName: req.product.iconName, category: req.product.category, size: 32)

            VStack(alignment: .leading, spacing: 2) {
                Text(req.product.name)
                    .font(.body)
                    .strikethrough(isChecked)
                    .foregroundStyle(isChecked ? .secondary : .primary)

                if let pending, pending.totalPrice > 0 {
                    Text("Куплено за \(Int(pending.totalPrice.rounded())) \(CoolinarCurrency.defaultCode)")
                        .font(.caption)
                        .foregroundStyle(CoolinarTheme.olive)
                }
            }

            Spacer()

            Text(UnitConverter.formatBaseQuantity(pending?.quantityInBaseUnit ?? req.deficitInBaseUnit, baseUnit: req.product.baseUnit))
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)

            if isChecked {
                Button {
                    activeRequirement = req
                } label: {
                    Image(systemName: "pencil")
                        .font(.caption)
                        .foregroundStyle(CoolinarTheme.olive)
                }
                .buttonStyle(.plain)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture {
            activeRequirement = req
        }
    }

    private func manualRow(_ item: ShoppingListItem) -> some View {
        HStack(spacing: 12) {
            Button {
                Task { await viewModel.toggleManualItem(item) }
            } label: {
                Image(systemName: item.isPurchased ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(item.isPurchased ? CoolinarTheme.olive : .secondary)
            }
            .buttonStyle(.plain)

            Text(item.customName ?? "Позиция")
                .strikethrough(item.isPurchased)
                .foregroundStyle(item.isPurchased ? .secondary : .primary)

            Spacer()
        }
        .swipeActions(edge: .trailing) {
            Button(role: .destructive) {
                Task { await viewModel.deleteManualItem(id: item.id) }
            } label: {
                Label("Удалить", systemImage: "trash")
            }
        }
    }

    private var commitBar: some View {
        VStack(spacing: 0) {
            Button {
                Task { await viewModel.commitCheckedPurchases() }
            } label: {
                Text("Перенести купленное в холодильник (\(viewModel.checkedCount))")
                    .font(.body.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .tint(CoolinarTheme.olive)
            .padding(.horizontal)
            .padding(.vertical, 10)
        }
        .background(.ultraThinMaterial)
    }
}
