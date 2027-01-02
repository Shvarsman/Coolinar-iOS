import Observation
import SwiftUI

struct ProductCategorySubtitleBadge: View {
    let title: String
    let palette: ProductAdaptivePalette

    var body: some View {
        Text(title)
            .font(.caption.weight(.medium))
            .foregroundStyle(.secondary)
            .padding(.horizontal, 10)
            .padding(.vertical, 3)
            .background(palette.softTint, in: Capsule())
    }
}

/// Подсказка раскрытия карточки, остаётся в дереве лейаута (без скачка contentSize)
/// и плавно исчезает при прокрутке.
struct ProductHeroExpandHintButton: View {
    let title: String
    let isVisible: Bool
    let scrollProxy: ScrollViewProxy

    var body: some View {
        Button {
            withAnimation(.spring(response: 0.38, dampingFraction: 0.84)) {
                scrollProxy.scrollTo("productHero.cardTop", anchor: .top)
            }
        } label: {
            HStack(spacing: 5) {
                CoolinarIconView(icon: .chevronUp, size: CoolinarIconSize.micro)
                Text(title)
                    .font(.caption.weight(.medium))
            }
            .foregroundStyle(.secondary)
            .padding(.vertical, 2)
        }
        .buttonStyle(.plain)
        .opacity(isVisible ? 1 : 0)
        .allowsHitTesting(isVisible)
        .animation(.easeOut(duration: 0.18), value: isVisible)
    }
}

// MARK: - Isolated 120Hz Scroll Model

@Observable
private final class ProductHeroScrollModel {
    var scrollOffset: CGFloat = 0
    var expandDistance: CGFloat = 236

    var progress: CGFloat {
        min(max(scrollOffset / max(1, expandDistance), 0), 1)
    }

    var isIconDocked: Bool {
        progress >= 0.99
    }

    var isTitleInNavBar: Bool {
        scrollOffset >= expandDistance + 36
    }
}

private func heroLerp(_ a: CGFloat, _ b: CGFloat, _ t: CGFloat) -> CGFloat {
    a + (b - a) * t
}

// MARK: - Product Hero Shell View

/// Единая Hero-оболочка экрана продукта с адаптивным фоном под цвет иконки,
/// плавающей карточкой, GPU-морфингом иконки в правый слот шапки и непрозрачной
/// подложкой навбара при раскрытии.
///
/// Состояние прокрутки изолировано в `ProductHeroScrollModel`, чтобы сам `content`
/// (поля ввода, пикеры, карточки КБЖУ) не перерисовывался на 120 Гц.
struct ProductHeroShellView<Subtitle: View, Content: View>: View {
    let product: Product
    var showBackButton: Bool = true
    var scrollToTarget: AnyHashable? = nil
    var onContentHeightChange: ((CGFloat) -> Void)? = nil
    var onScrollMetricsChange: ((CGFloat, CGFloat) -> Void)? = nil
    @ViewBuilder let subtitle: (ProductAdaptivePalette) -> Subtitle
    @ViewBuilder let content: (ProductAdaptivePalette, Bool, ScrollViewProxy) -> Content

    @Environment(\.colorScheme) private var colorScheme
    @State private var scrollModel = ProductHeroScrollModel()
    @State private var isHintVisible = true
    @State private var stableViewportHeight: CGFloat = 0

    private let horizontalContentPadding: CGFloat = 20
    private let grabberAreaHeight: CGFloat = 18
    private let dockedIconSize: CGFloat = 52
    private let heroIconSize: CGFloat = 144

    private var adaptivePalette: ProductAdaptivePalette {
        ProductAdaptiveColor.palette(iconName: product.iconName, category: product.category)
    }

