import SwiftUI
import UIKit

private enum RecipeDetailTab: String, CaseIterable, Identifiable {
    case overview
    case ingredients
    case steps

    var id: String { rawValue }

    var title: String {
        switch self {
        case .overview: return "Обзор"
        case .ingredients: return "Ингредиенты"
        case .steps: return "Шаги"
        }
    }
}

struct RecipeDetailView: View {
    @Environment(\.coolinarAccent) private var sectionAccent
    @Environment(AppDependencies.self) private var dependencies
    let recipe: Recipe
    @Bindable var viewModel: RecipesViewModel
    let onDidMutate: (() async -> Void)?

    private let heroBelowBarHeight: CGFloat = 190
    private let heroSheetOverlap: CGFloat = 24
    private var heroClearDistance: CGFloat { hasCoverImage ? (heroBelowBarHeight - heroSheetOverlap) : 0 }
    private var maxCollapseDistance: CGFloat { heroClearDistance + titleBlockHeight }

    @State private var selectedServings: Int
    @State private var selectedTab: RecipeDetailTab = .overview
    @State private var titleBlockHeight: CGFloat = 104
    @State private var tabBarHeight: CGFloat = 42
    @State private var heroCollapseOffset: CGFloat = 0
    @State private var heroPullDown: CGFloat = 0
    @State private var tabScrollOffsets: [RecipeDetailTab: CGFloat] = [
        .overview: 0,
        .ingredients: 0,
        .steps: 0
    ]
    @State private var overviewScrollPosition = ScrollPosition(edge: .top)
    @State private var ingredientsScrollPosition = ScrollPosition(edge: .top)
    @State private var stepsScrollPosition = ScrollPosition(edge: .top)
    @State private var isShowingEditor = false
    @State private var isShowingAddToMenuSheet = false
    @State private var shareSheetPayload: SharePayloadItem?
    @State private var copiedToastText: String?
    @Namespace private var tabIndicatorNS

    init(
        recipe: Recipe,
        viewModel: RecipesViewModel,
        initialServings: Int? = nil,
        onDidMutate: (() async -> Void)? = nil
    ) {
        self.recipe = recipe
        self.viewModel = viewModel
        self.onDidMutate = onDidMutate
        _selectedServings = State(initialValue: initialServings ?? recipe.baseServings)
    }

    private var currentRecipe: Recipe {
        viewModel.items.first(where: { $0.id == recipe.id })?.recipe ?? recipe
    }

    private var estimate: RecipeCostEstimate {
        CostAndDeductionEngine.estimateRecipeCost(
            recipe: currentRecipe,
            servings: selectedServings,
            productsByID: viewModel.productsByID,
            fridgeItems: viewModel.fridgeItems,
            variantsByID: viewModel.variantsByID,
            storePrices: viewModel.storePrices,
            preferredStoreID: viewModel.preferredStoreID
        )
    }

    private var nutrition: RecipeNutritionEstimate {
        NutritionEngine.estimateRecipeNutrition(
            recipe: currentRecipe,
            servings: selectedServings,
            productsByID: viewModel.productsByID,
            variantsByID: viewModel.variantsByID
        )
    }

    private var scale: Double {
        Double(selectedServings) / Double(max(1, currentRecipe.baseServings))
    }

    private var hasCoverImage: Bool {
        currentRecipe.imagePath.flatMap { RecipeImageStorage.loadImage(at: $0) } != nil
    }

    private var effectiveAccent: CoolinarSectionAccent {
        _ = dependencies.syncEngine.remoteRevision
        return ProductAdaptiveColor.recipeCoverAccent(path: currentRecipe.imagePath) ?? sectionAccent
    }

    private var heroCollapseProgress: CGFloat {
        guard hasCoverImage else { return 1 }
        return min(1, max(0, heroCollapseOffset / max(1, heroClearDistance)))
    }

