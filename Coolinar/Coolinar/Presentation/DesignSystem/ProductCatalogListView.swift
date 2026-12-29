import SwiftUI

enum ProductCatalogSortOption: String, CaseIterable, Identifiable {
    case byCategory
    case alphabetical
    case frequent

    var id: String { rawValue }

    var title: String {
        switch self {
        case .byCategory: return "По категориям"
        case .alphabetical: return "А → Я"
        case .frequent: return "Частые"
        }
    }
}

enum ProductCatalogContextBuilder {
    static func fridgeQuantities(
        fridgeItems: [FridgeItem],
        productsByID: [UUID: Product]
    ) -> [UUID: String] {
        var totals: [UUID: Double] = [:]
        for item in fridgeItems where item.deletedAt == nil && item.quantityInBaseUnit > 0 {
            totals[item.productID, default: 0] += item.quantityInBaseUnit
        }
        var result: [UUID: String] = [:]
        for (productID, total) in totals {
            guard let product = productsByID[productID] else { continue }
            result[productID] = UnitConverter.formatBaseQuantity(total, baseUnit: product.baseUnit)
        }
        return result
    }

    static func frequentScores(
        recipes: [Recipe],
        fridgeItems: [FridgeItem]
    ) -> [UUID: Int] {
        var scores: [UUID: Int] = [:]
        for recipe in recipes where recipe.deletedAt == nil {
            for ingredient in recipe.ingredients {
                scores[ingredient.productID, default: 0] += 1
            }
        }
        let inFridge = Set(
            fridgeItems
                .filter { $0.deletedAt == nil && $0.quantityInBaseUnit > 0 }
                .map(\.productID)
        )
        for productID in inFridge {
            scores[productID, default: 0] += 1
        }
        return scores
    }
}

/// Единый каталог выбора продуктов (Запасы, Покупки, Ингредиенты рецепта):
/// по умолчанию секции по категориям, при поиске — плоский список по релевантности,
/// сверху — полоса чипов фильтрации и сортировки от края до края.
struct ProductCatalogListView: View {
    @Environment(\.coolinarAccent) private var sectionAccent
    let products: [Product]
    var fridgeQuantityByProductID: [UUID: String] = [:]
    var frequentScoreByProductID: [UUID: Int] = [:]
    @Binding var searchText: String
    let accessibilityPrefix: String
    let onSelect: (Product) -> Void

    @State private var sortOption: ProductCatalogSortOption = .byCategory
    @State private var selectedCategory: ProductCategory?
    @State private var onlyFrequent = false
    @State private var onlyInFridge = false
    @State private var onlyCustom = false
    @State private var onlyMissingNutrition = false

