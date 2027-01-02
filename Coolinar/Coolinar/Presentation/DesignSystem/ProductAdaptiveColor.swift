import SwiftUI
import UIKit

struct ProductAdaptivePalette: Equatable {
    let topBackground: Color
    let bottomBackground: Color
    let glowColor: Color
    let accent: Color
    let accentForeground: Color
    let softTint: Color

    static let fallback = ProductAdaptivePalette(
        topBackground: Color(
            light: Color(red: 0.90, green: 0.92, blue: 0.94),
            dark: Color(red: 0.14, green: 0.15, blue: 0.17)
        ),
        bottomBackground: Color(
            light: Color(red: 0.96, green: 0.97, blue: 0.98),
            dark: Color(red: 0.09, green: 0.10, blue: 0.11)
        ),
        glowColor: Color(
            light: Color(red: 0.72, green: 0.78, blue: 0.85),
            dark: Color(red: 0.30, green: 0.36, blue: 0.44)
        ),
        accent: CoolinarTheme.accent,
        accentForeground: CoolinarTheme.accentForeground,
        softTint: CoolinarTheme.neutralSoft
    )
}

/// Вычисляет и кэширует адаптивную палитру фона под доминантный цвет иконки продукта.
@MainActor
enum ProductAdaptiveColor {
    private static var cache: [String: ProductAdaptivePalette] = [:]
    private static var coverAccentCache: [String: CoolinarSectionAccent?] = [:]

    static func palette(iconName: String?, category: ProductCategory) -> ProductAdaptivePalette {
        let key: String
        if let iconName, !iconName.isEmpty {
            key = "icon:\(iconName)"
        } else {
            key = "cat:\(ProductIconView.categoryAssetName(for: category))"
        }
        if let cached = cache[key] {
            return cached
        }

        guard let image = ProductIconView.uiImage(iconName: iconName, category: category),
              let dominant = extractDominantHue(from: image) else {
            cache[key] = .fallback
            return .fallback
        }

        let palette = makePalette(hue: dominant.hue, saturation: dominant.saturation)
        cache[key] = palette
        return palette
    }

    static func palette(assetName: String) -> ProductAdaptivePalette {
        let key = "asset:\(assetName)"
        if let cached = cache[key] {
            return cached
        }

        guard let image = UIImage(named: assetName),
              let dominant = extractDominantHue(from: image),
              dominant.saturation >= 0.14 else {
            cache[key] = .fallback
            return .fallback
        }

        let palette = makePalette(hue: dominant.hue, saturation: dominant.saturation)
        cache[key] = palette
        return palette
    }

    static func recipeCoverAccent(path: String?) -> CoolinarSectionAccent? {
        guard let path, !path.isEmpty else { return nil }
        let key = RecipeImageStorage.fileName(for: path)
        guard !key.isEmpty else { return nil }

        if let cached = coverAccentCache[key] {
            return cached
        }

        // Do not cache nil while image is missing locally (e.g. not yet downloaded from Supabase Storage).
        guard let image = RecipeImageStorage.loadImage(at: path) else {
            return nil
        }

        guard let dominant = extractDominantHue(from: image), dominant.saturation >= 0.16 else {
            coverAccentCache.updateValue(nil, forKey: key)
            return nil
        }

        let hsb = accentHSB(hue: dominant.hue, saturation: dominant.saturation)
        let accent = CoolinarSectionAccent(
            accent: Color(
                light: Color(UIColor(hue: dominant.hue, saturation: hsb.lightSat, brightness: hsb.lightBrightness, alpha: 1.0)),
                dark: Color(UIColor(hue: dominant.hue, saturation: hsb.darkSat, brightness: hsb.darkBrightness, alpha: 1.0))
            ),
            foreground: Color(
                light: .white,
                dark: Color(red: 0.08, green: 0.08, blue: 0.09)
            ),
            soft: Color(
                light: Color(UIColor(hue: dominant.hue, saturation: hsb.lightSat, brightness: hsb.lightBrightness, alpha: 0.14)),
                dark: Color(UIColor(hue: dominant.hue, saturation: hsb.darkSat, brightness: hsb.darkBrightness, alpha: 0.18))
            )
        )
        coverAccentCache.updateValue(accent, forKey: key)
        return accent
    }

