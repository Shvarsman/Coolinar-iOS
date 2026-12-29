import SwiftUI

/// Единая карточка редактирования/добавления продукта в запасы
/// (используется и в `PantryView -> ProductDetailSheet`, и в `ProductPickerSheet`).
struct ProductCardEditorView: View {
    let product: Product
    let variants: [ProductVariant]
    let stores: [Store]
    let storePrices: [StoreProductPrice]
    let preferredStoreID: UUID?
    let initialVariantID: UUID?
    let initialQuantityInBaseUnit: Double
    let initialPricePerBaseUnit: Double?
    let initialExpiresAt: Date?
    let primaryButtonTitle: String
    let showDeleteButton: Bool
    let onSave: (UUID?, Double, MeasurementUnit, Double?, UUID?, Date?) async -> Void
    let onDelete: (() async -> Void)?
    let onMarkSpoiled: (() async -> Void)?
    let onCreateVariant: ((String, String?, Double?, Double?, Double?, Double?) async -> ProductVariant?)?
    let onToggleDefaultVariant: ((ProductVariant) async -> Void)?
    let onDeleteVariant: ((ProductVariant) async -> Void)?
    let closeIcon: CoolinarIcon
    let onClose: (() -> Void)?
    let onContentHeightChange: ((CGFloat) -> Void)?