    var body: some View {
        let palette = adaptivePalette

        GeometryReader { geo in
            let topBarHeight = max(0, geo.frame(in: .global).minY)
            let effectiveHeight = max(geo.size.height, stableViewportHeight)
            let fullHeight = topBarHeight + effectiveHeight
            let heroBelowBarHeight = max(236, effectiveHeight * 0.32)
            let topVisualLead = min(48, topBarHeight * 0.44)
            let expandDistance = max(140, heroBelowBarHeight)

            ZStack(alignment: .top) {
                CoolinarTheme.warmBackground
                    .frame(width: geo.size.width, height: fullHeight)
                    .offset(y: -topBarHeight)
                    .allowsHitTesting(false)
                    .zIndex(0)

                // GPU-кешированный адаптивный фон (меняется только opacity)
                HeroBackdropLayer(
                    model: scrollModel,
                    palette: palette,
                    width: geo.size.width,
                    height: fullHeight,
                    isDark: colorScheme == .dark
                )
                .offset(y: -topBarHeight)
                .allowsHitTesting(false)
                .zIndex(0)

                ScrollViewReader { scrollProxy in
                    ScrollView {
                        VStack(spacing: 0) {
                            Color.clear
                                .frame(height: heroBelowBarHeight)

                            VStack(spacing: 14) {
                                // Фиксированная высота зоны ручки (18pt) — 0 скачков лейаута при прокрутке
                                Color.clear
                                    .frame(height: grabberAreaHeight)
                                    .overlay {
                                        HeroGrabberHandle(model: scrollModel)
                                    }
                                    .contentShape(Rectangle())
                                    .onTapGesture {
                                        withAnimation(.spring(response: 0.38, dampingFraction: 0.84)) {
                                            scrollProxy.scrollTo("productHero.cardTop", anchor: .top)
                                        }
                                    }

                                HStack(alignment: .top, spacing: 12) {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(product.name)
                                            .font(.title3.weight(.bold))
                                            .foregroundStyle(.primary)
                                            .multilineTextAlignment(.leading)
                                            .fixedSize(horizontal: false, vertical: true)

                                        subtitle(palette)
                                    }
                                    .padding(.top, 2)

                                    Spacer(minLength: 8)

                                    HeroDockedIconSlot(
                                        model: scrollModel,
                                        product: product,
                                        size: dockedIconSize
                                    )
                                }

                                content(palette, isHintVisible, scrollProxy)
                            }
                            .padding(.horizontal, horizontalContentPadding)
                            .padding(.bottom, 56)
                            // Гарантирует достаточный запас прокрутки >= expandDistance даже при малом контенте,
                            // чтобы иконка всегда полностью долетала до своего места.
                            .frame(maxWidth: .infinity, minHeight: effectiveHeight, alignment: .top)
                            .background {
                                HeroCardChromeLayer(
                                    model: scrollModel,
                                    isDark: colorScheme == .dark
                                )
                            }
                            .id("productHero.cardTop")
                            .onGeometryChange(for: CGFloat.self) { proxy in
                                proxy.size.height
                            } action: { newHeight in
                                onContentHeightChange?(newHeight)
                            }
                        }
                    }
                    .scrollIndicators(.hidden)
                    .scrollDismissesKeyboard(.interactively)
                    .scrollEdgeEffectHidden(true, for: .top)
                    .onScrollGeometryChange(for: CGFloat.self) { geometry in
                        geometry.contentOffset.y + geometry.contentInsets.top
                    } action: { _, newOffset in
                        guard abs(newOffset - scrollModel.scrollOffset) > 0.25 else { return }
                        scrollModel.scrollOffset = newOffset

                        let hintVisible = newOffset < scrollModel.expandDistance * 0.35
                        if hintVisible != isHintVisible {
                            isHintVisible = hintVisible
                        }
                        onScrollMetricsChange?(newOffset, scrollModel.expandDistance)
                    }
                    .onChange(of: expandDistance, initial: true) { _, newDist in
                        scrollModel.expandDistance = newDist
                        onScrollMetricsChange?(scrollModel.scrollOffset, newDist)
                    }
                    .onChange(of: scrollToTarget) { _, target in
                        guard let target else { return }
                        Task {
                            try? await Task.sleep(for: .milliseconds(220))
                            withAnimation(.easeOut(duration: 0.25)) {
                                scrollProxy.scrollTo(target, anchor: .center)
                            }
                        }
                    }
                }
                .frame(width: geo.size.width, height: geo.size.height, alignment: .top)
                .clipped()
                .zIndex(1)

                // Летающая иконка постоянного размера 144pt — масштабируется только через GPU scaleEffect
                HeroFloatingIconLayer(
                    model: scrollModel,
                    product: product,
                    heroSize: heroIconSize,
                    dockedSize: dockedIconSize,
                    viewWidth: geo.size.width,
                    heroBelowBarHeight: heroBelowBarHeight,
                    topVisualLead: topVisualLead,
                    targetCenterX: geo.size.width - horizontalContentPadding - dockedIconSize / 2,
                    targetCenterY: grabberAreaHeight + dockedIconSize / 2,
                    isDark: colorScheme == .dark
                )
                .allowsHitTesting(false)
                .zIndex(2)

                HeroNavBarBackdropLayer(model: scrollModel)
                    .frame(width: geo.size.width, height: topBarHeight)
                    .offset(y: -topBarHeight)
                    .allowsHitTesting(false)
                    .zIndex(3)
            }
            .onChange(of: geo.size.height, initial: true) { _, newHeight in
                if newHeight > stableViewportHeight {
                    stableViewportHeight = newHeight
                }
            }
        }
        .ignoresSafeArea(.container, edges: .bottom)
        .background(CoolinarTheme.warmBackground)
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .modifier(OptionalCoolinarBackButton(isEnabled: showBackButton))
        .toolbar {
            ToolbarItem(placement: .principal) {
                HeroNavBarTitleView(model: scrollModel, title: product.name)
            }
        }
    }
}

// MARK: - Lightweight GPU Chrome Subviews (only these observe scrollOffset)

private struct HeroBackdropLayer: View {
    let model: ProductHeroScrollModel
    let palette: ProductAdaptivePalette
    let width: CGFloat
    let height: CGFloat
    let isDark: Bool

