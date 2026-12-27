import SwiftUI
import UIKit

/// Строгая адаптивная минималистичная дизайн-система Coolinar (Light + Dark)
/// со свежим натуральным оливково-зелёным акцентом и системной типографикой SF Pro.
enum CoolinarTheme {
    /// Главный оливково-зелёный акцент (адаптивный для Light и Dark)
    static let olive = Color(
        light: Color(red: 0.310, green: 0.478, blue: 0.278), // #4F7A47
        dark: Color(red: 0.471, green: 0.667, blue: 0.427)   // #78AA6D
    )

    /// Вторичный мягкий шалфейный оттенок для бейджей и статусов
    static let sage = Color(
        light: Color(red: 0.376, green: 0.541, blue: 0.349), // #608A59
        dark: Color(red: 0.522, green: 0.706, blue: 0.486)   // #85B47C
    )

    static let warmAmber = Color(
        light: Color(red: 0.800, green: 0.522, blue: 0.196),
        dark: Color(red: 0.910, green: 0.647, blue: 0.310)
    )

    /// Терракота-коралл: избранное, калории, мясные блюда, тепло готовки
    static let coral = Color(
        light: Color(red: 0.839, green: 0.322, blue: 0.259), // #D65242
        dark: Color(red: 0.933, green: 0.459, blue: 0.400)   // #EE7566
    )

    /// Морской синий: таймеры, время, белки, рыба/напитки, сканер чеков
    static let ocean = Color(
        light: Color(red: 0.227, green: 0.463, blue: 0.659), // #3A76A8
        dark: Color(red: 0.384, green: 0.639, blue: 0.851)   // #62A3D9
    )

    /// Сливовый: «Умный помощник», ужин, десерты и алкогольные напитки
    static let plum = Color(
        light: Color(red: 0.494, green: 0.341, blue: 0.651), // #7E57A6
        dark: Color(red: 0.659, green: 0.510, blue: 0.812)   // #A882CF
    )

    /// Мята/бирюза: выгодная цена/экономия, углеводы, перекус, салаты
    static let teal = Color(
        light: Color(red: 0.184, green: 0.541, blue: 0.482), // #2F8A7B
        dark: Color(red: 0.329, green: 0.710, blue: 0.647)   // #54B5A5
    )

    /// Ягодный красный: просрочка, перерасход, потери, удаление
    static let crimson = Color(
        light: Color(red: 0.788, green: 0.231, blue: 0.231), // #C93B3B
        dark: Color(red: 0.941, green: 0.392, blue: 0.392)   // #F06464
    )

    /// Адаптивные системные поверхности (Apple HIG)
    static let warmBackground = Color(uiColor: .systemGroupedBackground)
    static let cardSurface = Color(uiColor: .secondarySystemGroupedBackground)

    static let cornerSmall: CGFloat = 12
    static let cornerMedium: CGFloat = 22
    static let cornerLarge: CGFloat = 26
}

extension RecipeCategory {
    var accentColor: Color {
        switch self {
        case .soups, .mainPoultry, .sidesSauces, .breadBaking:
            return CoolinarTheme.warmAmber
        case .mainMeat:
            return CoolinarTheme.coral
        case .mainFishSeafood, .drinksNonAlcohol:
            return CoolinarTheme.ocean
        case .mainVegetarian:
            return CoolinarTheme.olive
        case .saladsAndAppetizers:
            return CoolinarTheme.teal
        case .desserts, .drinksAlcohol:
            return CoolinarTheme.plum
        case .other:
            return CoolinarTheme.sage
        }
    }
}

extension MealType {
    var accentColor: Color {
        switch self {
        case .breakfast:
            return CoolinarTheme.warmAmber
        case .lunch:
            return CoolinarTheme.olive
        case .dinner:
            return CoolinarTheme.plum
        case .snack:
            return CoolinarTheme.teal
        }
    }
}

extension Color {
    init(light: Color, dark: Color) {
        self.init(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? UIColor(dark) : UIColor(light)
        })
    }
}

enum CoolinarKeyboard {
    static func dismiss() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }
}

extension View {
    func coolinarCardStyle() -> some View {
        self
            .padding(16)
            .background(CoolinarTheme.cardSurface, in: RoundedRectangle(cornerRadius: CoolinarTheme.cornerMedium, style: .continuous))
    }

    func coolinarKeyboardDismissable() -> some View {
        self
            .scrollDismissesKeyboard(.interactively)
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Готово") {
                        CoolinarKeyboard.dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
    }
}

extension String {
    /// Поиск без учёта регистра и с приравниванием букв «ё» и «е».
    func matchesCoolinarSearch(_ rawQuery: String) -> Bool {
        let query = rawQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return true }
        let normalizedSelf = self
            .replacingOccurrences(of: "ё", with: "е")
            .replacingOccurrences(of: "Ё", with: "Е")
        let normalizedQuery = query
            .replacingOccurrences(of: "ё", with: "е")
            .replacingOccurrences(of: "Ё", with: "Е")
        return normalizedSelf.localizedCaseInsensitiveContains(normalizedQuery)
    }
}