    private static func accentHSB(hue: CGFloat, saturation: CGFloat) -> (lightSat: CGFloat, lightBrightness: CGFloat, darkSat: CGFloat, darkBrightness: CGFloat) {
        let clampedSat = min(max(saturation, 0.18), 0.95)
        let lightSat: CGFloat
        let lightBrightness: CGFloat
        if hue >= 0.10 && hue <= 0.22 {
            lightSat = min(0.86, max(0.65, clampedSat))
            lightBrightness = 0.48
        } else if hue > 0.22 && hue <= 0.48 {
            lightSat = min(0.78, max(0.55, clampedSat))
            lightBrightness = 0.46
        } else {
            lightSat = min(0.82, max(0.58, clampedSat))
            lightBrightness = 0.60
        }

        let darkSat = min(0.72, max(0.48, clampedSat * 0.82))
        let darkBrightness: CGFloat = 0.88
        return (lightSat, lightBrightness, darkSat, darkBrightness)
    }

    private static func makePalette(hue: CGFloat, saturation: CGFloat) -> ProductAdaptivePalette {
        let clampedSat = min(max(saturation, 0.18), 0.95)
        let lightTopSat = min(0.28, max(0.12, clampedSat * 0.34))
        let lightBotSat = min(0.14, max(0.05, clampedSat * 0.16))
        let darkTopSat = min(0.52, max(0.22, clampedSat * 0.62))
        let darkBotSat = min(0.42, max(0.16, clampedSat * 0.46))

        let top = Color(
            light: Color(UIColor(hue: hue, saturation: lightTopSat, brightness: 0.96, alpha: 1.0)),
            dark: Color(UIColor(hue: hue, saturation: darkTopSat, brightness: 0.24, alpha: 1.0))
        )
        let bottom = Color(
            light: Color(UIColor(hue: hue, saturation: lightBotSat, brightness: 0.985, alpha: 1.0)),
            dark: Color(UIColor(hue: hue, saturation: darkBotSat, brightness: 0.11, alpha: 1.0))
        )
        let glow = Color(
            light: Color(UIColor(hue: hue, saturation: min(0.62, max(0.30, clampedSat * 0.72)), brightness: 0.95, alpha: 1.0)),
            dark: Color(UIColor(hue: hue, saturation: min(0.68, max(0.32, clampedSat * 0.75)), brightness: 0.62, alpha: 1.0))
        )

        let accent: Color
        let accentForeground: Color
        let softTint: Color

        if saturation < 0.16 {
            accent = CoolinarTheme.accent
            accentForeground = CoolinarTheme.accentForeground
            softTint = CoolinarTheme.neutralSoft
        } else {
            let hsb = accentHSB(hue: hue, saturation: saturation)

            accent = Color(
                light: Color(UIColor(hue: hue, saturation: hsb.lightSat, brightness: hsb.lightBrightness, alpha: 1.0)),
                dark: Color(UIColor(hue: hue, saturation: hsb.darkSat, brightness: hsb.darkBrightness, alpha: 1.0))
            )
            accentForeground = Color(
                light: .white,
                dark: Color(red: 0.08, green: 0.08, blue: 0.09)
            )
            softTint = Color(
                light: Color(UIColor(hue: hue, saturation: min(0.45, clampedSat * 0.50), brightness: 0.90, alpha: 0.45)),
                dark: Color(UIColor(hue: hue, saturation: min(0.55, clampedSat * 0.60), brightness: 0.42, alpha: 0.35))
            )
        }

        return ProductAdaptivePalette(
            topBackground: top,
            bottomBackground: bottom,
            glowColor: glow,
            accent: accent,
            accentForeground: accentForeground,
            softTint: softTint
        )
    }