    var body: some View {
        let opacity = Double(max(0, 1 - model.progress * 1.15))

        ZStack {
            LinearGradient(
                colors: [palette.topBackground, palette.bottomBackground],
                startPoint: .top,
                endPoint: .bottom
            )
            Circle()
                .fill(palette.glowColor)
                .frame(width: 260, height: 260)
                .blur(radius: 56)
                .opacity(isDark ? 0.28 : 0.42)
                .offset(y: -(height * 0.24))
        }
        .frame(width: width, height: height)
        .drawingGroup()
        .opacity(opacity)
    }
}

private struct HeroGrabberHandle: View {
    let model: ProductHeroScrollModel

    var body: some View {
        Capsule()
            .fill(Color.primary.opacity(0.18))
            .frame(width: 38, height: 4.5)
            .opacity(Double(max(0, 1 - model.progress * 1.4)))
    }
}

private struct HeroDockedIconSlot: View {
    let model: ProductHeroScrollModel
    let product: Product
    let size: CGFloat

    var body: some View {
        ProductIconView(
            iconName: product.iconName,
            category: product.category,
            size: size
        )
        .frame(width: size, height: size)
        .opacity(model.isIconDocked ? 1 : 0)
    }
}

private struct HeroCardChromeLayer: View {
    let model: ProductHeroScrollModel
    let isDark: Bool

    var body: some View {
        let progress = model.progress
        let cardMargin = heroLerp(10, 0, progress)
        let cardCorner = heroLerp(30, 0, progress)
        let shadowAlpha = Double((1 - progress) * (isDark ? 0.35 : 0.11))

        UnevenRoundedRectangle(
            topLeadingRadius: cardCorner,
            bottomLeadingRadius: 0,
            bottomTrailingRadius: 0,
            topTrailingRadius: cardCorner,
            style: .continuous
        )
        .fill(CoolinarTheme.warmBackground)
        .shadow(
            color: .black.opacity(shadowAlpha),
            radius: 18,
            x: 0,
            y: 6
        )
        .padding(.horizontal, cardMargin)
    }
}

private struct HeroFloatingIconLayer: View {
    let model: ProductHeroScrollModel
    let product: Product
    let heroSize: CGFloat
    let dockedSize: CGFloat
    let viewWidth: CGFloat
    let heroBelowBarHeight: CGFloat
    let topVisualLead: CGFloat
    let targetCenterX: CGFloat
    let targetCenterY: CGFloat
    let isDark: Bool

    var body: some View {
        let progress = model.progress
        let pullDown = max(0, -model.scrollOffset)
        let scale = heroLerp(1.0, dockedSize / heroSize, progress)
        let heroCenterX = viewWidth / 2
        let heroCenterY = (heroBelowBarHeight - topVisualLead + pullDown) / 2
        let currentX = heroLerp(heroCenterX, targetCenterX, progress)
        let currentY = heroLerp(heroCenterY, targetCenterY, progress)
        let shadowAlpha = Double(heroLerp(isDark ? 0.40 : 0.16, 0.04, progress))

        ProductIconView(
            iconName: product.iconName,
            category: product.category,
            size: heroSize
        )
        .shadow(
            color: .black.opacity(shadowAlpha),
            radius: 16,
            x: 0,
            y: 8
        )
        .scaleEffect(scale)
        .position(x: currentX, y: currentY)
        .opacity(model.isIconDocked ? 0 : 1)
    }
}

private struct HeroNavBarBackdropLayer: View {
    let model: ProductHeroScrollModel

    var body: some View {
        CoolinarTheme.warmBackground
            .opacity(Double(min(max((model.progress - 0.55) / 0.45, 0), 1)))
    }
}

private struct HeroNavBarTitleView: View {
    let model: ProductHeroScrollModel
    let title: String

    var body: some View {
        let isVisible = model.isTitleInNavBar

        Text(title)
            .font(.headline)
            .foregroundStyle(.primary)
            .lineLimit(1)
            .opacity(isVisible ? 1 : 0)
            .animation(.easeInOut(duration: 0.18), value: isVisible)
    }
}

private struct OptionalCoolinarBackButton: ViewModifier {
    let isEnabled: Bool

    func body(content: Content) -> some View {
        if isEnabled {
            content.coolinarBackButton()
        } else {
            content
        }
    }
}

extension ProductHeroShellView where Subtitle == ProductCategorySubtitleBadge {
    init(
        product: Product,
        showBackButton: Bool = true,
        scrollToTarget: AnyHashable? = nil,
        onContentHeightChange: ((CGFloat) -> Void)? = nil,
        onScrollMetricsChange: ((CGFloat, CGFloat) -> Void)? = nil,
        @ViewBuilder content: @escaping (ProductAdaptivePalette, Bool, ScrollViewProxy) -> Content
    ) {
        self.init(
            product: product,
            showBackButton: showBackButton,
            scrollToTarget: scrollToTarget,
            onContentHeightChange: onContentHeightChange,
            onScrollMetricsChange: onScrollMetricsChange,
            subtitle: { palette in
                ProductCategorySubtitleBadge(
                    title: product.category.localizedTitle,
                    palette: palette
                )
            },
            content: content
        )
    }
}
