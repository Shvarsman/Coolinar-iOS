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

/// Единая Hero-оболочка экрана продукта с адаптивным фоном под цвет иконки,
/// плавающей карточкой, морфингом иконки в правый слот шапки и непрозрачной
/// подложкой навбара при раскрытии.
struct ProductHeroShellView<Subtitle: View, Content: View>: View {
    let product: Product
    var showBackButton: Bool = true
    var scrollToTarget: AnyHashable? = nil
    var onContentHeightChange: ((CGFloat) -> Void)? = nil
    var onScrollMetricsChange: ((CGFloat, CGFloat) -> Void)? = nil
    @ViewBuilder let subtitle: (ProductAdaptivePalette) -> Subtitle
    @ViewBuilder let content: (ProductAdaptivePalette, CGFloat, ScrollViewProxy) -> Content

    @Environment(\.colorScheme) private var colorScheme
    @State private var scrollOffset: CGFloat = 0
    @State private var inlineIconFrame: CGRect = .zero
    @State private var lastExpandDistance: CGFloat = 236

    private var adaptivePalette: ProductAdaptivePalette {
        ProductAdaptiveColor.palette(iconName: product.iconName, category: product.category)
    }

    private var isTitleInNavBar: Bool {
        scrollOffset >= lastExpandDistance + 36
    }

    private func lerp(_ a: CGFloat, _ b: CGFloat, _ t: CGFloat) -> CGFloat {
        a + (b - a) * t
    }