    private var isNavBarOpaque: Bool {
        !hasCoverImage || heroCollapseProgress >= 0.78
    }

    private var navBarBackdropOpacity: Double {
        guard hasCoverImage else { return 1 }
        return Double(min(1, max(0, (heroCollapseProgress - 0.55) / 0.45)))
    }

    private var isTitleInNavBar: Bool {
        heroCollapseOffset >= heroClearDistance + 24
    }

    private var toolbarIconColor: Color {
        isNavBarOpaque ? .primary : .white
    }

    var body: some View {
        unifiedLayout(coverPath: hasCoverImage ? currentRecipe.imagePath : nil)
        .coolinarSectionAccent(effectiveAccent)
        .background(CoolinarTheme.warmBackground)
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .coolinarBackButton(color: toolbarIconColor)
        .toolbarBackground(hasCoverImage ? .hidden : .automatic, for: .navigationBar)
        .toolbarColorScheme(isNavBarOpaque ? nil : .dark, for: .navigationBar)
        .task {
            if viewModel.items.isEmpty {
                await viewModel.load()
            }
        }
        .onChange(of: dependencies.syncEngine.remoteRevision) { _, _ in
            Task { await viewModel.load() }
        }
        .onChange(of: selectedTab) { _, newTab in
            syncScrollForTab(newTab)
        }
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text(currentRecipe.title)
                    .font(.headline)
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .opacity(isTitleInNavBar ? 1 : 0)
                    .animation(.easeInOut(duration: 0.18), value: isTitleInNavBar)
            }

