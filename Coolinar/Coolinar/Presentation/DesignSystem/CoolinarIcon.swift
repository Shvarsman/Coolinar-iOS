import SwiftUI
import UIKit

/// Единый реестр авторских векторных UI-иконок Coolinar в стиле Split-Flat.
/// Монохромные иконки используют `template`-рендеринг с реальными прозрачными вырезами
/// (адаптируются к светлой/тёмной теме, цвету поверхности и Hero-фото).
/// Четыре иконки `*_active` — цветные `original`-ассеты для активной вкладки док-бара.
enum CoolinarIcon: String, CaseIterable {
    // Док-бар (неактивные — монохром template, активные — цветной Split-Flat)
    case tabHome = "ui_tab_home"
    case tabHomeActive = "ui_tab_home_active"
    case tabPantry = "ui_tab_pantry"
    case tabPantryActive = "ui_tab_pantry_active"
    case tabCart = "ui_tab_cart"
    case tabCartActive = "ui_tab_cart_active"
    case tabRecipes = "ui_tab_recipes"
    case tabRecipesActive = "ui_tab_recipes_active"

    // Навигация и действия (монохром template)
    case back = "ui_back"
    case chevronRight = "ui_chevron_right"
    case chevronDown = "ui_chevron_down"
    case chevronUp = "ui_chevron_up"
    case plus = "ui_plus"
    case minus = "ui_minus"
    case trash = "ui_trash"
    case edit = "ui_edit"
    case share = "ui_share"
    case heart = "ui_heart"
    case heartFill = "ui_heart_fill"
    case checkmark = "ui_checkmark"
    case checkmarkCircle = "ui_checkmark_circle"
    case close = "ui_close"
    case closeCircle = "ui_close_circle"
    case search = "ui_search"
    case profile = "ui_profile"
    case calendarAdd = "ui_calendar_add"
    case timer = "ui_timer"
    case clock = "ui_clock"
    case scan = "ui_scan"
    case store = "ui_store"
    case ellipsis = "ui_ellipsis"
    case sort = "ui_sort"
    case copy = "ui_copy"
    case warning = "ui_warning"
    case sync = "ui_sync"
    case flame = "ui_flame"
    case leaf = "ui_leaf"
    case photo = "ui_photo"

    var defaultRenderingMode: Image.TemplateRenderingMode {
        switch self {
        case .tabHomeActive, .tabPantryActive, .tabCartActive, .tabRecipesActive:
            return .original
        default:
            return .template
        }
    }

    /// Настраивает авторскую иконку «Назад» в нативном `UINavigationBar` без поломки swipe-back
    /// и без перезаписи прозрачного `scrollEdgeAppearance` (используется на Hero-экране рецепта).
    @MainActor
    static func configureAppearance() {
        guard let rawBack = UIImage(named: CoolinarIcon.back.rawValue) else { return }
        let backImage = rawBack.withRenderingMode(.alwaysTemplate)
        let navBar = UINavigationBar.appearance()
        navBar.backIndicatorImage = backImage
        navBar.backIndicatorTransitionMaskImage = backImage
    }
}

struct CoolinarIconView: View {
    let icon: CoolinarIcon
    var size: CGFloat = 20
    var renderingMode: Image.TemplateRenderingMode? = nil

    var body: some View {
        Image(icon.rawValue)
            .renderingMode(renderingMode ?? icon.defaultRenderingMode)
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
    }
}

extension Image {
    init(coolinar icon: CoolinarIcon) {
        self.init(icon.rawValue)
    }
}
