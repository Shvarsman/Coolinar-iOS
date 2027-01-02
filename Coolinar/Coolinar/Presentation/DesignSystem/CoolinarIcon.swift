import SwiftUI
import UIKit

/// Единая строгая шкала размеров UI-иконок по всему приложению.
enum CoolinarIconSize {
    /// Мелкие шевроны и стрелка сортировки внутри чипов и строк.
    static let micro: CGFloat = 11
    /// Иконки внутри `caption`-бейджей, звёзд сложности и фильтрующих чипов.
    static let inline: CGFloat = 14
    /// Стандартные кнопки, степперы (`−`/`+`), чекбоксы и инлайн-кнопки действий.
    static let control: CGFloat = 17
    /// Все кнопки в топ-барах, тулбарах и плавающих кнопках навигации.
    static let toolbar: CGFloat = 21
    /// Строки меню и настроек в `Form` / `List`.
    static let listRow: CGFloat = 20
    /// Аватары профиля.
    static let avatar: CGFloat = 46
    /// Крупные иконки пустых состояний (`ContentUnavailableView`).
    static let empty: CGFloat = 42
}

/// Единый реестр авторских векторных UI-иконок Coolinar в стиле Split-Flat.
/// Монохромные иконки используют `template`-рендеринг с реальными прозрачными вырезами
/// (адаптируются к светлой/тёмной теме, цвету поверхности и Hero-фото).
/// Четыре иконки `*_active` — цветные `original`-ассеты для активной вкладки док-бара.
enum CoolinarIcon: String, CaseIterable {
    // Док-бар (24×24: неактивные — монохром template, активные — цветной Split-Flat)
    case tabHome = "ui_tab_home"
    case tabHomeActive = "ui_tab_home_active"
    case tabPantry = "ui_tab_pantry"
    case tabPantryActive = "ui_tab_pantry_active"
    case tabCart = "ui_tab_cart"
    case tabCartActive = "ui_tab_cart_active"
    case tabRecipes = "ui_tab_recipes"
    case tabRecipesActive = "ui_tab_recipes_active"

    // Навигация и действия (18×18 intrinsic, монохром template)
    case back = "ui_back"
    case chevronRight = "ui_chevron_right"
    case chevronDown = "ui_chevron_down"
    case chevronUp = "ui_chevron_up"
    case plus = "ui_plus"
    case plusCircle = "ui_plus_circle"
    case minus = "ui_minus"
    case trash = "ui_trash"
    case edit = "ui_edit"
    case share = "ui_share"
    case heart = "ui_heart"
    case heartFill = "ui_heart_fill"
    case heartSlash = "ui_heart_slash"
    case checkmark = "ui_checkmark"
    case checkmarkCircle = "ui_checkmark_circle"
    case circle = "ui_circle"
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
    case exclamationCircle = "ui_exclamation_circle"
    case sync = "ui_sync"
    case flame = "ui_flame"
    case leaf = "ui_leaf"
    case photo = "ui_photo"
    case photoPlus = "ui_photo_plus"
    case camera = "ui_camera"
    case grid = "ui_grid"
    case list = "ui_list"
    case star = "ui_star"
    case starFill = "ui_star_fill"
    case docText = "ui_doc_text"
    case docPDF = "ui_doc_pdf"
    case clipboard = "ui_clipboard"
    case undo = "ui_undo"
    case arrowRightCircle = "ui_arrow_right_circle"
    case people = "ui_people"
    case scale = "ui_scale"
    case bell = "ui_bell"
    case play = "ui_play"
    case pause = "ui_pause"
    case chart = "ui_chart"
    case cloud = "ui_cloud"
    case cloudCheck = "ui_cloud_check"
    case cloudOff = "ui_cloud_off"
    case key = "ui_key"
    case signOut = "ui_sign_out"
    case sparkles = "ui_sparkles"
    case question = "ui_question"
    case link = "ui_link"
    case sealCheck = "ui_seal_check"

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
    var size: CGFloat = CoolinarIconSize.control
    var renderingMode: Image.TemplateRenderingMode? = nil

    var body: some View {
        Image(icon.rawValue)
            .renderingMode(renderingMode ?? icon.defaultRenderingMode)
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
    }
}

/// Инлайн-лейбл с жёстко контролируемым размером SVG-иконки (`CoolinarIconSize`),
/// чтобы кнопки и бейджи не растягивались под intrinsic size картинки.
struct CoolinarLabel: View {
    let title: String
    let icon: CoolinarIcon
    var size: CGFloat = CoolinarIconSize.control
    var spacing: CGFloat = 6
    var iconFrameWidth: CGFloat? = nil

    init(
        _ title: String,
        icon: CoolinarIcon,
        size: CGFloat = CoolinarIconSize.control,
        spacing: CGFloat = 6,
        iconFrameWidth: CGFloat? = nil
    ) {
        self.title = title
        self.icon = icon
        self.size = size
        self.spacing = spacing
        self.iconFrameWidth = iconFrameWidth
    }

    var body: some View {
        HStack(spacing: spacing) {
            if let iconFrameWidth {
                CoolinarIconView(icon: icon, size: size)
                    .frame(width: iconFrameWidth, alignment: .center)
            } else {
                CoolinarIconView(icon: icon, size: size)
            }
            Text(title)
        }
    }
}

extension Image {
    init(coolinar icon: CoolinarIcon) {
        self.init(icon.rawValue)
    }
}

/// Заменяет системную кнопку «Назад» (которую iOS 26+ Liquid Glass рисует поверх `backIndicatorImage`)
/// на авторскую Split-Flat иконку `ui_back` с полным сохранением нативного swipe-back.
private struct CoolinarBackButtonModifier: ViewModifier {
    @Environment(\.dismiss) private var dismiss
    let color: Color

    func body(content: Content) -> some View {
        content
            .navigationBarBackButtonHidden(true)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        dismiss()
                    } label: {
                        CoolinarIconView(icon: .back, size: CoolinarIconSize.toolbar)
                            .foregroundStyle(color)
                    }
                    .accessibilityLabel("Назад")
                }
            }
            .background(CoolinarSwipeBackEnabler())
    }
}

private struct CoolinarSwipeBackEnabler: UIViewControllerRepresentable {
    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIViewController(context: Context) -> Controller {
        let controller = Controller()
        controller.coordinator = context.coordinator
        return controller
    }

    func updateUIViewController(_ uiViewController: Controller, context: Context) {
        uiViewController.coordinator = context.coordinator
        uiViewController.enableSwipeBack()
    }

    final class Controller: UIViewController {
        weak var coordinator: Coordinator?

        override func didMove(toParent parent: UIViewController?) {
            super.didMove(toParent: parent)
            enableSwipeBack()
        }

        override func viewDidAppear(_ animated: Bool) {
            super.viewDidAppear(animated)
            enableSwipeBack()
        }

        func enableSwipeBack() {
            guard let nav = navigationController else { return }
            coordinator?.navigationController = nav
            nav.interactivePopGestureRecognizer?.isEnabled = true
            nav.interactivePopGestureRecognizer?.delegate = coordinator
        }
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        weak var navigationController: UINavigationController?

        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            guard let nav = navigationController else { return false }
            return nav.viewControllers.count > 1
        }

        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
        ) -> Bool {
            false
        }
    }
}

extension View {
    func coolinarBackButton(color: Color = .primary) -> some View {
        modifier(CoolinarBackButtonModifier(color: color))
    }
}