    private enum FocusField: Hashable {
        case quantity, price
    }

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dismiss) private var dismiss

    @State private var selectedVariantID: UUID?
    @State private var quantityValue: Double
    @State private var selectedUnit: MeasurementUnit
    @State private var selectedPriceStoreID: UUID?
    @State private var standardUnitPriceText: String
    @State private var hasExpiration: Bool
    @State private var expirationDate: Date
    @State private var isShowingDeleteAlert = false
    @State private var isShowingCreateVariantSheet = false
    @State private var isStorePricesExpanded = false
    @State private var variantPendingDelete: ProductVariant?
    @State private var scrollOffset: CGFloat = 0
    @State private var inlineIconFrame: CGRect = .zero
    @FocusState private var focusedField: FocusField?

    init(
        product: Product,
        variants: [ProductVariant] = [],
        stores: [Store] = [],
        storePrices: [StoreProductPrice] = [],
        preferredStoreID: UUID? = nil,
        initialVariantID: UUID? = nil,
        initialQuantityInBaseUnit: Double,
        initialPricePerBaseUnit: Double?,
        initialExpiresAt: Date?,
        primaryButtonTitle: String,
        showDeleteButton: Bool = false,
        closeIcon: CoolinarIcon = .close,
        onClose: (() -> Void)? = nil,
        onSave: @escaping (UUID?, Double, MeasurementUnit, Double?, UUID?, Date?) async -> Void,
        onDelete: (() async -> Void)? = nil,
        onMarkSpoiled: (() async -> Void)? = nil,
        onCreateVariant: ((String, String?, Double?, Double?, Double?, Double?) async -> ProductVariant?)? = nil,
        onToggleDefaultVariant: ((ProductVariant) async -> Void)? = nil,
        onDeleteVariant: ((ProductVariant) async -> Void)? = nil,
        onContentHeightChange: ((CGFloat) -> Void)? = nil
    ) {
        self.product = product
        self.variants = variants
        self.stores = stores
        self.storePrices = storePrices
        self.preferredStoreID = preferredStoreID
        self.initialVariantID = initialVariantID
        self.initialQuantityInBaseUnit = initialQuantityInBaseUnit
        self.initialPricePerBaseUnit = initialPricePerBaseUnit
        self.initialExpiresAt = initialExpiresAt
        self.primaryButtonTitle = primaryButtonTitle
        self.showDeleteButton = showDeleteButton
        self.closeIcon = closeIcon
        self.onClose = onClose
        self.onSave = onSave
        self.onDelete = onDelete
        self.onMarkSpoiled = onMarkSpoiled
        self.onCreateVariant = onCreateVariant
        self.onToggleDefaultVariant = onToggleDefaultVariant
        self.onDeleteVariant = onDeleteVariant
        self.onContentHeightChange = onContentHeightChange

        let displayUnit = Self.resolvedDisplayUnit(for: product)
        let convertedQty = UnitConverter.fromBaseUnit(
            quantity: initialQuantityInBaseUnit,
            baseUnit: product.baseUnit,
            to: displayUnit,
            gramsPerPiece: product.gramsPerPiece,
            gramsPerPackage: product.gramsPerPackage
        ) ?? initialQuantityInBaseUnit

        _selectedVariantID = State(initialValue: initialVariantID)
        _quantityValue = State(initialValue: convertedQty)
        _selectedUnit = State(initialValue: displayUnit)

        let summary = StorePriceEngine.summarizePrices(
            forProductID: product.id,
            variantID: initialVariantID,
            stores: stores,
            storePrices: storePrices,
            preferredStoreID: preferredStoreID
        )
        let defaultStoreID = preferredStoreID ?? summary.cheapestStoreID ?? stores.first(where: \.isActive)?.id ?? stores.first?.id
        _selectedPriceStoreID = State(initialValue: defaultStoreID)

        if let defaultStoreID,
           let storeUnitPrice = StorePriceEngine.resolveExactStoreUnitPrice(
               productID: product.id,
               variantID: initialVariantID,
               storeID: defaultStoreID,
               storePrices: storePrices
           ), storeUnitPrice > 0 {
            _standardUnitPriceText = State(initialValue: StorePriceEngine.formatStandardValue(storeUnitPrice, baseUnit: product.baseUnit))
        } else if let pricePerBase = initialPricePerBaseUnit, pricePerBase > 0 {
            let standardFactor: Double = product.baseUnit == .piece ? 1 : 1000
            let priceForStandard = pricePerBase * standardFactor
            _standardUnitPriceText = State(initialValue: Self.formatDecimal(priceForStandard))
        } else {
            _standardUnitPriceText = State(initialValue: "")
        }

        _hasExpiration = State(initialValue: initialExpiresAt != nil)
        _expirationDate = State(
            initialValue: initialExpiresAt ?? (Calendar.current.date(byAdding: .day, value: 7, to: Date()) ?? Date())
        )
    }

    private static func availableUnits(for product: Product) -> [MeasurementUnit] {
        switch product.baseUnit {
        case .gram:
            if let pkg = product.packageUnit, (product.gramsPerPackage ?? 0) > 0 {
                return [pkg, .gram, .kilogram]
            }
            return [.gram, .kilogram]
        case .milliliter:
            return [.milliliter, .liter]
        case .piece:
            return [.piece]
        }
    }

    private static func resolvedDisplayUnit(for product: Product) -> MeasurementUnit {
        let allowed = availableUnits(for: product)
        if allowed.contains(product.defaultDisplayUnit) {
            return product.defaultDisplayUnit
        }
        return allowed.first ?? .piece
    }

    private func syncStateFromInputs() {
        let displayUnit = Self.resolvedDisplayUnit(for: product)
        let convertedQty = UnitConverter.fromBaseUnit(
            quantity: initialQuantityInBaseUnit,
            baseUnit: product.baseUnit,
            to: displayUnit,
            gramsPerPiece: product.gramsPerPiece,
            gramsPerPackage: product.gramsPerPackage
        ) ?? initialQuantityInBaseUnit

        selectedUnit = displayUnit
        selectedVariantID = initialVariantID
        quantityValue = convertedQty

        let summary = StorePriceEngine.summarizePrices(
            forProductID: product.id,
            variantID: initialVariantID,
            stores: stores,
            storePrices: storePrices,
            preferredStoreID: preferredStoreID
        )
        let defaultStoreID = preferredStoreID ?? summary.cheapestStoreID ?? stores.first(where: \.isActive)?.id ?? stores.first?.id
        selectedPriceStoreID = defaultStoreID
        refreshPriceFieldForSelectedStore(storeID: defaultStoreID, variantID: initialVariantID, fallbackPrice: initialPricePerBaseUnit)

        hasExpiration = initialExpiresAt != nil
        expirationDate = initialExpiresAt ?? (Calendar.current.date(byAdding: .day, value: 7, to: Date()) ?? Date())
    }

    private static func formatDecimal(_ value: Double) -> String {
        let rounded = (value * 100).rounded() / 100
        if rounded.truncatingRemainder(dividingBy: 1) == 0 {
            return String(Int(rounded))
        }
        return String(format: "%.2f", rounded)
    }

    private func refreshPriceFieldForSelectedStore(storeID: UUID?, variantID: UUID?, fallbackPrice: Double? = nil) {
        if let storeID,
           let storeUnitPrice = StorePriceEngine.resolveExactStoreUnitPrice(
               productID: product.id,
               variantID: variantID,
               storeID: storeID,
               storePrices: storePrices
           ), storeUnitPrice > 0 {
            standardUnitPriceText = StorePriceEngine.formatStandardValue(storeUnitPrice, baseUnit: product.baseUnit)
        } else if let fallbackPrice, fallbackPrice > 0 {
            let standardFactor: Double = product.baseUnit == .piece ? 1 : 1000
            standardUnitPriceText = Self.formatDecimal(fallbackPrice * standardFactor)
        } else {
            standardUnitPriceText = ""
        }
    }

    private var availableUnits: [MeasurementUnit] {
        Self.availableUnits(for: product)
    }

    private var priceUnitLabel: String {
        switch product.baseUnit {
        case .gram: return "1 кг"
        case .milliliter: return "1 л"
        case .piece: return "1 шт"
        }
    }

    private var stepAmount: Double {
        switch selectedUnit {
        case .gram, .milliliter: return 50
        case .kilogram, .liter: return 0.25
        case .can, .pack, .bunch: return 0.5
        case .piece: return 1
        default: return 1
        }
    }

    private var selectedVariant: ProductVariant? {
        selectedVariantID.flatMap { id in variants.first(where: { $0.id == id }) }
    }

    private var effectiveProductForNutrition: Product {
        selectedVariant?.effectiveProduct(over: product) ?? product
    }

    private var priceSummary: ProductStorePriceSummary {
        StorePriceEngine.summarizePrices(
            forProductID: product.id,
            variantID: selectedVariantID,
            stores: stores,
            storePrices: storePrices,
            preferredStoreID: preferredStoreID
        )
    }

    private var adaptivePalette: ProductAdaptivePalette {
        ProductAdaptiveColor.palette(iconName: product.iconName, category: product.category)
    }

    private func lerp(_ a: CGFloat, _ b: CGFloat, _ t: CGFloat) -> CGFloat {
        a + (b - a) * t
    }

    var body: some View {
        GeometryReader { geo in
            let safeTop = geo.safeAreaInsets.top
            let heroHeight = max(230, min(300, geo.size.height * 0.36))
            let topChromeHeight = safeTop + 52
            let expandDistance = max(120, heroHeight - topChromeHeight)
            let progress = min(max(scrollOffset / expandDistance, 0), 1)
            let isIconDocked = progress >= 0.99
            let cardMargin = lerp(14, 0, progress)
            let cardCorner = lerp(30, 0, progress)
            let iconStartSize: CGFloat = 136
            let iconEndSize: CGFloat = 52
            let currentIconSize = lerp(iconStartSize, iconEndSize, progress)
            let heroCenterX = geo.size.width / 2
            let heroCenterY = topChromeHeight + (heroHeight - topChromeHeight) / 2
            let targetCenterX: CGFloat = 16 + iconEndSize / 2
            let targetCenterY: CGFloat = inlineIconFrame.midY > 0
                ? inlineIconFrame.midY
                : (topChromeHeight + 22 + iconEndSize / 2)
            let currentIconX = lerp(heroCenterX, targetCenterX, progress)
            let currentIconY = lerp(heroCenterY, targetCenterY, progress)
            let backdropOpacity = Double(max(0, 1 - progress * 1.15))
            let navOpaqueOpacity = Double(min(max((progress - 0.80) / 0.20, 0), 1))

            ZStack(alignment: .top) {
                CoolinarTheme.warmBackground
                    .ignoresSafeArea()

                // 1. Адаптивный градиентный фон под цвет иконки продукта (уходит под статус-бар)
                ZStack {
                    LinearGradient(
                        colors: [adaptivePalette.topBackground, adaptivePalette.bottomBackground],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    Circle()
                        .fill(adaptivePalette.glowColor)
                        .frame(width: 260, height: 260)
                        .blur(radius: 56)
                        .opacity(colorScheme == .dark ? 0.28 : 0.42)
                        .offset(y: -(geo.size.height * 0.22))
                }
                .opacity(backdropOpacity)
                .ignoresSafeArea()

                // 2. Основной скролл с плавающей карточкой, раскрывающейся на весь экран
                ScrollViewReader { scrollProxy in
                    ScrollView {
                        VStack(spacing: 0) {
                            Color.clear
                                .frame(height: heroHeight)

                            VStack(spacing: 14) {
                                // Граббер (исчезает в раскрытом состоянии)
                                Capsule()
                                    .fill(Color.primary.opacity(0.18))
                                    .frame(width: 38, height: 4.5)
                                    .padding(.top, 8)
                                    .padding(.bottom, 2)
                                    .opacity(Double(max(0, 1 - progress * 1.4)))
                                    .frame(height: progress > 0.9 ? 0 : nil)
                                    .clipped()
                                    .contentShape(Rectangle())
                                    .onTapGesture {
                                        withAnimation(.spring(response: 0.38, dampingFraction: 0.84)) {
                                            scrollProxy.scrollTo("productCard.cardTop", anchor: .top)
                                        }
                                    }

                                // Шапка карточки: при раскрытии иконка приземляется сюда и скроллится ВМЕСТЕ с заголовком
                                HStack(alignment: .center, spacing: lerp(0, 12, progress)) {
                                    ProductIconView(
                                        iconName: product.iconName,
                                        category: product.category,
                                        size: iconEndSize
                                    )
                                    .opacity(isIconDocked ? 1 : 0)
                                    .frame(width: lerp(0, iconEndSize, progress), height: iconEndSize, alignment: .leading)
                                    .clipped()
                                    .onGeometryChange(for: CGRect.self) { proxy in
                                        proxy.frame(in: .named("productCardSpace"))
                                    } action: { newFrame in
                                        inlineIconFrame = newFrame
                                    }

                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(product.name)
                                            .font(.title3.weight(.bold))
                                            .foregroundStyle(.primary)
                                            .multilineTextAlignment(.leading)
                                            .fixedSize(horizontal: false, vertical: true)

                                        Text(product.category.localizedTitle)
                                            .font(.caption.weight(.medium))
                                            .foregroundStyle(.secondary)
                                            .padding(.horizontal, 10)
                                            .padding(.vertical, 3)
                                            .background(CoolinarTheme.neutralSoft, in: Capsule())
                                    }

                                    Spacer(minLength: 0)
                                }
                                .id("productCard.cardTop")

                                if showDeleteButton,
                                   let onMarkSpoiled,
                                   let expiresAt = initialExpiresAt,
                                   Calendar.current.startOfDay(for: expiresAt) < Calendar.current.startOfDay(for: Date()) {
                                    Button {
                                        Task { await onMarkSpoiled() }
                                    } label: {
                                        CoolinarLabel("Срок истёк — списать как испорченное", icon: .warning, size: CoolinarIconSize.control)
                                            .font(.subheadline.weight(.semibold))
                                            .foregroundStyle(.white)
                                            .frame(maxWidth: .infinity)
                                            .padding(.vertical, 10)
                                            .background(CoolinarTheme.destructive, in: Capsule())
                                    }
                                    .buttonStyle(.plain)
                                    .accessibilityIdentifier("productCard.spoiledBannerButton")
                                }

                                // Блок количества (всегда виден в свёрнутом состоянии)
                                VStack(spacing: 16) {
                                    Text("Остаток дома")
                                        .font(.subheadline.weight(.medium))
                                        .foregroundStyle(.secondary)

                                    HStack(spacing: 20) {
                                        Button {
                                            quantityValue = max(0, quantityValue - stepAmount)
                                        } label: {
                                            CoolinarIconView(icon: .minus, size: CoolinarIconSize.control)
                                                .frame(width: 48, height: 48)
                                                .background(CoolinarTheme.neutralSoft, in: Circle())
                                                .foregroundStyle(.primary)
                                        }
                                        .buttonStyle(.plain)
                                        .accessibilityIdentifier("productCard.minusButton")

                                        VStack(spacing: 2) {
                                            TextField("0", value: $quantityValue, format: .number.precision(.fractionLength(0...2)))
                                                .font(.system(size: 34, weight: .bold, design: .rounded).monospacedDigit())
                                                .multilineTextAlignment(.center)
                                                .keyboardType(.decimalPad)
                                                .focused($focusedField, equals: .quantity)
                                                .frame(minWidth: 90)
                                                .accessibilityIdentifier("productCard.quantityField")
                                            Text(selectedUnit.localizedShortTitle)
                                                .font(.subheadline)
                                                .foregroundStyle(.secondary)
                                                .accessibilityIdentifier("productCard.unitLabel")
                                        }

                                        Button {
                                            quantityValue += stepAmount
                                        } label: {
                                            CoolinarIconView(icon: .plus, size: CoolinarIconSize.control)
                                                .frame(width: 48, height: 48)
                                                .background(CoolinarTheme.accent, in: Circle())
                                                .foregroundStyle(CoolinarTheme.accentForeground)
                                        }
                                        .buttonStyle(.plain)
                                        .accessibilityIdentifier("productCard.plusButton")
                                    }

                                    if availableUnits.count > 1 {
                                        Picker("Единица", selection: $selectedUnit) {
                                            ForEach(availableUnits, id: \.self) { unit in
                                                Text(unit.localizedShortTitle).tag(unit)
                                            }
                                        }
                                        .pickerStyle(.segmented)
                                        .onChange(of: selectedUnit) { oldUnit, newUnit in
                                            if let inBase = UnitConverter.toBaseUnit(
                                                quantity: quantityValue,
                                                from: oldUnit,
                                                expectedBaseUnit: product.baseUnit,
                                                gramsPerPiece: product.gramsPerPiece,
                                                gramsPerPackage: product.gramsPerPackage
                                            ),
                                               let converted = UnitConverter.fromBaseUnit(
                                                quantity: inBase,
                                                baseUnit: product.baseUnit,
                                                to: newUnit,
                                                gramsPerPiece: product.gramsPerPiece,
                                                gramsPerPackage: product.gramsPerPackage
                                               ) {
                                                quantityValue = (converted * 100).rounded() / 100
                                            }
                                        }
                                    }
                                }
                                .coolinarCardStyle()
                                .id(FocusField.quantity)

                                // Подсказка раскрытия в свёрнутом состоянии
                                if progress < 0.35 {
                                    Button {
                                        withAnimation(.spring(response: 0.38, dampingFraction: 0.84)) {
                                            scrollProxy.scrollTo("productCard.cardTop", anchor: .top)
                                        }
                                    } label: {
                                        HStack(spacing: 5) {
                                            CoolinarIconView(icon: .chevronUp, size: CoolinarIconSize.micro)
                                            Text("Разновидность, срок, цены и КБЖУ")
                                                .font(.caption.weight(.medium))
                                        }
                                        .foregroundStyle(.secondary)
                                        .padding(.vertical, 2)
                                    }
                                    .buttonStyle(.plain)
                                    .opacity(Double(max(0, 1 - progress * 3.2)))
                                }

                                // Блок разновидности продукта (жирность, безлактозное, марка)
                                if !variants.isEmpty || onCreateVariant != nil {
                                    VStack(alignment: .leading, spacing: 10) {
                                        HStack {
                                            Text("Разновидность")
                                                .font(.subheadline.weight(.medium))
                                                .foregroundStyle(.secondary)
                                            Spacer()
                                            if let selectedVariant, let onToggleDefaultVariant {
                                                HStack(spacing: 10) {
                                                    Button {
                                                        Task { await onToggleDefaultVariant(selectedVariant) }
                                                    } label: {
                                                        CoolinarLabel(
                                                            selectedVariant.isDefaultChoice ? "Привычный" : "Обычно беру",
                                                            icon: selectedVariant.isDefaultChoice ? .starFill : .star,
                                                            size: CoolinarIconSize.inline,
                                                            spacing: 4
                                                        )
                                                        .font(.caption.weight(.semibold))
                                                        .foregroundStyle(selectedVariant.isDefaultChoice ? CoolinarTheme.warning : .secondary)
                                                    }
                                                    .buttonStyle(.plain)
                                                    .accessibilityIdentifier("productCard.defaultVariantButton")

                                                    if selectedVariant.householdID != nil, onDeleteVariant != nil {
                                                        Button(role: .destructive) {
                                                            variantPendingDelete = selectedVariant
                                                        } label: {
                                                            CoolinarIconView(icon: .trash, size: CoolinarIconSize.inline)
                                                                .foregroundStyle(.red)
                                                        }
                                                        .buttonStyle(.plain)
                                                        .accessibilityLabel("Удалить вариант \(selectedVariant.name)")
                                                        .accessibilityIdentifier("productCard.deleteVariantButton")
                                                    }
                                                }
                                            }
                                        }

                                        ScrollView(.horizontal, showsIndicators: false) {
                                            HStack(spacing: 8) {
                                                variantChip(title: "Обычный", isSelected: selectedVariantID == nil) {
                                                    selectedVariantID = nil
                                                }
                                                .accessibilityIdentifier("productCard.variant.none")

                                                ForEach(variants) { variant in
                                                    variantChip(
                                                        title: variant.isDefaultChoice ? "★ \(variant.name)" : variant.name,
                                                        isSelected: selectedVariantID == variant.id
                                                    ) {
                                                        selectedVariantID = variant.id
                                                    }
                                                    .accessibilityIdentifier("productCard.variant.\(variant.name)")
                                                    .contextMenu {
                                                        if variant.householdID != nil, onDeleteVariant != nil {
                                                            Button(role: .destructive) {
                                                                variantPendingDelete = variant
                                                            } label: {
                                                                Label("Удалить вариант", image: CoolinarIcon.trash.rawValue)
                                                            }
                                                        }
                                                    }
                                                }

                                                if onCreateVariant != nil {
                                                    Button {
                                                        isShowingCreateVariantSheet = true
                                                    } label: {
                                                        CoolinarLabel("Свой", icon: .plus, size: CoolinarIconSize.inline, spacing: 4)
                                                            .font(.caption.weight(.semibold))
                                                            .padding(.horizontal, 10)
                                                            .padding(.vertical, 6)
                                                            .background(CoolinarTheme.neutralSoft, in: Capsule())
                                                            .foregroundStyle(.primary)
                                                    }
                                                    .buttonStyle(.plain)
                                                }
                                            }
                                            .padding(.horizontal, 16)
                                        }
                                        .padding(.horizontal, -16)
                                    }
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .coolinarCardStyle()
                                }

                                // Объединённый блок: срок годности и цены по магазинам
                                VStack(alignment: .leading, spacing: 12) {
                                    VStack(alignment: .leading, spacing: 10) {
                                        Toggle("Срок годности", isOn: $hasExpiration)
                                            .font(.subheadline.weight(.medium))
                                            .accessibilityIdentifier("productCard.expirationToggle")
                                        if hasExpiration {
                                            DatePicker("Годен до", selection: $expirationDate, displayedComponents: .date)
                                        }
                                    }

                                    Divider()

                                    VStack(alignment: .leading, spacing: 10) {
                                        HStack(alignment: .firstTextBaseline) {
                                            Text("Цена за \(priceUnitLabel)")
                                                .font(.subheadline.weight(.medium))
                                                .foregroundStyle(.secondary)
                                            Spacer()
                                            if !priceSummary.isEmpty, let avgPrice = priceSummary.averagePricePerBaseUnit {
                                                Text("Средняя: \(StorePriceEngine.formatStandardPrice(avgPrice, baseUnit: product.baseUnit))")
                                                    .font(.caption.weight(.semibold))
                                                    .foregroundStyle(.secondary)
                                                    .accessibilityIdentifier("productCard.avgStorePriceLabel")
                                            }
                                        }

                                        if !stores.isEmpty {
                                            Picker("Магазин", selection: $selectedPriceStoreID) {
                                                Text("Не указывать").tag(UUID?.none)
                                                ForEach(stores.filter(\.isActive)) { store in
                                                    Text(store.name).tag(UUID?.some(store.id))
                                                }
                                            }
                                            .font(.subheadline)
                                            .tint(.primary)
                                            .accessibilityIdentifier("productCard.priceStorePicker")
                                            .onChange(of: selectedPriceStoreID) { _, newStoreID in
                                                refreshPriceFieldForSelectedStore(storeID: newStoreID, variantID: selectedVariantID)
                                            }
                                        }

                                        HStack {
                                            TextField(
                                                priceSummary.averagePricePerBaseUnit.map {
                                                    "~\(StorePriceEngine.formatStandardValue($0, baseUnit: product.baseUnit))"
                                                } ?? "Не указана",
                                                text: $standardUnitPriceText
                                            )
                                            .keyboardType(.decimalPad)
                                            .font(.title3.weight(.medium).monospacedDigit())
                                            .focused($focusedField, equals: .price)
                                            .accessibilityIdentifier("productCard.priceField")
                                            Text(CoolinarCurrency.currentSymbol)
                                                .font(.subheadline.weight(.semibold))
                                                .foregroundStyle(.secondary)
                                        }
                                        .contentShape(Rectangle())
                                        .onTapGesture {
                                            focusedField = .price
                                        }

                                        if !priceSummary.isEmpty {
                                            Divider()

                                            if let selectedVariant {
                                                Text("Вариант: \(selectedVariant.displayTitle)")
                                                    .font(.caption)
                                                    .foregroundStyle(.tertiary)
                                            } else if priceSummary.isAggregatedFromVariants {
                                                Text("По всем разновидностям")
                                                    .font(.caption)
                                                    .foregroundStyle(.tertiary)
                                            }

                                            DisclosureGroup(isExpanded: $isStorePricesExpanded) {
                                                VStack(spacing: 8) {
                                                    ForEach(priceSummary.entries) { entry in
                                                        Button {
                                                            selectedPriceStoreID = entry.store.id
                                                            standardUnitPriceText = StorePriceEngine.formatStandardValue(
                                                                entry.pricePerBaseUnit,
                                                                baseUnit: product.baseUnit
                                                            )
                                                        } label: {
                                                            HStack(spacing: 8) {
                                                                VStack(alignment: .leading, spacing: 2) {
                                                                    HStack(spacing: 6) {
                                                                        Text(entry.store.name)
                                                                            .font(.subheadline.weight(entry.isCheapest ? .semibold : .regular))
                                                                            .foregroundStyle(.primary)
                                                                        if entry.isPreferred {
                                                                            CoolinarIconView(icon: .store, size: CoolinarIconSize.micro)
                                                                                .foregroundStyle(.secondary)
                                                                        }
                                                                    }
                                                                    if entry.isHouseholdPrice {
                                                                        Text("Из ваших чеков")
                                                                            .font(.caption2)
                                                                            .foregroundStyle(.secondary)
                                                                    }
                                                                }

                                                                Spacer()

                                                                if entry.isCheapest {
                                                                    Text("Выгоднее")
                                                                        .font(.caption2.weight(.semibold))
                                                                        .padding(.horizontal, 8)
                                                                        .padding(.vertical, 3)
                                                                        .background(CoolinarTheme.positive.opacity(0.14), in: Capsule())
                                                                        .foregroundStyle(CoolinarTheme.positive)
                                                                        .accessibilityIdentifier("productCard.cheapestStoreBadge")
                                                                }

                                                                Text(StorePriceEngine.formatStandardPrice(entry.pricePerBaseUnit, baseUnit: product.baseUnit))
                                                                    .font(.subheadline.weight(entry.isCheapest ? .bold : .medium))
                                                                    .foregroundStyle(entry.isCheapest ? CoolinarTheme.positive : .primary)
                                                                    .monospacedDigit()
                                                            }
                                                            .padding(.horizontal, 10)
                                                            .padding(.vertical, 8)
                                                            .background(
                                                                entry.isCheapest
                                                                    ? CoolinarTheme.positive.opacity(0.08)
                                                                    : Color(uiColor: .tertiarySystemFill).opacity(0.55),
                                                                in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                                                            )
                                                        }
                                                        .buttonStyle(.plain)
                                                        .accessibilityIdentifier("productCard.storeRow.\(entry.store.slug)")
                                                    }
                                                }
                                                .padding(.top, 8)
                                            } label: {
                                                Text("Сравнение по магазинам (\(priceSummary.entries.count))")
                                                    .font(.caption.weight(.semibold))
                                                    .foregroundStyle(.primary)
                                            }
                                            .tint(CoolinarTheme.accent)
                                            .accessibilityIdentifier("productCard.storePricesDisclosure")
                                        }
                                    }
                                    .id(FocusField.price)
                                }
                                .coolinarCardStyle()

                                if effectiveProductForNutrition.hasNutrition {
                                    NutritionSummaryCard(
                                        title: product.baseUnit == .milliliter ? "КБЖУ на 100 мл" : "КБЖУ на 100 г",
                                        macros: NutritionMacros(
                                            calories: effectiveProductForNutrition.caloriesPer100 ?? 0,
                                            protein: effectiveProductForNutrition.proteinPer100 ?? 0,
                                            fat: effectiveProductForNutrition.fatPer100 ?? 0,
                                            carbs: effectiveProductForNutrition.carbsPer100 ?? 0
                                        ),
                                        footerNote: product.baseUnit == .piece
                                            ? product.gramsPerPiece.map { "Средний вес 1 шт ≈ \(Int($0.rounded())) г" }
                                            : selectedVariant.map { "Вариант: \($0.displayTitle)" },
                                        compact: true
                                    )
                                }
                            }
                            .padding(.horizontal, 16)
                            .padding(.bottom, 28)
                            .background(
                                CoolinarTheme.warmBackground,
                                in: UnevenRoundedRectangle(
                                    topLeadingRadius: cardCorner,
                                    bottomLeadingRadius: cardCorner,
                                    bottomTrailingRadius: cardCorner,
                                    topTrailingRadius: cardCorner,
                                    style: .continuous
                                )
                            )
                            .shadow(
                                color: .black.opacity(Double((1 - progress) * (colorScheme == .dark ? 0.35 : 0.10))),
                                radius: lerp(22, 0, progress),
                                x: 0,
                                y: lerp(8, 0, progress)
                            )
                            .padding(.horizontal, cardMargin)
                            .padding(.bottom, lerp(12, 0, progress))
                            .onGeometryChange(for: CGFloat.self) { proxy in
                                proxy.size.height
                            } action: { newHeight in
                                onContentHeightChange?(newHeight)
                            }
                        }
                    }
                    .scrollIndicators(.hidden)
                    .scrollDismissesKeyboard(.interactively)
                    .onScrollGeometryChange(for: CGFloat.self) { geometry in
                        geometry.contentOffset.y + geometry.contentInsets.top
                    } action: { _, newOffset in
                        scrollOffset = newOffset
                    }
                    .onChange(of: focusedField) { _, newField in
                        guard let newField else { return }
                        Task {
                            try? await Task.sleep(for: .milliseconds(180))
                            withAnimation(.easeOut(duration: 0.25)) {
                                scrollProxy.scrollTo(newField, anchor: .center)
                            }
                        }
                    }
                }

                // 3. Плавающая Hero-иконка (уменьшается и переезжает в шапку карточки, после чего скрывается)
                if !isIconDocked {
                    ProductIconView(
                        iconName: product.iconName,
                        category: product.category,
                        size: currentIconSize
                    )
                    .shadow(
                        color: .black.opacity(Double(lerp(colorScheme == .dark ? 0.40 : 0.16, 0.04, progress))),
                        radius: lerp(20, 4, progress),
                        x: 0,
                        y: lerp(10, 2, progress)
                    )
                    .position(x: currentIconX, y: currentIconY)
                    .allowsHitTesting(false)
                }

                // 4. Плавающий топ-бар (Закрыть / Назад и Удалить), переходящий в непрозрачный фон при скролле
                VStack(spacing: 0) {
                    Color.clear
                        .frame(height: safeTop)
                    HStack {
                        Button {
                            if let onClose {
                                onClose()
                            } else {
                                dismiss()
                            }
                        } label: {
                            CoolinarIconView(icon: closeIcon, size: CoolinarIconSize.control)
                                .foregroundStyle(.primary)
                                .frame(width: 38, height: 38)
                                .background(
                                    (colorScheme == .dark ? Color.white.opacity(0.14) : Color.white.opacity(0.76))
                                        .opacity(Double(max(0, 1 - progress * 1.15))),
                                    in: Circle()
                                )
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(closeIcon == .back ? "Назад" : "Закрыть")
                        .accessibilityIdentifier("productCard.closeButton")

                        Spacer()

                        if showDeleteButton, onDelete != nil {
                            Button(role: .destructive) {
                                isShowingDeleteAlert = true
                            } label: {
                                CoolinarIconView(icon: .trash, size: CoolinarIconSize.control)
                                    .foregroundStyle(CoolinarTheme.destructive)
                                    .frame(width: 38, height: 38)
                                    .background(
                                        (colorScheme == .dark ? Color.white.opacity(0.14) : Color.white.opacity(0.76))
                                            .opacity(Double(max(0, 1 - progress * 1.15))),
                                        in: Circle()
                                    )
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Убрать из запасов")
                            .accessibilityIdentifier("productCard.deleteButton")
                        }
                    }
                    .padding(.horizontal, 16)
                    .frame(height: 52)
                }
                .background(CoolinarTheme.warmBackground.opacity(navOpaqueOpacity))
            }
            .coordinateSpace(name: "productCardSpace")
            .ignoresSafeArea(edges: .top)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                VStack(spacing: 0) {
                    Divider()
                        .opacity(Double(progress))
                    HStack(spacing: 10) {
                        Button {
                            let pricePerStandard = Double(standardUnitPriceText.replacingOccurrences(of: ",", with: "."))
                            let pricePerBase: Double? = pricePerStandard.map { val in
                                product.baseUnit == .piece ? val : val / 1000.0
                            }
                            Task {
                                await onSave(
                                    selectedVariantID,
                                    quantityValue,
                                    selectedUnit,
                                    pricePerBase,
                                    selectedPriceStoreID,
                                    hasExpiration ? expirationDate : nil
                                )
                            }
                        } label: {
                            Text(primaryButtonTitle)
                                .font(.body.weight(.semibold))
                                .foregroundStyle(CoolinarTheme.accentForeground)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 14)
                                .background(CoolinarTheme.accent, in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier("productCard.saveButton")

                        if focusedField != nil {
                            Button("Готово") {
                                focusedField = nil
                                CoolinarKeyboard.dismiss()
                            }
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 14)
                            .background(CoolinarTheme.neutralSoft, in: Capsule())
                            .transition(.move(edge: .trailing).combined(with: .opacity))
                            .accessibilityIdentifier("productCard.keyboardDoneButton")
                        }
                    }
                    .animation(.snappy(duration: 0.2), value: focusedField != nil)
                    .padding(.horizontal, 16)
                    .padding(.top, 10)
                    .padding(.bottom, 10)
                }
                .background(CoolinarTheme.warmBackground)
            }
        }
        .alert("Убрать «\(product.name)»?", isPresented: $isShowingDeleteAlert) {
            Button("Убрать", role: .destructive) {
                Task { await onDelete?() }
            }
            if let onMarkSpoiled {
                Button("Испортилось / выброшено", role: .destructive) {
                    Task { await onMarkSpoiled() }
                }
            }
            Button("Отмена", role: .cancel) {}
        } message: {
            Text("Если продукт испортился, его стоимость попадёт в потери бюджета.")
        }
        .onChange(of: product.id) { _, _ in
            syncStateFromInputs()
        }
        .onChange(of: selectedVariantID) { _, newVariantID in
            refreshPriceFieldForSelectedStore(storeID: selectedPriceStoreID, variantID: newVariantID)
        }
        .alert(
            "Удалить вариант «\(variantPendingDelete?.name ?? "")»?",
            isPresented: Binding(
                get: { variantPendingDelete != nil },
                set: { if !$0 { variantPendingDelete = nil } }
            )
        ) {
            Button("Удалить", role: .destructive) {
                guard let target = variantPendingDelete else { return }
                variantPendingDelete = nil
                Task {
                    await onDeleteVariant?(target)
                    if selectedVariantID == target.id {
                        selectedVariantID = nil
                    }
                }
            }
            Button("Отмена", role: .cancel) {
                variantPendingDelete = nil
            }
        } message: {
            Text("Пользовательская разновидность будет удалена из списка.")
        }
        .sheet(isPresented: $isShowingCreateVariantSheet) {
            if let onCreateVariant {
                CreateProductVariantSheet(productName: product.name, baseUnit: product.baseUnit) { name, brand, kcal, p, f, c in
                    if let created = await onCreateVariant(name, brand, kcal, p, f, c) {
                        selectedVariantID = created.id
                    }
                }
            }
        }
    }

    private func variantChip(title: String, isSelected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.caption.weight(isSelected ? .semibold : .regular))
                .padding(.horizontal, 11)
                .padding(.vertical, 6)
                .background(
                    isSelected ? CoolinarTheme.accent : CoolinarTheme.neutralSoft,
                    in: Capsule()
                )
                .foregroundStyle(isSelected ? CoolinarTheme.accentForeground : .primary)
        }
        .buttonStyle(.plain)
    }
}