            ToolbarItem(placement: .topBarTrailing) {
                Menu {
                    Button {
                        if let url = SharePDFRenderer.renderRecipePDF(
                            recipe: currentRecipe,
                            servings: selectedServings,
                            productsByID: viewModel.productsByID,
                            variantsByID: viewModel.variantsByID,
                            nutrition: nutrition
                        ) {
                            shareSheetPayload = SharePayloadItem(items: [url])
                        }
                    } label: {
                        Label("Поделиться PDF", image: CoolinarIcon.docPDF.rawValue)
                    }
                    .accessibilityIdentifier("recipeDetail.sharePDFButton")

                    Button {
                        let text = ShareFormatter.formatRecipeText(
                            recipe: currentRecipe,
                            servings: selectedServings,
                            productsByID: viewModel.productsByID,
                            variantsByID: viewModel.variantsByID,
                            nutrition: nutrition
                        )
                        shareSheetPayload = SharePayloadItem(items: [text])
                    } label: {
                        Label("Поделиться текстом", image: CoolinarIcon.docText.rawValue)
                    }
                    .accessibilityIdentifier("recipeDetail.shareTextButton")

                    Button {
                        let text = ShareFormatter.formatRecipeText(
                            recipe: currentRecipe,
                            servings: selectedServings,
                            productsByID: viewModel.productsByID,
                            variantsByID: viewModel.variantsByID,
                            nutrition: nutrition
                        )
                        UIPasteboard.general.string = text
                        showCopiedToast("Рецепт скопирован")
                    } label: {
                        Label("Скопировать текст", image: CoolinarIcon.copy.rawValue)
                    }
                    .accessibilityIdentifier("recipeDetail.copyTextButton")
                } label: {
                    CoolinarIconView(icon: .share, size: CoolinarIconSize.toolbar)
                        .foregroundStyle(toolbarIconColor)
                }
                .accessibilityLabel("Поделиться")
                .accessibilityIdentifier("recipeDetail.shareMenu")
            }

            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    Task {
                        await viewModel.toggleFavorite(currentRecipe)
                        await onDidMutate?()
                    }
                } label: {
                    CoolinarIconView(icon: currentRecipe.isFavorite ? .heartFill : .heart, size: CoolinarIconSize.toolbar)
                        .foregroundStyle(currentRecipe.isFavorite ? CoolinarTheme.favorite : toolbarIconColor)
                }
            }
        }
        .sheet(isPresented: $isShowingAddToMenuSheet) {
            AddRecipeToMenuSheet(
                recipe: currentRecipe,
                initialServings: selectedServings
            ) { date, mealType, servings in
                let slot = MealSlot(
                    householdID: viewModel.householdID,
                    date: Calendar.current.startOfDay(for: date),
                    mealType: mealType,
                    recipeID: currentRecipe.id,
                    servings: servings,
                    status: .planned
                )
                do {
                    try await dependencies.mealPlanRepository.save(slot)
                    await onDidMutate?()
                    showCopiedToast("Добавлено в меню")
                } catch {
                    viewModel.errorMessage = error.localizedDescription
                }
            }
            .coolinarSectionAccent(effectiveAccent)
        }
        .sheet(item: $shareSheetPayload) { payload in
            ActivityShareSheet(items: payload.items)
        }
        .overlay(alignment: .bottom) {
            if let toast = copiedToastText {
                HStack(spacing: 8) {
                    CoolinarIconView(icon: .checkmarkCircle, size: CoolinarIconSize.control)
                        .foregroundStyle(CoolinarTheme.positive)
                    Text(toast)
                        .font(.subheadline.weight(.semibold))
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(.regularMaterial, in: Capsule())
                .shadow(color: Color.black.opacity(0.12), radius: 8, y: 4)
                .padding(.bottom, 20)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("share.copiedToast")
            }
        }
        .animation(.snappy, value: copiedToastText)
        .navigationDestination(isPresented: $isShowingEditor) {
            RecipeEditorView(
                householdID: viewModel.householdID,
                existingRecipe: currentRecipe,
                products: viewModel.allProducts,
                variantsByProductID: viewModel.variantsByProductID,
                fridgeProductIDs: viewModel.fridgeProductIDs,
                fridgeQuantityByProductID: viewModel.fridgeQuantityByProductID,
                frequentScoreByProductID: viewModel.frequentScoreByProductID
            ) { updated in
                await viewModel.saveRecipe(updated)
                await onDidMutate?()
            }
        }
    }

    private var tabBar: some View {
        VStack(spacing: 0) {
            HStack(spacing: 0) {
                ForEach(RecipeDetailTab.allCases) { tab in
                    let isSelected = selectedTab == tab
                    Button {
                        withAnimation(.snappy(duration: 0.25)) {
                            selectedTab = tab
                        }
                    } label: {
                        VStack(spacing: 8) {
                            Text(tab.title)
                                .font(.subheadline.weight(isSelected ? .semibold : .medium))
                                .foregroundStyle(isSelected ? .primary : .secondary)
                                .frame(maxWidth: .infinity)

                            ZStack {
                                Color.clear.frame(height: 2.5)
                                if isSelected {
                                    Capsule()
                                        .fill(effectiveAccent.accent)
                                        .frame(height: 2.5)
                                        .padding(.horizontal, 20)
                                        .matchedGeometryEffect(id: "recipeDetailTabIndicator", in: tabIndicatorNS)
                                }
                            }
                        }
                        .padding(.top, 6)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("recipeDetail.tab.\(tab.rawValue)")
                }
            }
            Divider()
        }
        .background(CoolinarTheme.warmBackground)
        .animation(.snappy(duration: 0.25), value: selectedTab)
    }

    private func unifiedLayout(coverPath: String?) -> some View {
        GeometryReader { rootGeo in
            let topBarHeight = max(0, rootGeo.frame(in: .global).minY)
            let headerCornerRadius = coverPath != nil ? heroSheetOverlap * (1 - heroCollapseProgress) : 0
            let headerOffsetY = heroClearDistance - heroCollapseOffset + heroPullDown

            ZStack(alignment: .top) {
                // Слой 0: Hero-фото под статусбар (только если есть обложка)
                if let coverPath {
                    ZStack(alignment: .top) {
                        RecipeImageView(path: coverPath, contentMode: .fill)
                            .id("\(coverPath)-\(dependencies.syncEngine.remoteRevision)")
                            .frame(
                                width: rootGeo.size.width,
                                height: topBarHeight + heroBelowBarHeight + heroPullDown
                            )
                            .clipped()

                        LinearGradient(
                            colors: [
                                Color.black.opacity(0.48),
                                Color.black.opacity(0.18),
                                Color.clear
                            ],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                        .frame(width: rootGeo.size.width, height: topBarHeight + 56)
                    }
                    .offset(y: -topBarHeight - min(heroCollapseOffset, heroClearDistance) * 0.35)
                    .opacity(Double(1 - heroCollapseProgress))
                    .allowsHitTesting(false)
                    .zIndex(0)
                }

                // Слой 1: Контейнер с обрезкой ровно по нижней границе топбара
                ZStack(alignment: .top) {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 0) {
                            heroScrollTab(
                                tab: .overview,
                                scrollPosition: $overviewScrollPosition,
                                viewportHeight: rootGeo.size.height
                            ) {
                                overviewTabContent
                            }
                            .frame(width: rootGeo.size.width, height: rootGeo.size.height)
                            .id(RecipeDetailTab.overview)

                            heroScrollTab(
                                tab: .ingredients,
                                scrollPosition: $ingredientsScrollPosition,
                                viewportHeight: rootGeo.size.height
                            ) {
                                ingredientsTabContent
                            }
                            .frame(width: rootGeo.size.width, height: rootGeo.size.height)
                            .id(RecipeDetailTab.ingredients)

                            heroScrollTab(
                                tab: .steps,
                                scrollPosition: $stepsScrollPosition,
                                viewportHeight: rootGeo.size.height
                            ) {
                                stepsTabContent
                            }
                            .frame(width: rootGeo.size.width, height: rootGeo.size.height)
                            .id(RecipeDetailTab.steps)
                        }
                        .scrollTargetLayout()
                    }
                    .scrollTargetBehavior(.paging)
                    .scrollPosition(id: Binding<RecipeDetailTab?>(
                        get: { selectedTab },
                        set: { if let newTab = $0, newTab != selectedTab { selectedTab = newTab } }
                    ))
                    .frame(width: rootGeo.size.width, height: rootGeo.size.height)

                    // Название и кнопка «Добавить в меню» прокручиваются вверх под топбар; закрепляется только tabBar
                    VStack(spacing: 0) {
                        headerBlock(cornerRadius: headerCornerRadius)
                            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { newHeight in
                                if newHeight > 0 { titleBlockHeight = newHeight }
                            }

                        tabBar
                            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { newHeight in
                                if newHeight > 0 { tabBarHeight = newHeight }
                            }
                    }
                    .offset(y: headerOffsetY)
                }
                .frame(width: rootGeo.size.width, height: rootGeo.size.height, alignment: .top)
                .clipped()
                .zIndex(1)

                // Слой 2: Непрозрачная подложка топбара, проявляющаяся при сворачивании шапки
                if coverPath != nil {
                    VStack(spacing: 0) {
                        CoolinarTheme.warmBackground
                        Divider()
                    }
                    .frame(width: rootGeo.size.width, height: topBarHeight)
                    .offset(y: -topBarHeight)
                    .opacity(navBarBackdropOpacity)
                    .allowsHitTesting(false)
                    .zIndex(2)
                }
            }
        }
        .ignoresSafeArea(edges: .bottom)
    }

    private func heroScrollTab<Content: View>(
        tab: RecipeDetailTab,
        scrollPosition: Binding<ScrollPosition>,
        viewportHeight: CGFloat,
        @ViewBuilder content: () -> Content
    ) -> some View {
        ScrollView(showsIndicators: false) {
            VStack(spacing: 0) {
                Color.clear
                    .frame(height: maxCollapseDistance + tabBarHeight)

                content()
                    .padding(.horizontal)
                    .padding(.top, 16)
                    .padding(.bottom, 40)
                    .frame(
                        maxWidth: .infinity,
                        minHeight: max(0, viewportHeight - tabBarHeight + 24),
                        alignment: .top
                    )
                    .background(CoolinarTheme.warmBackground)
            }
        }
        .scrollPosition(scrollPosition)
        .onScrollGeometryChange(for: CGFloat.self) { geo in
            geo.contentOffset.y + geo.contentInsets.top
        } action: { _, newY in
            handleTabScroll(tab: tab, offsetY: newY)
        }
    }

    private func handleTabScroll(tab: RecipeDetailTab, offsetY: CGFloat) {
        tabScrollOffsets[tab] = offsetY
        guard tab == selectedTab else { return }
        heroCollapseOffset = min(maxCollapseDistance, max(0, offsetY))
        heroPullDown = hasCoverImage ? max(0, -offsetY) : 0
    }

    private func syncScrollForTab(_ newTab: RecipeDetailTab) {
        let currentOffset = tabScrollOffsets[newTab] ?? 0
        if heroCollapseOffset < maxCollapseDistance {
            if abs(currentOffset - heroCollapseOffset) > 1 {
                scrollPositionBinding(for: newTab).wrappedValue.scrollTo(y: heroCollapseOffset)
                tabScrollOffsets[newTab] = heroCollapseOffset
            }
        } else if currentOffset < maxCollapseDistance {
            scrollPositionBinding(for: newTab).wrappedValue.scrollTo(y: maxCollapseDistance)
            tabScrollOffsets[newTab] = maxCollapseDistance
        }
    }

    private func scrollPositionBinding(for tab: RecipeDetailTab) -> Binding<ScrollPosition> {
        switch tab {
        case .overview: return $overviewScrollPosition
        case .ingredients: return $ingredientsScrollPosition
        case .steps: return $stepsScrollPosition
        }
    }

    private func headerBlock(cornerRadius: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(currentRecipe.title)
                .font(.title2.bold())
                .foregroundStyle(.primary)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 10) {
                Button {
                    isShowingAddToMenuSheet = true
                } label: {
                    CoolinarLabel("Добавить в меню", icon: .calendarAdd, size: CoolinarIconSize.control)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(effectiveAccent.foreground)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(effectiveAccent.accent, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("recipeDetail.addToMenuButton")

                Button {
                    isShowingEditor = true
                } label: {
                    CoolinarLabel("Изменить", icon: .edit, size: CoolinarIconSize.control)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.primary)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(CoolinarTheme.neutralSoft, in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("recipeDetail.editButton")
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, cornerRadius > 0 ? 18 : 10)
        .padding(.bottom, 10)
        .background(
            CoolinarTheme.warmBackground,
            in: UnevenRoundedRectangle(
                topLeadingRadius: cornerRadius,
                bottomLeadingRadius: 0,
                bottomTrailingRadius: 0,
                topTrailingRadius: cornerRadius,
                style: .continuous
            )
        )
    }

    private var overviewTabContent: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 12) {
                RecipeBentoTile(
                    title: "Категория",
                    subtitle: currentRecipe.category.localizedTitle,
                    adaptivePalette: currentRecipe.category.adaptivePalette,
                    style: .popOutIcon
                ) {
                    DishCategoryIllustration(category: currentRecipe.category, isAccent: true, size: 84)
                }

                RecipeBentoTile(
                    title: "Способ готовки",
                    subtitle: currentRecipe.cookingMethod?.localizedTitle ?? "Не указан",
                    subtitleColor: currentRecipe.cookingMethod == nil ? .secondary : .primary,
                    adaptivePalette: currentRecipe.cookingMethod?.adaptivePalette,
                    style: .popOutIcon
                ) {
                    if let method = currentRecipe.cookingMethod {
                        KitchenApplianceIllustration(method: method, isAccent: true, size: 84)
                    } else {
                        Circle()
                            .fill(CoolinarTheme.neutralSoft)
                            .frame(width: 56, height: 56)
                            .overlay(
                                Text("—")
                                    .font(.system(size: 26, weight: .bold, design: .rounded))
                                    .foregroundStyle(.secondary)
                            )
                    }
                }
            }

            metricsBar

            if nutrition.hasData {
                NutritionSummaryCard(
                    title: "КБЖУ на 1 порцию",
                    subtitle: selectedServings > 1
                        ? "Всего на \(selectedServings) порц.: \(NutritionFormatter.kcal(nutrition.total.calories)) ккал"
                        : "По сырым ингредиентам",
                    macros: nutrition.perServing,
                    footerNote: nutrition.hasMissingNutrition
                        ? "Учтено \(nutrition.coveredIngredientsCount) из \(nutrition.totalExactIngredientsCount) ингредиентов (у остальных не задано КБЖУ или вес 1 шт)"
                        : nil
                )
            }

            let trimmedDescription = currentRecipe.descriptionText.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmedDescription.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Описание")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Text(trimmedDescription)
                        .font(.body)
                        .foregroundStyle(.primary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .coolinarCardStyle()
            }
        }
    }

    private var metricsBar: some View {
        HStack(spacing: 0) {
            VStack(spacing: 4) {
                Text("Время")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if currentRecipe.prepTimeMinutes != nil {
                    Text(RecipePrepTimeFormatter.formatted(currentRecipe.prepTimeMinutes))
                        .font(.subheadline.weight(.semibold).monospacedDigit())
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                } else {
                    Text("—")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity)

            Divider()
                .frame(height: 30)

            VStack(spacing: 4) {
                Text("Сложность")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                HStack(spacing: 2) {
                    ForEach(1...3, id: \.self) { star in
                        CoolinarIconView(icon: star <= currentRecipe.difficulty.starCount ? .starFill : .star, size: CoolinarIconSize.inline)
                            .font(.caption2)
                            .foregroundStyle(star <= currentRecipe.difficulty.starCount ? Color.primary : Color.secondary.opacity(0.45))
                    }
                }
                Text(currentRecipe.difficulty.localizedTitle)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.primary)
            }
            .frame(maxWidth: .infinity)

            Divider()
                .frame(height: 30)

            VStack(spacing: 4) {
                Text("За порцию")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if let perServing = estimate.costPerServing, perServing > 0 {
                    Text("~\(Int(perServing.rounded())) \(CoolinarCurrency.currentSymbol)")
                        .font(.subheadline.weight(.semibold).monospacedDigit())
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                } else if estimate.hasMissingPrices {
                    Text("Нет цены")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                } else {
                    Text("—")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity)
        }
        .coolinarCardStyle()
    }

    private var ingredientsTabContent: some View {
        VStack(alignment: .leading, spacing: 14) {
            servingsCard
            ingredientsCard
        }
    }

    private var servingsCard: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text("Порции")
                    .font(.headline)
                if let total = estimate.totalCost, total > 0 {
                    Text("Всего: ~\(Int(total.rounded())) \(CoolinarCurrency.currentSymbol)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else if estimate.hasMissingPrices {
                    Text("Нет цены у части продуктов")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    Text("Пересчёт количества")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()

            HStack(spacing: 14) {
                Button {
                    selectedServings = max(1, selectedServings - 1)
                } label: {
                    CoolinarIconView(icon: .minus, size: CoolinarIconSize.control)
                        .font(.subheadline.weight(.semibold))
                        .frame(width: 34, height: 34)
                        .background(CoolinarTheme.neutralSoft, in: Circle())
                        .foregroundStyle(.primary)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("recipeDetail.servingsMinusButton")

                Text("\(selectedServings)")
                    .font(.title3.bold().monospacedDigit())
                    .frame(minWidth: 28)
                    .accessibilityIdentifier("recipeDetail.servingsValue")

                Button {
                    selectedServings += 1
                } label: {
                    CoolinarIconView(icon: .plus, size: CoolinarIconSize.control)
                        .font(.subheadline.weight(.semibold))
                        .frame(width: 34, height: 34)
                        .background(effectiveAccent.accent, in: Circle())
                        .foregroundStyle(effectiveAccent.foreground)
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("recipeDetail.servingsPlusButton")
            }
        }
        .coolinarCardStyle()
    }

    private var stepsTabContent: some View {
        VStack(alignment: .leading, spacing: 14) {
            if currentRecipe.steps.isEmpty {
                VStack(spacing: 8) {
                    Text("Шаги приготовления пока не добавлены")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.primary)
                    Text("Нажмите «Изменить», чтобы добавить пошаговую инструкцию")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 24)
                .coolinarCardStyle()
            } else {
                stepsCard
            }
        }
    }

    private func showCopiedToast(_ message: String) {
        copiedToastText = message
        Task {
            try? await Task.sleep(for: .seconds(3.5))
            if copiedToastText == message {
                copiedToastText = nil
            }
        }
    }

    private var ingredientsCard: some View {
        let visibleIngredients = currentRecipe.ingredients.filter { viewModel.productsByID[$0.productID] != nil }
        let sortedIngredients = Recipe.sortedIngredientsByCategory(visibleIngredients, productsByID: viewModel.productsByID)

        return VStack(alignment: .leading, spacing: 12) {
            Text("Ингредиенты")
                .font(.headline)

            if sortedIngredients.isEmpty {
                Text("Ингредиенты пока не добавлены")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(sortedIngredients) { ing in
                    if let product = viewModel.productsByID[ing.productID] {
                        let exactNeeded = UnitConverter.toBaseUnit(
                            quantity: ing.quantity * scale,
                            from: ing.unit,
                            expectedBaseUnit: product.baseUnit,
                            gramsPerPiece: product.gramsPerPiece,
                            gramsPerPackage: product.gramsPerPackage
                        )
                        let available: Double = {
                            if let variantID = ing.variantID {
                                return viewModel.fridgeItems
                                    .filter { $0.deletedAt == nil && $0.productID == product.id && $0.variantID == variantID }
                                    .reduce(0) { $0 + max(0, $1.quantityInBaseUnit) }
                            }
                            return viewModel.fridgeItems
                                .filter { $0.deletedAt == nil && $0.productID == product.id }
                                .reduce(0) { $0 + max(0, $1.quantityInBaseUnit) }
                        }()
                        let enough = exactNeeded.map { available + 0.0001 >= $0 } ?? true
                        let variant = ing.variantID.flatMap { viewModel.variantsByID[$0] }

                        HStack(spacing: 12) {
                            ProductIconView(iconName: product.iconName, category: product.category, size: 30)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(variant.map { "\(product.name) · \($0.name)" } ?? product.name)
                                    .font(.body)
                                if let exactNeeded, !enough, !ing.isOptional {
                                    let deficit = max(0, exactNeeded - available)
                                    Text("Не хватает \(UnitConverter.formatBaseQuantity(deficit, baseUnit: product.baseUnit))")
                                        .font(.caption)
                                        .foregroundStyle(CoolinarTheme.warning)
                                }
                            }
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
                            .font(exactNeeded != nil ? .subheadline.weight(.medium) : .subheadline)
                            .foregroundStyle(exactNeeded != nil ? (enough ? CoolinarTheme.positive : CoolinarTheme.warning) : .secondary)
                        }
                    }
                }
            }
        }
        .coolinarCardStyle()
    }

    private var stepsCard: some View {
        let sortedSteps = currentRecipe.steps.sorted { $0.order < $1.order }
        let numberedSteps = Self.indexedSteps(sortedSteps)

        return VStack(alignment: .leading, spacing: 14) {
            Text("Приготовление")
                .font(.headline)

            ForEach(Array(numberedSteps.enumerated()), id: \.element.step.id) { index, entry in
                let step = entry.step
                if index > 0 && step.kind == .text {
                    Divider()
                }
                if step.kind == .image {
                    if let path = step.imagePath, RecipeImageStorage.loadImage(at: path) != nil {
                        RecipeImageView(path: path, contentMode: .fill)
                            .id("\(path)-\(dependencies.syncEngine.remoteRevision)")
                            .frame(maxWidth: .infinity)
                            .frame(height: 200)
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

private struct AddRecipeToMenuSheet: View {
    @Environment(\.coolinarAccent) private var sectionAccent
    @Environment(\.dismiss) private var dismiss

    let recipe: Recipe
    let onConfirm: (Date, MealType, Int) async -> Void

    @State private var selectedDate: Date
    @State private var selectedMealType: MealType
    @State private var servings: Int
    @State private var isSaving = false

    private var quickDates: [(title: String, date: Date)] {
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        let tomorrow = cal.date(byAdding: .day, value: 1, to: today) ?? today
        let afterTomorrow = cal.date(byAdding: .day, value: 2, to: today) ?? today
        return [
            ("Сегодня", today),
            ("Завтра", tomorrow),
            ("Послезавтра", afterTomorrow)
        ]
    }

    init(
        recipe: Recipe,
        initialServings: Int,
        onConfirm: @escaping (Date, MealType, Int) async -> Void
    ) {
        self.recipe = recipe
        self.onConfirm = onConfirm

        let today = Calendar.current.startOfDay(for: Date())
        _selectedDate = State(initialValue: today)
        _servings = State(initialValue: max(1, min(20, initialServings)))

        let hour = Calendar.current.component(.hour, from: Date())
        let defaultMeal: MealType
        if hour < 11 {
            defaultMeal = .breakfast
        } else if hour < 16 {
            defaultMeal = .lunch
        } else if hour < 21 {
            defaultMeal = .dinner
        } else {
            defaultMeal = .snack
        }
        _selectedMealType = State(initialValue: defaultMeal)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Дата") {
                    HStack(spacing: 8) {
                        ForEach(quickDates, id: \.title) { option in
                            let isSelected = Calendar.current.isDate(selectedDate, inSameDayAs: option.date)
                            Button {
                                selectedDate = option.date
                            } label: {
                                Text(option.title)
                                    .font(.caption.weight(isSelected ? .semibold : .medium))
                                    .foregroundStyle(isSelected ? sectionAccent.foreground : .primary)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 8)
                                    .background(
                                        isSelected ? sectionAccent.accent : CoolinarTheme.neutralSoft,
                                        in: Capsule()
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .listRowInsets(EdgeInsets(top: 10, leading: 16, bottom: 6, trailing: 16))

                    DatePicker("Выбрать дату", selection: $selectedDate, displayedComponents: .date)
                }

                Section("Параметры") {
                    Picker("Приём пищи", selection: $selectedMealType) {
                        ForEach(MealType.allCases, id: \.self) { type in
                            Text(type.localizedTitle).tag(type)
                        }
                    }

                    Stepper("Порций: \(servings)", value: $servings, in: 1...20)
                }
            }
            .navigationTitle("В меню")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") {
                        dismiss()
                    }
                    .foregroundStyle(.primary)
                }

                ToolbarItem(placement: .confirmationAction) {
                    Button("Добавить") {
                        guard !isSaving else { return }
                        isSaving = true
                        Task {
                            await onConfirm(selectedDate, selectedMealType, servings)
                            dismiss()
                        }
                    }
                    .fontWeight(.semibold)
                    .foregroundStyle(.primary)
                    .disabled(isSaving)
                    .accessibilityIdentifier("addToMenu.confirmButton")
                }
            }
        }
        .presentationDetents([.medium])
    }
}
