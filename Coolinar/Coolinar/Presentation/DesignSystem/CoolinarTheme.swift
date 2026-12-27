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

    /// Адаптивные системные поверхности (Apple HIG)
    static let warmBackground = Color(uiColor: .systemGroupedBackground)
    static let cardSurface = Color(uiColor: .secondarySystemGroupedBackground)

    static let cornerSmall: CGFloat = 12
    static let cornerMedium: CGFloat = 22
    static let cornerLarge: CGFloat = 26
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
