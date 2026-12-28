import SwiftUI
import UIKit

/// Нейтральная адаптивная дизайн-система Coolinar (Light + Dark):
/// строгий контрастный монохром `#141414` / `#F5F5F7` и точечные семантические акценты.
enum CoolinarTheme {
    /// Главный контрастный монохромный акцент (CTA, активные чипы, выбранный день, TabBar, tint)
    static let accent = Color(
        light: Color(red: 0.078, green: 0.078, blue: 0.078), // #141414
        dark: Color(red: 0.961, green: 0.961, blue: 0.969)   // #F5F5F7
    )

    /// Инверсный цвет текста/иконок поверх `accent`
    static let accentForeground = Color(
        light: .white,                                       // #FFFFFF
        dark: Color(red: 0.078, green: 0.078, blue: 0.078)   // #141414
    )

    /// Мягкая нейтральная подложка для вторичных кнопок и фолбэков
    static let neutralSoft = Color(uiColor: .tertiarySystemFill)

    /// Позитивный статус: «все продукты есть», выгодная цена, галочка купленного/готового
    static let positive = Color(
        light: Color(red: 0.173, green: 0.545, blue: 0.341), // #2C8B57
        dark: Color(red: 0.298, green: 0.749, blue: 0.490)   // #4CBF7D
    )

    /// Предупреждение: нехватка, скоро срок, «проверить дома», звёзды, свайп «Испортилось»
    static let warning = Color(
        light: Color(red: 0.800, green: 0.522, blue: 0.196), // #CC8532
        dark: Color(red: 0.910, green: 0.647, blue: 0.310)   // #E8A54F
    )

    /// Деструктивный/опасный статус: удаление, просрочка, перерасход, потери, ошибки
    static let destructive = Color(
        light: Color(red: 0.788, green: 0.231, blue: 0.231), // #C93B3B
        dark: Color(red: 0.941, green: 0.392, blue: 0.392)   // #F06464
    )

    /// Избранное: только заполненное сердечко `heart.fill`
    static let favorite = Color(
        light: Color(red: 0.839, green: 0.322, blue: 0.259), // #D65242
        dark: Color(red: 0.933, green: 0.459, blue: 0.400)   // #EE7566
    )

    /// Единые адаптивные цвета Б/Ж/У по всему приложению (Light + Dark)
    static let macroProtein = Color(
        light: Color(red: 0.169, green: 0.424, blue: 0.690), // #2B6CB0
        dark: Color(red: 0.388, green: 0.702, blue: 0.929)   // #63B3ED
    )

    static let macroFat = Color(
        light: Color(red: 0.769, green: 0.482, blue: 0.102), // #C47B1A
        dark: Color(red: 0.949, green: 0.706, blue: 0.302)   // #F2B44D
    )

    static let macroCarbs = Color(
        light: Color(red: 0.122, green: 0.541, blue: 0.439), // #1F8A70
        dark: Color(red: 0.310, green: 0.820, blue: 0.710)   // #4FD1B5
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
        CoolinarTheme.accent
    }
}

extension MealType {
    var accentColor: Color {
        CoolinarTheme.accent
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
