import SwiftUI
import UIKit

/// Офлайн-генератор аккуратных A4 PDF-документов для рецептов и списка покупок
/// (включает векторные иконки продуктов из `Assets.xcassets`).
enum SharePDFRenderer {
    private static let pageWidth: CGFloat = 595.2
    private static let pageHeight: CGFloat = 841.8
    private static let margin: CGFloat = 36
    private static let footerHeight: CGFloat = 28

    private static var contentWidth: CGFloat { pageWidth - margin * 2 }
    private static var maxContentY: CGFloat { pageHeight - margin - footerHeight }

    // MARK: - PDF Рецепт (в стиле экрана просмотра рецепта)

    private static let recipeHorizontalMargin: CGFloat = 32
    private static let recipeTopMargin: CGFloat = 28
    private static let recipeFooterHeight: CGFloat = 24
    private static let recipeBottomMargin: CGFloat = 20
    private static let recipeSectionSpacing: CGFloat = 14
    private static let recipeContentWidth: CGFloat = pageWidth - recipeHorizontalMargin * 2
    private static let recipeMaxContentY: CGFloat = pageHeight - recipeBottomMargin - recipeFooterHeight
    private static let recipeUsablePageHeight: CGFloat = recipeMaxContentY - recipeTopMargin

    @MainActor
    static func renderRecipePDF(
        recipe: Recipe,
        servings: Int,
        productsByID: [UUID: Product],
        variantsByID: [UUID: ProductVariant] = [:],
        nutrition: RecipeNutritionEstimate = .empty
    ) -> URL? {
        let effectiveServings = max(1, servings)
        let scale = Double(effectiveServings) / Double(max(1, recipe.baseServings))
        let lightTraits = UITraitCollection(userInterfaceStyle: .light)

        var pdfData: Data?
        lightTraits.performAsCurrent {
            var pages: [[(y: CGFloat, block: SwiftUIPDFBlock)]] = [[]]
            var currentY: CGFloat = recipeTopMargin

            func startNewPage() {
                if let last = pages.last, !last.isEmpty {
                    pages.append([])
                }
                currentY = recipeTopMargin
            }

            func remainingHeight() -> CGFloat {
                max(0, recipeMaxContentY - currentY)
            }

            func placeBlock(_ block: SwiftUIPDFBlock) {
                guard block.height > 0 else { return }
                let hasItems = !(pages.last?.isEmpty ?? true)
                let spacing = hasItems ? recipeSectionSpacing : 0
                if hasItems && currentY + spacing + block.height > recipeMaxContentY {
                    startNewPage()
                    pages[pages.count - 1].append((y: currentY, block: block))
                    currentY += block.height
                } else {
                    let y = currentY + spacing
                    pages[pages.count - 1].append((y: y, block: block))
                    currentY = y + block.height
                }
            }

            func placeChunkableCard<Item>(
                items: [Item],
                makeBlock: (_ slice: [Item], _ isContinuation: Bool) -> SwiftUIPDFBlock
            ) {
                guard !items.isEmpty else { return }

                let fullBlock = makeBlock(items, false)
                let hasItemsOnPage = !(pages.last?.isEmpty ?? true)
                let spacingIfSamePage = hasItemsOnPage ? recipeSectionSpacing : 0
                let availNow = max(0, remainingHeight() - spacingIfSamePage)

                // 1. Помещается целиком на текущую страницу
                if fullBlock.height <= availNow {
                    placeBlock(fullBlock)
                    return
                }

                // 2. Помещается целиком на чистой странице, и на текущей осталось мало места
                if hasItemsOnPage && fullBlock.height <= recipeUsablePageHeight && availNow < 180 {
                    startNewPage()
                    placeBlock(fullBlock)
                    return
                }

                // 3. Нарезаем элементы на чанки под доступную высоту каждой страницы
                var index = 0
                var isContinuation = false

                while index < items.count {
                    let hasOnCurrent = !(pages.last?.isEmpty ?? true)
                    let gap = hasOnCurrent ? recipeSectionSpacing : 0
                    var available = max(0, remainingHeight() - gap)

                    // Если даже заголовок + первый элемент не помещаются на остаток страницы — переносим
                    let minBlock = makeBlock([items[index]], isContinuation)
                    if hasOnCurrent && minBlock.height > available {
                        startNewPage()
                        available = recipeUsablePageHeight
                    }

                    // Подбираем максимальный префикс, который гарантированно влезает в available
                    var end = index + 1
                    var bestBlock = minBlock

                    while end < items.count {
                        let candidateSlice = Array(items[index...end])
                        let candidateBlock = makeBlock(candidateSlice, isContinuation)
                        if candidateBlock.height <= available {
                            bestBlock = candidateBlock
                            end += 1
                        } else {
                            break
                        }
                    }

                    // Дополнительная страховка от переполнения на пару пунктов
                    while end - index > 1 && bestBlock.height > available {
                        end -= 1
                        bestBlock = makeBlock(Array(items[index..<end]), isContinuation)
                    }

                    placeBlock(bestBlock)
                    index = end
                    isContinuation = true
                }
            }

            // 1. Заголовок
            let titleBlock = makeRecipeBlock(
                Text(recipe.title.isEmpty ? "Рецепт" : recipe.title)
                    .font(.largeTitle.bold())
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
            )
            placeBlock(titleBlock)

            // 2. Обложка
            if let path = recipe.imagePath, let cover = RecipeImageStorage.loadImage(at: path) {
                let coverBlock = makeRecipeBlock(
                    Image(uiImage: cover)
                        .resizable()
                        .scaledToFill()
                        .frame(width: recipeContentWidth, height: 220)
                        .clipped()
                        .clipShape(RoundedRectangle(cornerRadius: CoolinarTheme.cornerMedium, style: .continuous))
                )
                placeBlock(coverBlock)
            }

            // 3. Описание
            let desc = recipe.descriptionText.trimmingCharacters(in: .whitespacesAndNewlines)
            if !desc.isEmpty {
                let descBlock = makeRecipeBlock(
                    Text(desc)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.leading)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .coolinarCardStyle()
                )
                placeBlock(descBlock)
            }

            // 4. Bento 2×2
            let bentoBlock = makeRecipeBlock(
                RecipePDFBentoGrid(recipe: recipe, servings: effectiveServings)
            )
            placeBlock(bentoBlock)

            // 5. Сложность
            let difficultyBlock = makeRecipeBlock(
                RecipeDifficultyCard(difficulty: recipe.difficulty)
            )
            placeBlock(difficultyBlock)

            // 6. КБЖУ на 1 порцию
            if nutrition.hasData {
                let nutritionBlock = makeRecipeBlock(
                    NutritionSummaryCard(
                        title: "КБЖУ на 1 порцию",
                        subtitle: effectiveServings > 1
                            ? "Всего на \(effectiveServings) порц.: \(NutritionFormatter.kcal(nutrition.total.calories)) ккал"
                            : "По сырым ингредиентам",
                        macros: nutrition.perServing,
                        footerNote: nutrition.hasMissingNutrition
                            ? "Учтено \(nutrition.coveredIngredientsCount) из \(nutrition.totalExactIngredientsCount) ингредиентов (у остальных не задано КБЖУ или вес 1 шт)"
                            : nil
                    )
                )
                placeBlock(nutritionBlock)
            }

            // 7. Ингредиенты
            let ingredientRows = buildRecipeIngredientRows(
                recipe: recipe,
                scale: scale,
                productsByID: productsByID,
                variantsByID: variantsByID
            )
            if !ingredientRows.isEmpty {
                placeChunkableCard(items: ingredientRows) { slice, isContinuation in
                    makeRecipeBlock(
                        RecipePDFIngredientsCard(
                            title: isContinuation ? "Ингредиенты · продолжение" : "Ингредиенты",
                            rows: slice
                        )
                    )
                }
            }

            // 8. Приготовление
            let stepEntries = buildRecipeStepEntries(from: recipe.steps)
            if !stepEntries.isEmpty {
                placeChunkableCard(items: stepEntries) { slice, isContinuation in
                    makeRecipeBlock(
                        RecipePDFStepsCard(
                            title: isContinuation ? "Приготовление · продолжение" : "Приготовление",
                            entries: slice
                        )
                    )
                }
            }

            // Удаляем возможную пустую завершающую страницу
            pages.removeAll(where: { $0.isEmpty })
            if pages.isEmpty {
                pages = [[]]
            }

            // Нативный CGContext (bottom-left координаты, совпадают с ImageRenderer)
            var mediaBox = CGRect(x: 0, y: 0, width: pageWidth, height: pageHeight)
            let mutableData = NSMutableData()
            guard let consumer = CGDataConsumer(data: mutableData as CFMutableData),
                  let pdf = CGContext(consumer: consumer, mediaBox: &mediaBox, nil) else {
                return
            }

            let bgColor = UIColor.systemGroupedBackground.resolvedColor(with: lightTraits).cgColor
            let totalPages = pages.count

            for (pageIndex, pageBlocks) in pages.enumerated() {
                pdf.beginPDFPage(nil)
                pdf.setFillColor(bgColor)
                pdf.fill(mediaBox)

                for placed in pageBlocks {
                    let bottomY = pageHeight - placed.y - placed.block.height
                    pdf.saveGState()
                    pdf.translateBy(x: recipeHorizontalMargin, y: bottomY)
                    placed.block.draw(pdf)
                    pdf.restoreGState()
                }

                let footerBlock = makeRecipeBlock(
                    RecipePDFFooterView(page: pageIndex + 1, totalPages: totalPages)
                )
                pdf.saveGState()
                pdf.translateBy(x: recipeHorizontalMargin, y: recipeBottomMargin - 2)
                footerBlock.draw(pdf)
                pdf.restoreGState()

                pdf.endPDFPage()
            }

            pdf.closePDF()
            pdfData = mutableData as Data
        }

