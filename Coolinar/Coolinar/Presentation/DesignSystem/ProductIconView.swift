import SwiftUI
import UIKit

/// Отображает векторную SVG-иконку продукта из `Assets.xcassets`,
/// а для продуктов без персональной иконки (или кастомных) — SVG-иконку категории.
struct ProductIconView: View {
    let iconName: String?
    let category: ProductCategory
    var size: CGFloat = 40

    var body: some View {
        Group {
            if let uiImage = Self.uiImage(iconName: iconName, category: category) {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFit()
            } else {
                CoolinarIconView(icon: .leaf, size: CoolinarIconSize.control)
                    .font(.system(size: size * 0.45, weight: .medium))
                    .foregroundStyle(.secondary)
                    .frame(width: size, height: size)
                    .background(CoolinarTheme.neutralSoft, in: RoundedRectangle(cornerRadius: size * 0.28, style: .continuous))
            }
        }
        .frame(width: size, height: size)
    }

    static func uiImage(iconName: String?, category: ProductCategory) -> UIImage? {
        if let iconName, !iconName.isEmpty, let image = UIImage(named: iconName) {
            return image
        }
        return UIImage(named: categoryAssetName(for: category))
    }

    static func categoryAssetName(for category: ProductCategory) -> String {
        switch category {
        case .fruits: return "cat_fruits"
        case .berries: return "cat_berries"
        case .citrus: return "cat_citrus"
        case .vegetables: return "cat_vegetables"
        case .greens: return "cat_herbs"
        case .mushrooms: return "cat_mushrooms"
        case .meat: return "cat_meat"
        case .poultry: return "cat_poultry"
        case .offal: return "cat_offal"
        case .fish: return "cat_fish"
        case .seafood: return "cat_seafood"
        case .canned: return "cat_canned"
        case .dairy: return "cat_dairy"
        case .cheese: return "cat_cheese"
        case .eggs: return "cat_eggs"
        case .bakery: return "cat_bread_baking"
        case .grocery: return "cat_grocery"
        case .sauces: return "cat_sauces"
        case .grains: return "cat_grains"
        case .legumes: return "cat_legumes"
        case .pasta: return "cat_pasta"
        case .spices: return "cat_spices"
        case .nuts: return "cat_nuts_seeds"
        case .driedFruits: return "cat_dried_fruits"
        case .frozen: return "cat_frozen"
        case .coffeeTea: return "cat_coffee_tea"
        case .softDrinks: return "cat_drinks_non_alcohol"
        case .alcohol: return "cat_drinks_alcohol"
        case .sweets: return "cat_honey_sweets"
        case .snacks: return "cat_snacks"
        case .other: return "cat_grocery"
        }
    }
}
