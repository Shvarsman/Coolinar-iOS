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

    // MARK: - PDF Рецепт

    static func renderRecipePDF(
        recipe: Recipe,
        servings: Int,
        productsByID: [UUID: Product],
        variantsByID: [UUID: ProductVariant] = [:],
        nutrition: RecipeNutritionEstimate = .empty
    ) -> URL? {
        let effectiveServings = max(1, servings)
        let scale = Double(effectiveServings) / Double(max(1, recipe.baseServings))
        let accent = UIColor(recipe.category.accentColor)

        let bounds = CGRect(x: 0, y: 0, width: pageWidth, height: pageHeight)
        let renderer = UIGraphicsPDFRenderer(bounds: bounds)

        let data = renderer.pdfData { ctx in
            var pageNumber = 0
            var y: CGFloat = margin

            func startNewPage() {
                pageNumber += 1
                ctx.beginPage()
                let cg = ctx.cgContext
                cg.setFillColor(accent.cgColor)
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

            // Бренд-подпись
            y += drawText(
                "COOLINAR · РЕЦЕПТ",
                font: .systemFont(ofSize: 10, weight: .bold),
                color: accent,
                rect: CGRect(x: margin, y: y, width: contentWidth, height: 16),
                kern: 0.8
            ) + 8

            // Обложка
            if let path = recipe.imagePath, let cover = RecipeImageStorage.loadImage(at: path) {
                let imageHeight: CGFloat = 190
                ensureSpace(imageHeight + 14)
                drawAspectFillRoundedImage(
                    cover,
                    in: CGRect(x: margin, y: y, width: contentWidth, height: imageHeight),
                    cornerRadius: 14,
                    context: ctx.cgContext
                )
                y += imageHeight + 16
            }

            // Заголовок
            let titleHeight = measureText(
                recipe.title,
                font: .systemFont(ofSize: 26, weight: .bold),
                width: contentWidth
            )
            ensureSpace(titleHeight + 10)
            y += drawText(
                recipe.title,
                font: .systemFont(ofSize: 26, weight: .bold),
                color: .label,
                rect: CGRect(x: margin, y: y, width: contentWidth, height: titleHeight + 4)
            ) + 6

            // Описание
            let desc = recipe.descriptionText.trimmingCharacters(in: .whitespacesAndNewlines)
            if !desc.isEmpty {
                let descH = measureText(desc, font: .systemFont(ofSize: 12.5, weight: .regular), width: contentWidth)
                ensureSpace(descH + 10)
                y += drawText(
                    desc,
                    font: .systemFont(ofSize: 12.5, weight: .regular),
                    color: UIColor(white: 0.35, alpha: 1),
                    rect: CGRect(x: margin, y: y, width: contentWidth, height: descH + 4)
                ) + 10
            }

            // Плашка параметров
            var pills: [String] = [
                recipe.category.localizedTitle,
                "Порций: \(effectiveServings)"
            ]
            if let mins = recipe.prepTimeMinutes, mins > 0 {
                pills.append("\(mins) мин")
            }
            if let method = recipe.cookingMethod {
                pills.append(method.localizedTitle)
            }
            pills.append(recipe.difficulty.localizedTitle)
            ensureSpace(34)
            y += drawPillRow(pills, y: y, accent: accent, cg: ctx.cgContext) + 14

            // КБЖУ на 1 порцию
            if nutrition.hasData {
                ensureSpace(74)
                y += drawNutritionBox(nutrition: nutrition.perServing, y: y, cg: ctx.cgContext) + 18
            }

            // Ингредиенты
            if !recipe.ingredients.isEmpty {
                ensureSpace(44)
                y += drawSectionTitle("Ингредиенты", color: accent, y: y, cg: ctx.cgContext) + 8

                let sorted = recipe.ingredients.sorted { $0.sortOrder < $1.sortOrder }
                for (index, ing) in sorted.enumerated() {
                    let product = productsByID[ing.productID]
                    let parts = ShareFormatter.ingredientDisplayText(
                        ingredient: ing,
                        scale: scale,
                        productsByID: productsByID,
                        variantsByID: variantsByID
                    )
                    let rowH: CGFloat = 28
                    ensureSpace(rowH + 4)

                    if index % 2 == 0 {
                        let bg = UIBezierPath(
                            roundedRect: CGRect(x: margin, y: y, width: contentWidth, height: rowH),
                            cornerRadius: 6
                        )
                        UIColor(white: 0.96, alpha: 1).setFill()
                        bg.fill()
                    }

                    // Иконка продукта
                    let iconRect = CGRect(x: margin + 6, y: y + 4, width: 20, height: 20)
                    if let icon = ProductIconView.uiImage(
                        iconName: product?.iconName,
                        category: product?.category ?? .other
                    ) {
                        drawAspectFitImage(icon, in: iconRect)
                    }

                    let qtyWidth: CGFloat = 110
                    _ = drawText(
                        parts.name,
                        font: .systemFont(ofSize: 12, weight: .medium),
                        color: UIColor(white: 0.12, alpha: 1),
                        rect: CGRect(x: margin + 32, y: y + 6, width: contentWidth - 38 - qtyWidth, height: 18),
                        singleLine: true
                    )
                    _ = drawText(
                        parts.quantityText,
                        font: .systemFont(ofSize: 12, weight: .semibold),
                        color: UIColor(white: 0.25, alpha: 1),
                        rect: CGRect(x: margin + contentWidth - qtyWidth - 8, y: y + 6, width: qtyWidth, height: 18),
                        alignment: .right,
                        singleLine: true
                    )
                    y += rowH + 2
                }
                y += 14
            }

            // Шаги приготовления
            let sortedSteps = recipe.steps.sorted { $0.order < $1.order }
            if !sortedSteps.isEmpty {
                ensureSpace(44)
                y += drawSectionTitle("Приготовление", color: accent, y: y, cg: ctx.cgContext) + 10

                var stepNumber = 0
                for step in sortedSteps {
                    if step.kind == .image {
                        if let img = RecipeImageStorage.loadImage(at: step.imagePath) {
                            let imgH: CGFloat = 150
                            ensureSpace(imgH + 12)
                            drawAspectFillRoundedImage(
                                img,
                                in: CGRect(x: margin + 32, y: y, width: contentWidth - 32, height: imgH),
                                cornerRadius: 10,
                                context: ctx.cgContext
                            )
                            y += imgH + 10
                        }
                    } else if step.kind == .timer, let sec = step.timerSeconds, sec > 0 {
                        let mins = max(1, Int((Double(sec) / 60.0).rounded()))
                        ensureSpace(30)
                        drawTimerBadge("⏱  Таймер: \(mins) мин", x: margin + 32, y: y)
                        y += 28
                    } else {
                        let text = step.text.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard !text.isEmpty else { continue }
                        stepNumber += 1
                        let textW = contentWidth - 34
                        let textH = measureText(text, font: .systemFont(ofSize: 12.2, weight: .regular), width: textW)
                        let blockH = max(24, textH + 2)
                        ensureSpace(blockH + 12)

                        // Номер шага
                        let circleRect = CGRect(x: margin, y: y, width: 22, height: 22)
                        ctx.cgContext.setFillColor(accent.withAlphaComponent(0.16).cgColor)
                        ctx.cgContext.fillEllipse(in: circleRect)
                        _ = drawText(
                            "\(stepNumber)",
                            font: .systemFont(ofSize: 11, weight: .bold),
                            color: accent,
                            rect: CGRect(x: margin, y: y + 4, width: 22, height: 15),
                            alignment: .center
                        )

                        _ = drawText(
                            text,
                            font: .systemFont(ofSize: 12.2, weight: .regular),
                            color: UIColor(white: 0.14, alpha: 1),
                            rect: CGRect(x: margin + 32, y: y + 2, width: textW, height: textH + 4)
                        )
                        y += blockH + 10
                    }
                }
            }
        }

        let filename = sanitizeFilename(recipe.title.isEmpty ? "Рецепт" : recipe.title) + ".pdf"
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(filename)
        do {
            try data.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }

    // MARK: - PDF Список покупок (с иконками)

    static func renderShoppingListPDF(
        payload: ShoppingSharePayload,
        includePrices: Bool,
        currencySymbol: String = CoolinarCurrency.currentSymbol
    ) -> URL? {
        let olive = UIColor(CoolinarTheme.olive)
        let teal = UIColor(CoolinarTheme.teal)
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
                y += drawSectionTitle("Проверить дома (по вкусу)", color: UIColor(CoolinarTheme.warmAmber), y: y, cg: ctx.cgContext) + 8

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
                    UIColor(CoolinarTheme.warmAmber).withAlphaComponent(0.14).setFill()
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

    private static func drawNutritionBox(nutrition m: NutritionMacros, y: CGFloat, cg: CGContext) -> CGFloat {
        let boxH: CGFloat = 62
        let rect = CGRect(x: margin, y: y, width: contentWidth, height: boxH)
        let path = UIBezierPath(roundedRect: rect, cornerRadius: 12)
        UIColor(white: 0.96, alpha: 1).setFill()
        path.fill()

        let coral = UIColor(CoolinarTheme.coral)
        let ocean = UIColor(CoolinarTheme.ocean)
        let amber = UIColor(CoolinarTheme.warmAmber)
        let teal = UIColor(CoolinarTheme.teal)

        _ = drawText(
            "КБЖУ НА 1 ПОРЦИЮ",
            font: .systemFont(ofSize: 9.5, weight: .bold),
            color: UIColor(white: 0.42, alpha: 1),
            rect: CGRect(x: margin + 14, y: y + 10, width: 160, height: 14),
            kern: 0.5
        )
        _ = drawText(
            "\(NutritionFormatter.kcal(m.calories)) ккал",
            font: .systemFont(ofSize: 15, weight: .bold),
            color: coral,
            rect: CGRect(x: margin + contentWidth - 134, y: y + 8, width: 120, height: 20),
            alignment: .right
        )

        // Пропорциональная полоска
        let barY = y + 30
        let barW = contentWidth - 28
        let totalEnergy = m.protein * 4 + m.fat * 9 + m.carbs * 4
        if totalEnergy > 0 {
            let pW = barW * CGFloat((m.protein * 4) / totalEnergy)
            let fW = barW * CGFloat((m.fat * 9) / totalEnergy)
            let cW = max(0, barW - pW - fW)
            var bx = margin + 14
            for (segW, color) in [(pW, ocean), (fW, amber), (cW, teal)] where segW > 0 {
                let seg = UIBezierPath(roundedRect: CGRect(x: bx, y: barY, width: max(2, segW - 1.5), height: 5), cornerRadius: 2.5)
                color.setFill()
                seg.fill()
                bx += segW
            }
        }

        let colY = y + 41
        let colW = barW / 3
        let items: [(String, String, UIColor)] = [
            ("Белки", "\(NutritionFormatter.grams(m.protein)) г", ocean),
            ("Жиры", "\(NutritionFormatter.grams(m.fat)) г", amber),
            ("Углеводы", "\(NutritionFormatter.grams(m.carbs)) г", teal)
        ]
        for (i, entry) in items.enumerated() {
            let cx = margin + 14 + colW * CGFloat(i)
            cg.setFillColor(entry.2.cgColor)
            cg.fillEllipse(in: CGRect(x: cx, y: colY + 4, width: 7, height: 7))
            _ = drawText(
                "\(entry.0): \(entry.1)",
                font: .systemFont(ofSize: 10.5, weight: .semibold),
                color: UIColor(white: 0.22, alpha: 1),
                rect: CGRect(x: cx + 11, y: colY, width: colW - 14, height: 15),
                singleLine: true
            )
        }
        return boxH
    }

    private static func drawTimerBadge(_ text: String, x: CGFloat, y: CGFloat) {
        let font = UIFont.systemFont(ofSize: 11, weight: .semibold)
        let textW = ceil((text as NSString).size(withAttributes: [.font: font]).width)
        let rect = CGRect(x: x, y: y, width: textW + 20, height: 22)
        let path = UIBezierPath(roundedRect: rect, cornerRadius: 11)
        let ocean = UIColor(CoolinarTheme.ocean)
        ocean.withAlphaComponent(0.12).setFill()
        path.fill()
        _ = drawText(
            text,
            font: font,
            color: ocean,
            rect: CGRect(x: x + 10, y: y + 4, width: textW + 2, height: 15),
            singleLine: true
        )
    }

    private static func drawAspectFillRoundedImage(_ image: UIImage, in rect: CGRect, cornerRadius: CGFloat, context cg: CGContext) {
        cg.saveGState()
        UIBezierPath(roundedRect: rect, cornerRadius: cornerRadius).addClip()
        let imgSize = image.size
        guard imgSize.width > 0, imgSize.height > 0 else {
            cg.restoreGState()
            return
        }
        let scale = max(rect.width / imgSize.width, rect.height / imgSize.height)
        let drawW = imgSize.width * scale
        let drawH = imgSize.height * scale
        let drawRect = CGRect(
            x: rect.midX - drawW / 2,
            y: rect.midY - drawH / 2,
            width: drawW,
            height: drawH
        )
        image.draw(in: drawRect)
        cg.restoreGState()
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

    private static func measureText(_ text: String, font: UIFont, width: CGFloat) -> CGFloat {
        let rect = (text as NSString).boundingRect(
            with: CGSize(width: width, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: [.font: font],
            context: nil
        )
        return ceil(rect.height)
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