    private static func extractDominantHue(from image: UIImage) -> (hue: CGFloat, saturation: CGFloat)? {
        let sampleSize = 24
        guard let cgImage = image.cgImage else {
            return extractFromRenderedImage(image, sampleSize: sampleSize)
        }
        return sampleCGImage(cgImage, sampleSize: sampleSize)
    }

    private static func extractFromRenderedImage(_ image: UIImage, sampleSize: Int) -> (hue: CGFloat, saturation: CGFloat)? {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = false
        let renderer = UIGraphicsImageRenderer(
            size: CGSize(width: sampleSize, height: sampleSize),
            format: format
        )
        let rendered = renderer.image { _ in
            image.draw(in: CGRect(x: 0, y: 0, width: sampleSize, height: sampleSize))
        }
        guard let cg = rendered.cgImage else { return nil }
        return sampleCGImage(cg, sampleSize: sampleSize)
    }

    private static func sampleCGImage(_ cgImage: CGImage, sampleSize: Int) -> (hue: CGFloat, saturation: CGFloat)? {
        let bytesPerPixel = 4
        let bytesPerRow = bytesPerPixel * sampleSize
        var rawData = [UInt8](repeating: 0, count: sampleSize * sampleSize * bytesPerPixel)
        let colorSpace = CGColorSpaceCreateDeviceRGB()

        guard let context = CGContext(
            data: &rawData,
            width: sampleSize,
            height: sampleSize,
            bitsPerComponent: 8,
            bytesPerRow: bytesPerRow,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue | CGBitmapInfo.byteOrder32Big.rawValue
        ) else {
            return nil
        }

        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: sampleSize, height: sampleSize))

        // Группируем по 24 корзинам оттенка (15° каждая), взвешивая по насыщенности.
        let bucketCount = 24
        var bucketWeights = [CGFloat](repeating: 0, count: bucketCount)
        var bucketHueSin = [CGFloat](repeating: 0, count: bucketCount)
        var bucketHueCos = [CGFloat](repeating: 0, count: bucketCount)
        var bucketSatSum = [CGFloat](repeating: 0, count: bucketCount)
        var totalOpaque = 0
        var totalWeighted = CGFloat(0)

        for y in 0..<sampleSize {
            for x in 0..<sampleSize {
                let idx = (y * sampleSize + x) * bytesPerPixel
                let a = CGFloat(rawData[idx + 3]) / 255.0
                guard a > 0.62 else { continue }
                totalOpaque += 1

                let r = min(1, CGFloat(rawData[idx]) / 255.0 / a)
                let g = min(1, CGFloat(rawData[idx + 1]) / 255.0 / a)
                let b = min(1, CGFloat(rawData[idx + 2]) / 255.0 / a)

                var h: CGFloat = 0
                var s: CGFloat = 0
                var br: CGFloat = 0
                UIColor(red: r, green: g, blue: b, alpha: 1).getHue(&h, saturation: &s, brightness: &br, alpha: nil)

                guard br > 0.14 && s > 0.08 else { continue }
                let weight = pow(s, 1.35) * (0.45 + 0.55 * br)
                let bucket = min(bucketCount - 1, max(0, Int(h * CGFloat(bucketCount))))
                let angle = h * 2 * .pi
                bucketWeights[bucket] += weight
                bucketHueSin[bucket] += sin(angle) * weight
                bucketHueCos[bucket] += cos(angle) * weight
                bucketSatSum[bucket] += s * weight
                totalWeighted += weight
            }
        }

        guard totalOpaque > 0, totalWeighted > 0.15,
              let bestBucket = bucketWeights.indices.max(by: { bucketWeights[$0] < bucketWeights[$1] }),
              bucketWeights[bestBucket] > 0 else {
            return nil
        }

        var avgAngle = atan2(bucketHueSin[bestBucket], bucketHueCos[bestBucket])
        if avgAngle < 0 { avgAngle += 2 * .pi }
        let avgHue = avgAngle / (2 * .pi)
        let avgSat = bucketSatSum[bestBucket] / bucketWeights[bestBucket]
        return (avgHue, avgSat)
    }
}