        guard let data = pdfData else { return nil }
        let filename = sanitizeFilename(recipe.title.isEmpty ? "Рецепт" : recipe.title) + ".pdf"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(filename)
        do {
            try data.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }

    @MainActor
    private static func makeRecipeBlock<V: View>(_ content: V) -> SwiftUIPDFBlock {
        SwiftUIPDFBlock(width: recipeContentWidth) {
            content
                .environment(\.colorScheme, .light)
                .frame(width: recipeContentWidth, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private static func buildRecipeIngredientRows(
        recipe: Recipe,
        scale: Double,
        productsByID: [UUID: Product],
        variantsByID: [UUID: ProductVariant]
    ) -> [RecipePDFIngredientRowData] {
        let sorted = recipe.sortedIngredientsByCategory(productsByID: productsByID)
        return sorted.map { ing in
            if let product = productsByID[ing.productID] {
                let variant = ing.variantID.flatMap { variantsByID[$0] }
                let displayName = variant.map { "\(product.name) · \($0.name)" } ?? product.name
                let scaledQty = ing.quantity * scale
                let hasExact = UnitConverter.toBaseUnit(
                    quantity: scaledQty,
                    from: ing.unit,
                    expectedBaseUnit: product.baseUnit,
                    gramsPerPiece: product.gramsPerPiece,
                    gramsPerPackage: product.gramsPerPackage
                ) != nil
                return RecipePDFIngredientRowData(
                    id: ing.id,
                    name: displayName,
                    isOptional: ing.isOptional,
                    quantityText: UnitConverter.formatIngredientQuantity(
                        quantity: scaledQty,
                        unit: ing.unit,
                        baseUnit: product.baseUnit,
                        gramsPerPiece: product.gramsPerPiece,
                        gramsPerPackage: product.gramsPerPackage
                    ),
                    isExactQuantity: hasExact,
                    iconName: product.iconName,
                    category: product.category
                )
            }

            let fallback = ShareFormatter.ingredientDisplayText(
                ingredient: ing,
                scale: scale,
                productsByID: productsByID,
                variantsByID: variantsByID
            )
            return RecipePDFIngredientRowData(
                id: ing.id,
                name: fallback.name,
                isOptional: false,
                quantityText: fallback.quantityText,
                isExactQuantity: ing.unit.isExact,
                iconName: nil,
                category: .other
            )
        }
    }

    private static func buildRecipeStepEntries(from steps: [RecipeStep]) -> [RecipePDFStepEntry] {
        let sorted = steps.sorted { $0.order < $1.order }
        var result: [RecipePDFStepEntry] = []
        var counter = 0

        for step in sorted {
            switch step.kind {
            case .image:
                if let image = RecipeImageStorage.loadImage(at: step.imagePath) {
                    result.append(.image(id: step.id, image: image))
                }
            case .timer:
                if let sec = step.timerSeconds, sec > 0 {
                    result.append(.timer(id: step.id, seconds: sec))
                }
            case .text:
                let text = step.text.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !text.isEmpty else { continue }
                counter += 1
                let validTimer = step.timerSeconds.flatMap { $0 > 0 ? $0 : nil }
                result.append(.text(id: step.id, number: counter, text: text, timerSeconds: validTimer))
            }
        }
        return result
    }

    // MARK: - PDF Список покупок (с иконками)

    static func renderShoppingListPDF(
        payload: ShoppingSharePayload,
        includePrices: Bool,
        currencySymbol: String = CoolinarCurrency.currentSymbol
    ) -> URL? {
        let olive = UIColor(red: 0.078, green: 0.078, blue: 0.078, alpha: 1) // #141414
        let teal = UIColor(red: 0.173, green: 0.545, blue: 0.341, alpha: 1)  // #2C8B57 (positive)
        let bounds = CGRect(x: 0, y: 0, width: pageWidth, height: pageHeight)
        let renderer = UIGraphicsPDFRenderer(bounds: bounds)

        let data = renderer.pdfData { ctx in
            var pageNumber = 0
            var y: CGFloat = margin

            func startNewPage() {
                pageNumber += 1
                ctx.beginPage()
                let cg = ctx.cgContext
                cg.setFillColor(olive.cgColor)
                cg.fill(CGRect(x: 0, y: 0, width: pageWidth, height: 6))
                y = margin
                drawFooter(pageNumber: pageNumber, in: cg)
            }

            func ensureSpace(_ needed: CGFloat) {
                if y + needed > maxContentY {
                    startNewPage()
                }
            }

            startNewPage()

            // Заголовок
            let dateStr = Date().formatted(
                .dateTime.day().month(.wide).year().locale(Locale(identifier: "ru_RU"))
            )
            _ = drawText(
                "COOLINAR · \(dateStr.uppercased())",
                font: .systemFont(ofSize: 10, weight: .bold),
                color: olive,
                rect: CGRect(x: margin, y: y, width: contentWidth, height: 15),
                kern: 0.7
            )
            y += 18

            let hasTotal = includePrices && (payload.totalEstimatedCost ?? 0) > 0
            _ = drawText(
                "Список покупок",
                font: .systemFont(ofSize: 26, weight: .bold),
                color: UIColor(white: 0.1, alpha: 1),
                rect: CGRect(x: margin, y: y, width: contentWidth - (hasTotal ? 150 : 0), height: 34)
            )
            if hasTotal, let total = payload.totalEstimatedCost {
                _ = drawText(
                    "~\(StorePriceEngine.formatAmount(total, currencySymbol: currencySymbol))",
                    font: .systemFont(ofSize: 20, weight: .bold),
                    color: teal,
                    rect: CGRect(x: margin + contentWidth - 150, y: y + 4, width: 150, height: 28),
                    alignment: .right
                )
            }
            y += 38

            // Бейджи магазина и количества позиций
            var headerPills: [String] = ["Позиций: \(payload.itemCount)"]
            if let store = payload.storeName, !store.isEmpty {
                headerPills.insert(store, at: 0)
            }
            headerPills.append(includePrices ? "С ориентировочными ценами" : "Без цен")
            y += drawPillRow(headerPills, y: y, accent: olive, cg: ctx.cgContext) + 18

            // Группы категорий
            for group in payload.groups {
                ensureSpace(56)
                y += drawSectionTitle(group.category.localizedTitle, color: olive, y: y, cg: ctx.cgContext) + 6

                for (idx, item) in group.items.enumerated() {
                    let rowH: CGFloat = 32
                    ensureSpace(rowH + 3)

                    if idx % 2 == 0 {
                        let bg = UIBezierPath(
                            roundedRect: CGRect(x: margin, y: y, width: contentWidth, height: rowH),
                            cornerRadius: 6
                        )
                        UIColor(white: 0.965, alpha: 1).setFill()
                        bg.fill()
                    }

                    // Квадратик-чекбокс для отметок
                    let cbRect = CGRect(x: margin + 8, y: y + 9, width: 14, height: 14)
                    let cbPath = UIBezierPath(roundedRect: cbRect, cornerRadius: 3.5)
                    UIColor.white.setFill()
                    cbPath.fill()
                    UIColor(white: 0.65, alpha: 1).setStroke()
                    cbPath.lineWidth = 1.2
                    cbPath.stroke()

                    // Векторная иконка продукта
                    let iconRect = CGRect(x: margin + 30, y: y + 5, width: 22, height: 22)
                    if let icon = ProductIconView.uiImage(iconName: item.iconName, category: item.category) {
                        drawAspectFitImage(icon, in: iconRect)
                    }

                    // Количество и цена справа
                    let rightWidth: CGFloat = includePrices ? 160 : 95
                    let titleX = margin + 60
                    let titleW = contentWidth - 68 - rightWidth

                    _ = drawText(
                        item.title,
                        font: .systemFont(ofSize: 12.2, weight: .medium),
                        color: UIColor(white: 0.12, alpha: 1),
                        rect: CGRect(x: titleX, y: y + 8, width: titleW, height: 18),
                        singleLine: true
                    )

                    var rightTextParts: [String] = []
                    if let qty = item.quantityText, !qty.isEmpty {
                        rightTextParts.append(qty)
                    }
                    if includePrices, let cost = item.estimatedCost, cost > 0 {
                        rightTextParts.append("~\(StorePriceEngine.formatAmount(cost, currencySymbol: currencySymbol))")
                    }
                    let rightText = rightTextParts.joined(separator: "  ·  ")
                    if !rightText.isEmpty {
                        _ = drawText(
                            rightText,
                            font: .systemFont(ofSize: 11.2, weight: .semibold),
                            color: includePrices ? teal : UIColor(white: 0.35, alpha: 1),
                            rect: CGRect(x: margin + contentWidth - rightWidth - 8, y: y + 9, width: rightWidth, height: 16),
                            alignment: .right,
                            singleLine: true
                        )
                    }

                    y += rowH + 2
                }
                y += 12
            }

            // Проверить дома (по вкусу)
            if !payload.tasteReminders.isEmpty {
                ensureSpace(54)
                y += drawSectionTitle("Проверить дома (по вкусу)", color: UIColor(CoolinarTheme.warning), y: y, cg: ctx.cgContext) + 8

                var rx: CGFloat = margin
                let chipH: CGFloat = 24
                for reminder in payload.tasteReminders {
                    let textW = ceil((reminder.name as NSString).size(withAttributes: [.font: UIFont.systemFont(ofSize: 11, weight: .medium)]).width)
                    let chipW = textW + 34
                    if rx + chipW > pageWidth - margin {
                        rx = margin
                        y += chipH + 6
                        ensureSpace(chipH + 8)
                    }
                    let chipRect = CGRect(x: rx, y: y, width: chipW, height: chipH)
                    let chipPath = UIBezierPath(roundedRect: chipRect, cornerRadius: chipH / 2)
                    UIColor(CoolinarTheme.warning).withAlphaComponent(0.14).setFill()
                    chipPath.fill()

                    if let icon = ProductIconView.uiImage(iconName: reminder.iconName, category: reminder.category) {
                        drawAspectFitImage(icon, in: CGRect(x: rx + 6, y: y + 4, width: 16, height: 16))
                    }
                    _ = drawText(
                        reminder.name,
                        font: .systemFont(ofSize: 11, weight: .medium),
                        color: UIColor(white: 0.2, alpha: 1),
                        rect: CGRect(x: rx + 26, y: y + 5, width: textW + 2, height: 15),
                        singleLine: true
                    )
                    rx += chipW + 6
                }
                y += chipH + 8
            }
        }

        let url = FileManager.default.temporaryDirectory.appendingPathComponent("Список покупок.pdf")
        do {
            try data.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }

    // MARK: - Вспомогательные функции отрисовки

    private static func drawFooter(pageNumber: Int, in cg: CGContext) {
        let footerY = pageHeight - margin - 14
        cg.setStrokeColor(UIColor(white: 0.88, alpha: 1).cgColor)
        cg.setLineWidth(0.5)
        cg.move(to: CGPoint(x: margin, y: footerY - 6))
        cg.addLine(to: CGPoint(x: pageWidth - margin, y: footerY - 6))
        cg.strokePath()

        _ = drawText(
            "Coolinar · стр. \(pageNumber)",
            font: .systemFont(ofSize: 9.5, weight: .regular),
            color: UIColor(white: 0.55, alpha: 1),
            rect: CGRect(x: margin, y: footerY, width: contentWidth, height: 14),
            alignment: .center
        )
    }

    private static func drawSectionTitle(_ title: String, color: UIColor, y: CGFloat, cg: CGContext) -> CGFloat {
        _ = drawText(
            title,
            font: .systemFont(ofSize: 15, weight: .bold),
            color: color,
            rect: CGRect(x: margin, y: y, width: contentWidth, height: 22)
        )
        cg.setStrokeColor(color.withAlphaComponent(0.28).cgColor)
        cg.setLineWidth(1.2)
        cg.move(to: CGPoint(x: margin, y: y + 22))
        cg.addLine(to: CGPoint(x: pageWidth - margin, y: y + 22))
        cg.strokePath()
        return 26
    }

    private static func drawPillRow(_ pills: [String], y: CGFloat, accent: UIColor, cg: CGContext) -> CGFloat {
        var x = margin
        var rowY = y
        let pillH: CGFloat = 22
        let font = UIFont.systemFont(ofSize: 10.5, weight: .semibold)
        for pill in pills {
            let textW = ceil((pill as NSString).size(withAttributes: [.font: font]).width)
            let pillW = textW + 18
            if x + pillW > pageWidth - margin {
                x = margin
                rowY += pillH + 6
            }
            let rect = CGRect(x: x, y: rowY, width: pillW, height: pillH)
            let path = UIBezierPath(roundedRect: rect, cornerRadius: pillH / 2)
            accent.withAlphaComponent(0.11).setFill()
            path.fill()
            _ = drawText(
                pill,
                font: font,
                color: accent,
                rect: CGRect(x: x + 9, y: rowY + 4, width: textW + 2, height: 15),
                singleLine: true
            )
            x += pillW + 6
        }
        return (rowY - y) + pillH
    }

    private static func drawAspectFitImage(_ image: UIImage, in rect: CGRect) {
        let imgSize = image.size
        guard imgSize.width > 0, imgSize.height > 0 else { return }
        let scale = min(rect.width / imgSize.width, rect.height / imgSize.height)
        let drawW = imgSize.width * scale
        let drawH = imgSize.height * scale
        let drawRect = CGRect(
            x: rect.midX - drawW / 2,
            y: rect.midY - drawH / 2,
            width: drawW,
            height: drawH
        )
        image.draw(in: drawRect)
    }

    @discardableResult
    private static func drawText(
        _ text: String,
        font: UIFont,
        color: UIColor,
        rect: CGRect,
        alignment: NSTextAlignment = .left,
        kern: CGFloat? = nil,
        singleLine: Bool = false
    ) -> CGFloat {
        let paragraph = NSMutableParagraphStyle()
        paragraph.alignment = alignment
        paragraph.lineBreakMode = singleLine ? .byTruncatingTail : .byWordWrapping
        var attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: color,
            .paragraphStyle: paragraph
        ]
        if let kern {
            attrs[.kern] = kern
        }
        (text as NSString).draw(in: rect, withAttributes: attrs)
        return rect.height
    }

    private static func sanitizeFilename(_ name: String) -> String {
        let invalid = CharacterSet(charactersIn: "/\\:?%*|\"<>")
        let cleaned = name.components(separatedBy: invalid).joined(separator: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty ? "Coolinar" : String(cleaned.prefix(64))
    }
}

// MARK: - SwiftUI блоки для PDF рецепта (1-в-1 со стилем RecipeDetailView)

@MainActor
private struct SwiftUIPDFBlock {
    let height: CGFloat
    let draw: (CGContext) -> Void

    init<Content: View>(width: CGFloat, @ViewBuilder content: () -> Content) {
        let renderer = ImageRenderer(content: content())
        renderer.proposedSize = ProposedViewSize(width: width, height: nil)
        renderer.scale = 2.0

        var measuredHeight: CGFloat = 0
        renderer.render { size, _ in
            measuredHeight = ceil(size.height)
        }
        self.height = measuredHeight
        self.draw = { context in
            renderer.render { _, drawInContext in
                drawInContext(context)
            }
        }
    }
}

private struct RecipePDFIngredientRowData: Identifiable {
    let id: UUID
    let name: String
    let isOptional: Bool
    let quantityText: String
    let isExactQuantity: Bool
    let iconName: String?
    let category: ProductCategory
}

private enum RecipePDFStepEntry: Identifiable {
    case text(id: UUID, number: Int, text: String, timerSeconds: Int?)
    case timer(id: UUID, seconds: Int)
    case image(id: UUID, image: UIImage)

    var id: UUID {
        switch self {
        case .text(let id, _, _, _): return id
        case .timer(let id, _): return id
        case .image(let id, _): return id
        }
    }

    var isText: Bool {
        if case .text = self { return true }
        return false
    }
}

private struct RecipePDFBentoGrid: View {
    let recipe: Recipe
    let servings: Int

    private var servingsWord: String {
        let mod100 = servings % 100
        let mod10 = servings % 10
        if mod100 >= 11 && mod100 <= 14 { return "порций" }
        switch mod10 {
        case 1: return "порция"
        case 2, 3, 4: return "порции"
        default: return "порций"
        }
    }

    var body: some View {
        let timeParts = RecipePrepTimeFormatter.displayParts(for: recipe.prepTimeMinutes)

        VStack(spacing: 12) {
            HStack(spacing: 12) {
                RecipeBentoTile(
                    title: "Категория",
                    subtitle: recipe.category.localizedTitle,
                    adaptivePalette: recipe.category.adaptivePalette,
                    style: .popOutIcon
                ) {
                    DishCategoryIllustration(category: recipe.category, isAccent: true, size: 84)
                }

                RecipeBentoTile(
                    title: "Способ готовки",
                    subtitle: recipe.cookingMethod?.localizedTitle ?? "Не указан",
                    subtitleColor: recipe.cookingMethod == nil ? .secondary : .primary,
                    adaptivePalette: recipe.cookingMethod?.adaptivePalette,
                    style: .popOutIcon
                ) {
                    if let method = recipe.cookingMethod {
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

            HStack(spacing: 12) {
                RecipeBentoTile(
                    title: "Время",
                    subtitle: recipe.prepTimeMinutes == nil ? "Не указано" : "Приготовление",
                    subtitleColor: recipe.prepTimeMinutes == nil ? .secondary : .primary
                ) {
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        Text(timeParts.main)
                            .font(.system(size: 32, weight: .bold, design: .rounded).monospacedDigit())
                            .foregroundStyle(recipe.prepTimeMinutes == nil ? .secondary : .primary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.65)
                        if recipe.prepTimeMinutes != nil && !timeParts.unit.isEmpty {
                            Text(timeParts.unit)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.secondary)
                        }
                    }
                    .lineLimit(1)
                }

                RecipeBentoTile(title: "Порции", subtitle: "Количество порций") {
                    HStack(alignment: .firstTextBaseline, spacing: 5) {
                        Text("\(servings)")
                            .font(.system(size: 32, weight: .bold, design: .rounded).monospacedDigit())
                            .foregroundStyle(.primary)
                        Text(servingsWord)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }
}

private struct RecipePDFIngredientsCard: View {
    let title: String
    let rows: [RecipePDFIngredientRowData]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.headline)
                .foregroundStyle(.primary)

            ForEach(rows) { row in
                HStack(spacing: 12) {
                    ProductIconView(iconName: row.iconName, category: row.category, size: 30)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(row.name)
                            .font(.body)
                            .foregroundStyle(.primary)
                            .fixedSize(horizontal: false, vertical: true)
                        if row.isOptional {
                            Text("Опционально")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    Spacer(minLength: 8)

                    Text(row.quantityText)
                        .font(row.isExactQuantity ? .subheadline.weight(.medium) : .subheadline)
                        .foregroundStyle(row.isExactQuantity ? .primary : .secondary)
                        .multilineTextAlignment(.trailing)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .coolinarCardStyle()
    }
}

private struct RecipePDFStepsCard: View {
    let title: String
    let entries: [RecipePDFStepEntry]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(title)
                .font(.headline)
                .foregroundStyle(.primary)

            ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
                if index > 0 && entry.isText {
                    Divider()
                }
                switch entry {
                case .image(_, let image):
                    Color.clear
                        .frame(height: 200)
                        .overlay {
                            Image(uiImage: image)
                                .resizable()
                                .scaledToFill()
                        }
                        .clipped()
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                case .timer(_, let seconds):
                    RecipePDFTimerCard(totalSeconds: seconds)
                case .text(_, let number, let text, let timerSeconds):
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(alignment: .top, spacing: 12) {
                            Text("\(number)")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.primary)
                                .frame(width: 26, height: 26)
                                .background(CoolinarTheme.neutralSoft, in: Circle())

                            Text(text)
                                .font(.body)
                                .foregroundStyle(.primary)
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }

                        if let sec = timerSeconds, sec > 0 {
                            RecipePDFTimerCard(totalSeconds: sec)
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .coolinarCardStyle()
    }
}

private struct RecipePDFTimerCard: View {
    let totalSeconds: Int

    private var clampedSeconds: Int { max(1, totalSeconds) }
    private var totalMinutes: Int { max(1, clampedSeconds / 60) }

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .stroke(Color.primary.opacity(0.08), lineWidth: 3.5)

                Circle()
                    .stroke(Color(red: 0.078, green: 0.078, blue: 0.078), style: StrokeStyle(lineWidth: 3.5, lineCap: .round))

                CoolinarIconView(icon: .timer, size: CoolinarIconSize.control)
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Color(red: 0.078, green: 0.078, blue: 0.078))
            }
            .frame(width: 44, height: 44)

            VStack(alignment: .leading, spacing: 2) {
                Text(StepTimerCard.formatRemaining(clampedSeconds))
                    .font(.system(.title2, design: .rounded).weight(.semibold).monospacedDigit())
                    .foregroundStyle(.primary)

                Text("Таймер · \(totalMinutes) мин")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(
            Color(uiColor: .tertiarySystemGroupedBackground),
            in: RoundedRectangle(cornerRadius: 18, style: .continuous)
        )
    }
}

private struct RecipePDFFooterView: View {
    let page: Int
    let totalPages: Int

    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(Color(red: 0.078, green: 0.078, blue: 0.078))
                .frame(width: 6, height: 6)
            Text("Coolinar")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(.secondary)

            Spacer()

            if totalPages > 1 {
                Text("стр. \(page) из \(totalPages)")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
    }
}