    var body: some View {
        let palette = adaptivePalette

        GeometryReader { geo in
            let topBarHeight = max(0, geo.frame(in: .global).minY)
            let fullHeight = topBarHeight + geo.size.height
            let heroBelowBarHeight = max(236, geo.size.height * 0.32)
            let topVisualLead = min(48, topBarHeight * 0.44)
            let expandDistance = max(140, heroBelowBarHeight)
            let pullDown = max(0, -scrollOffset)
            let progress = min(max(scrollOffset / expandDistance, 0), 1)
            let isIconDocked = progress >= 0.99
            let cardMargin = lerp(14, 0, progress)
            let cardCorner = lerp(30, 0, progress)
            let iconStartSize: CGFloat = 144
            let iconEndSize: CGFloat = 52
            let currentIconSize = lerp(iconStartSize, iconEndSize, progress)
            let heroCenterX = geo.size.width / 2
            let heroCenterY = (heroBelowBarHeight - topVisualLead + pullDown) / 2
            let targetCenterX = geo.size.width - 16 - iconEndSize / 2
            let targetCenterY: CGFloat = inlineIconFrame.midY > 0
                ? inlineIconFrame.midY
                : (10 + iconEndSize / 2)
            let currentIconX = lerp(heroCenterX, targetCenterX, progress)
            let currentIconY = lerp(heroCenterY, targetCenterY, progress)
            let backdropOpacity = Double(max(0, 1 - progress * 1.15))
            let navBarBackdropOpacity = Double(min(max((progress - 0.55) / 0.45, 0), 1))

            ZStack(alignment: .top) {
                CoolinarTheme.warmBackground
                    .frame(width: geo.size.width, height: fullHeight)
                    .offset(y: -topBarHeight)
                    .allowsHitTesting(false)
                    .zIndex(0)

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
                        .opacity(colorScheme == .dark ? 0.28 : 0.42)
                        .offset(y: -(fullHeight * 0.24))
                }
                .frame(width: geo.size.width, height: fullHeight)
                .offset(y: -topBarHeight)
                .opacity(backdropOpacity)
                .allowsHitTesting(false)
                .zIndex(0)

                ScrollViewReader { scrollProxy in
                    ScrollView {
                        VStack(spacing: 0) {
                            Color.clear
                                .frame(height: heroBelowBarHeight)

                            VStack(spacing: 14) {
                                Capsule()
                                    .fill(Color.primary.opacity(0.18))
                                    .frame(width: 38, height: 4.5)
                                    .padding(.top, 8)
                                    .padding(.bottom, 2)
                                    .opacity(Double(max(0, 1 - progress * 1.4)))
                                    .frame(height: progress > 0.9 ? 0 : nil)
                                    .clipped()
                                    .contentShape(Rectangle())
                                    .onTapGesture {
                                        withAnimation(.spring(response: 0.38, dampingFraction: 0.84)) {
                                            scrollProxy.scrollTo("productHero.cardTop", anchor: .top)
                                        }
                                    }

                                HStack(alignment: .center, spacing: 12) {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(product.name)
                                            .font(.title3.weight(.bold))
                                            .foregroundStyle(.primary)
                                            .multilineTextAlignment(.leading)
                                            .fixedSize(horizontal: false, vertical: true)

                                        subtitle(palette)
                                    }

                                    Spacer(minLength: 8)

                                    ProductIconView(
                                        iconName: product.iconName,
                                        category: product.category,
                                        size: iconEndSize
                                    )
                                    .opacity(isIconDocked ? 1 : 0)
                                    .frame(width: iconEndSize, height: iconEndSize)
                                    .onGeometryChange(for: CGRect.self) { proxy in
                                        proxy.frame(in: .named("productHeroSpace"))
                                    } action: { newFrame in
                                        inlineIconFrame = newFrame
                                    }
                                }
                                .padding(.top, lerp(0, 8, progress))
                                .id("productHero.cardTop")

                                content(palette, progress, scrollProxy)
                            }
                            .padding(.horizontal, 16)
                            .padding(.bottom, 40)
                            .background(
                                CoolinarTheme.warmBackground,
                                in: UnevenRoundedRectangle(
                                    topLeadingRadius: cardCorner,
                                    bottomLeadingRadius: cardCorner,
                                    bottomTrailingRadius: cardCorner,
                                    topTrailingRadius: cardCorner,
                                    style: .continuous
                                )
                            )
                            .shadow(
                                color: .black.opacity(Double((1 - progress) * (colorScheme == .dark ? 0.35 : 0.10))),
                                radius: lerp(22, 0, progress),
                                x: 0,
                                y: lerp(8, 0, progress)
                            )
                            .padding(.horizontal, cardMargin)
                            .padding(.bottom, lerp(24, 0, progress))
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
                        scrollOffset = newOffset
                        onScrollMetricsChange?(newOffset, lastExpandDistance)
                    }
                    .onChange(of: expandDistance, initial: true) { _, newDist in
                        lastExpandDistance = newDist
                        onScrollMetricsChange?(scrollOffset, newDist)
                    }
                    .onChange(of: scrollToTarget) { _, target in
                        guard let target else { return }
                        Task {
                            try? await Task.sleep(for: .milliseconds(180))
                            withAnimation(.easeOut(duration: 0.25)) {
                                scrollProxy.scrollTo(target, anchor: .center)
                            }
                        }
                    }
                }
                .frame(width: geo.size.width, height: geo.size.height, alignment: .top)
                .clipped()
                .zIndex(1)

                if !isIconDocked {
                    ProductIconView(
                        iconName: product.iconName,
                        category: product.category,
                        size: currentIconSize
                    )
                    .shadow(
                        color: .black.opacity(Double(lerp(colorScheme == .dark ? 0.40 : 0.16, 0.04, progress))),
                        radius: lerp(20, 4, progress),
                        x: 0,
                        y: lerp(10, 2, progress)
                    )
                    .position(x: currentIconX, y: currentIconY)
                    .allowsHitTesting(false)
                    .zIndex(2)
                }

                CoolinarTheme.warmBackground
                    .frame(width: geo.size.width, height: topBarHeight)
                    .offset(y: -topBarHeight)
                    .opacity(navBarBackdropOpacity)
                    .allowsHitTesting(false)
                    .zIndex(3)
            }
            .coordinateSpace(name: "productHeroSpace")
        }
        .ignoresSafeArea(edges: .bottom)
        .background(CoolinarTheme.warmBackground)
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .modifier(OptionalCoolinarBackButton(isEnabled: showBackButton))
        .toolbar {
            ToolbarItem(placement: .principal) {
                Text(product.name)
                    .font(.headline)
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .opacity(isTitleInNavBar ? 1 : 0)
                    .animation(.easeInOut(duration: 0.18), value: isTitleInNavBar)
            }
        }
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
        @ViewBuilder content: @escaping (ProductAdaptivePalette, CGFloat, ScrollViewProxy) -> Content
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