    private var trimmedQuery: String {
        searchText.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var isSearching: Bool {
        !trimmedQuery.isEmpty
    }

    private var hasActiveFilters: Bool {
        sortOption != .byCategory ||
        selectedCategory != nil ||
        onlyFrequent ||
        onlyInFridge ||
        onlyCustom ||
        onlyMissingNutrition
    }

    private var availableCategories: [ProductCategory] {
        let present = Set(products.filter { $0.deletedAt == nil }.map(\.category))
        return ProductCategory.allCases.filter { present.contains($0) }
    }

    private var filteredProducts: [Product] {
        let query = trimmedQuery
        return products.filter { product in
            guard product.deletedAt == nil else { return false }
            if let selectedCategory, product.category != selectedCategory { return false }
            if onlyFrequent && frequentScoreByProductID[product.id, default: 0] <= 0 { return false }
            if onlyInFridge && fridgeQuantityByProductID[product.id] == nil { return false }
            if onlyCustom && product.householdID == nil { return false }
            if onlyMissingNutrition && product.hasNutrition { return false }
            if !query.isEmpty {
                let matchesRu = product.name.matchesCoolinarSearch(query)
                let matchesEn = product.nameEn?.matchesCoolinarSearch(query) == true
                return matchesRu || matchesEn
            }
            return true
        }
    }

    private var isFlatList: Bool {
        isSearching || sortOption != .byCategory
    }

    private var flatSortedProducts: [Product] {
        let list = filteredProducts
        if isSearching {
            let normalizedQuery = Self.normalizeForSearch(trimmedQuery)
            return list.sorted { lhs, rhs in
                let lRank = Self.searchRank(for: lhs.name, query: normalizedQuery)
                let rRank = Self.searchRank(for: rhs.name, query: normalizedQuery)
                if lRank != rRank { return lRank < rRank }
                let lFreq = frequentScoreByProductID[lhs.id, default: 0]
                let rFreq = frequentScoreByProductID[rhs.id, default: 0]
                if lFreq != rFreq { return lFreq > rFreq }
                return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
            }
        }
        switch sortOption {
        case .byCategory, .alphabetical:
            return list.sorted {
                $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
            }
        case .frequent:
            return list.sorted { lhs, rhs in
                let lFreq = frequentScoreByProductID[lhs.id, default: 0]
                let rFreq = frequentScoreByProductID[rhs.id, default: 0]
                if lFreq != rFreq { return lFreq > rFreq }
                return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
            }
        }
    }

    private var groupedProducts: [(category: ProductCategory, items: [Product])] {
        let grouped = Dictionary(grouping: filteredProducts, by: \.category)
        return ProductCategory.allCases.compactMap { category in
            guard let items = grouped[category], !items.isEmpty else { return nil }
            let sorted = items.sorted {
                $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
            }
            return (category, sorted)
        }
    }

    var body: some View {
        List {
            Section {
                filterChipsBar
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
            }
            .listSectionMargins(.horizontal, 0)
            .listSectionSeparator(.hidden)

            if filteredProducts.isEmpty {
                Section {
                    ContentUnavailableView {
                        VStack(spacing: 12) {
                            CoolinarIconView(icon: .search, size: CoolinarIconSize.empty)
                                .foregroundStyle(.secondary)
                            Text("Ничего не найдено")
                        }
                    } description: {
                        Text("Попробуйте изменить поисковый запрос или сбросить фильтры.")
                    } actions: {
                        if hasActiveFilters || isSearching {
                            Button("Сбросить фильтры") {
                                resetFilters()
                                searchText = ""
                            }
                            .buttonStyle(.bordered)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 20)
                    .listRowBackground(Color.clear)
                }
            } else if isFlatList {
                Section {
                    ForEach(flatSortedProducts) { product in
                        productRow(for: product, showCategoryInSubtitle: true)
                    }
                }
            } else {
                ForEach(groupedProducts, id: \.category) { group in
                    Section(group.category.localizedTitle) {
                        ForEach(group.items) { product in
                            productRow(for: product, showCategoryInSubtitle: false)
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .listSectionSpacing(8)
        .contentMargins(.top, 4, for: .scrollContent)
        .searchable(text: $searchText, prompt: "Поиск по каталогу")
    }

    private var filterChipsBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                // 1. Сортировка ▾
                Menu {
                    ForEach(ProductCatalogSortOption.allCases) { option in
                        Button {
                            sortOption = option
                        } label: {
                            if sortOption == option {
                                Label(option.title, image: CoolinarIcon.checkmark.rawValue)
                            } else {
                                Text(option.title)
                            }
                        }
                    }
                } label: {
                    let isActive = sortOption != .byCategory
                    HStack(spacing: 5) {
                        CoolinarIconView(icon: .sort, size: CoolinarIconSize.micro)
                        Text(isActive ? sortOption.title : "Сортировка")
                            .font(.subheadline.weight(isActive ? .semibold : .regular))
                        CoolinarIconView(icon: .chevronDown, size: CoolinarIconSize.micro)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(
                        isActive ? sectionAccent.accent : Color(uiColor: .secondarySystemGroupedBackground),
                        in: Capsule()
                    )
                    .foregroundStyle(isActive ? sectionAccent.foreground : .primary)
                }
                .accessibilityIdentifier("catalog.sortMenu")

                // 2. Категория ▾
                Menu {
                    Button {
                        selectedCategory = nil
                    } label: {
                        if selectedCategory == nil {
                            Label("Все категории", image: CoolinarIcon.checkmark.rawValue)
                        } else {
                            Text("Все категории")
                        }
                    }
                    Divider()
                    ForEach(availableCategories, id: \.self) { category in
                        Button {
                            selectedCategory = category
                        } label: {
                            if selectedCategory == category {
                                Label(category.localizedTitle, image: CoolinarIcon.checkmark.rawValue)
                            } else {
                                Text(category.localizedTitle)
                            }
                        }
                    }
                } label: {
                    let isActive = selectedCategory != nil
                    HStack(spacing: 5) {
                        Text(selectedCategory?.localizedTitle ?? "Категория")
                            .font(.subheadline.weight(isActive ? .semibold : .regular))
                        CoolinarIconView(icon: .chevronDown, size: CoolinarIconSize.micro)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(
                        isActive ? sectionAccent.accent : Color(uiColor: .secondarySystemGroupedBackground),
                        in: Capsule()
                    )
                    .foregroundStyle(isActive ? sectionAccent.foreground : .primary)
                }
                .accessibilityIdentifier("catalog.categoryMenu")

                // 3. Частые
                toggleChip(title: "Частые", isSelected: $onlyFrequent, id: "catalog.filterFrequent")

                // 4. В запасах
                toggleChip(title: "В запасах", isSelected: $onlyInFridge, id: "catalog.filterInFridge")

                // 5. Мои
                toggleChip(title: "Мои", isSelected: $onlyCustom, id: "catalog.filterCustom")

                // 6. Без КБЖУ
                toggleChip(title: "Без КБЖУ", isSelected: $onlyMissingNutrition, id: "catalog.filterMissingNutrition")

                // Сброс фильтров
                if hasActiveFilters {
                    Button {
                        resetFilters()
                    } label: {
                        HStack(spacing: 4) {
                            CoolinarIconView(icon: .closeCircle, size: CoolinarIconSize.micro)
                            Text("Сбросить")
                                .font(.subheadline.weight(.medium))
                        }
                        .padding(.horizontal, 11)
                        .padding(.vertical, 6)
                        .background(CoolinarTheme.neutralSoft, in: Capsule())
                        .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("catalog.resetFilters")
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 4)
        }
    }

    private func toggleChip(title: String, isSelected: Binding<Bool>, id: String) -> some View {
        Button {
            isSelected.wrappedValue.toggle()
        } label: {
            Text(title)
                .font(.subheadline.weight(isSelected.wrappedValue ? .semibold : .regular))
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(
                    isSelected.wrappedValue
                        ? sectionAccent.accent
                        : Color(uiColor: .secondarySystemGroupedBackground),
                    in: Capsule()
                )
                .foregroundStyle(isSelected.wrappedValue ? sectionAccent.foreground : .primary)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }

    private func productRow(for product: Product, showCategoryInSubtitle: Bool) -> some View {
        Button {
            onSelect(product)
        } label: {
            HStack(spacing: 12) {
                ProductIconView(iconName: product.iconName, category: product.category, size: 34)

                VStack(alignment: .leading, spacing: 2) {
                    Text(product.name)
                        .font(.body)
                        .foregroundStyle(.primary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)

                    if let subtitle = subtitleText(for: product, showCategory: showCategoryInSubtitle) {
                        Text(subtitle.text)
                            .font(.caption)
                            .foregroundStyle(subtitle.isPositive ? CoolinarTheme.positive : Color.secondary)
                            .lineLimit(1)
                    }
                }

                Spacer(minLength: 8)

                Text(product.baseUnit.localizedShortTitle)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("\(accessibilityPrefix)\(product.name)")
    }

    private func subtitleText(for product: Product, showCategory: Bool) -> (text: String, isPositive: Bool)? {
        if let qty = fridgeQuantityByProductID[product.id] {
            let text = showCategory
                ? "\(product.category.localizedTitle) · В запасах · \(qty)"
                : "В запасах · \(qty)"
            return (text, true)
        }

        if let kcal = product.caloriesPer100 {
            let kcalInt = Int(kcal.rounded())
            let unitSuffix = product.baseUnit == .milliliter ? "мл" : "г"
            let text = showCategory
                ? "\(product.category.localizedTitle) · \(kcalInt) ккал"
                : "\(kcalInt) ккал / 100 \(unitSuffix)"
            return (text, false)
        }

        if showCategory {
            let text = product.householdID != nil
                ? "\(product.category.localizedTitle) · Мой продукт"
                : product.category.localizedTitle
            return (text, false)
        }

        if product.householdID != nil {
            return ("Мой продукт", false)
        }

        return nil
    }

    private func resetFilters() {
        sortOption = .byCategory
        selectedCategory = nil
        onlyFrequent = false
        onlyInFridge = false
        onlyCustom = false
        onlyMissingNutrition = false
    }

    private static func normalizeForSearch(_ text: String) -> String {
        text.trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
            .replacingOccurrences(of: "ё", with: "е")
    }

    private static func searchRank(for name: String, query: String) -> Int {
        let normalizedName = normalizeForSearch(name)
        if normalizedName == query { return 0 }
        if normalizedName.hasPrefix(query) { return 1 }
        return 2
    }
}