private struct CreateProductVariantSheet: View {
    private enum Field: Hashable {
        case name, brand, calories, protein, fat, carbs
    }

    @Environment(\.dismiss) private var dismiss

    let productName: String
    let baseUnit: BaseUnit
    let onCreate: (String, String?, Double?, Double?, Double?, Double?) async -> Void

    @State private var name = ""
    @State private var brand = ""
    @State private var caloriesText = ""
    @State private var proteinText = ""
    @State private var fatText = ""
    @State private var carbsText = ""
    @FocusState private var focusedField: Field?

    var body: some View {
        NavigationStack {
            Form {
                Section("Вариант для «\(productName)»") {
                    TextField("Название (например: 2.5% или Безлактозное)", text: $name)
                        .focused($focusedField, equals: .name)
                    TextField("Марка (необязательно)", text: $brand)
                        .focused($focusedField, equals: .brand)
                }

                Section("КБЖУ на 100 \(baseUnit == .milliliter ? "мл" : "г") (необязательно)") {
                    macroRow(title: "Калории", placeholder: "ккал", text: $caloriesText, field: .calories)
                    macroRow(title: "Белки", placeholder: "г", text: $proteinText, field: .protein, labelColor: CoolinarTheme.macroProtein)
                    macroRow(title: "Жиры", placeholder: "г", text: $fatText, field: .fat, labelColor: CoolinarTheme.macroFat)
                    macroRow(title: "Углеводы", placeholder: "г", text: $carbsText, field: .carbs, labelColor: CoolinarTheme.macroCarbs)
                }
            }
            .navigationTitle("Новый вариант")
            .navigationBarTitleDisplayMode(.inline)
            .coolinarKeyboardDismissable()
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Создать") {
                        Task {
                            await onCreate(
                                name,
                                brand,
                                Self.parseOptionalDouble(caloriesText),
                                Self.parseOptionalDouble(proteinText),
                                Self.parseOptionalDouble(fatText),
                                Self.parseOptionalDouble(carbsText)
                            )
                            dismiss()
                        }
                    }
                    .fontWeight(.semibold)
                    .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func macroRow(title: String, placeholder: String, text: Binding<String>, field: Field, labelColor: Color = .primary) -> some View {
        HStack {
            Text(title)
                .foregroundStyle(labelColor)
            TextField(placeholder, text: text)
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .focused($focusedField, equals: field)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .contentShape(Rectangle())
        .onTapGesture {
            focusedField = field
        }
    }

    private static func parseOptionalDouble(_ raw: String) -> Double? {
        let normalized = raw.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: ",", with: ".")
        guard !normalized.isEmpty, let value = Double(normalized), value >= 0 else { return nil }
        return value
    }
}
