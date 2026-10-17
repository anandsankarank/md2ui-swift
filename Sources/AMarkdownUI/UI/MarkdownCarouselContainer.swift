//
//  MarkdownCarouselContainer.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 9/7/26.
//

import SwiftUI

private struct ContainerWidthPreferenceKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        let next = nextValue()
        if next > 0 { value = next }
    }
}

private struct CarouselScrollOffsetPreferenceKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = nextValue()
    }
}

struct MarkdownCarouselContainer<Content: View>: View {
    let spacing: CGFloat
    var customConfig: MarkdownCarouselConfiguration? = nil
    var customItemCount: Int? = nil
    @ViewBuilder let content: () -> Content

    @Environment(\.markdownCarouselConfiguration) private var config
    @Environment(\.markdownGroupItemCount) private var itemCount
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.markdownColorPalette) private var colorPalette
    @Environment(\.markdownSizePalette) private var sizePalette

    private var effectiveConfig: MarkdownCarouselConfiguration { customConfig ?? config }
    private var effectiveItemCount: Int { customItemCount ?? itemCount }

    @State private var activeIndex: Int = 0
    @State private var containerWidth: CGFloat = 0

    init(
        spacing: CGFloat = 16,
        config: MarkdownCarouselConfiguration? = nil,
        itemCount: Int? = nil,
        initialActiveIndex: Int = 0,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.spacing = spacing
        self.customConfig = config
        self.customItemCount = itemCount
        self._activeIndex = State(initialValue: initialActiveIndex)
        self.content = content
    }

    var body: some View {
        ScrollViewReader { proxy in
            VStack(alignment: .center, spacing: 12) {
                ZStack(alignment: .center) {
                    scrollViewBody

                    // Optional navigation arrow controls
                    if effectiveConfig.showsControls && effectiveItemCount > 1 {
                        navigationControls(proxy: proxy)
                    }
                }

                // Optional page indicator dots
                if effectiveConfig.showsIndicators && effectiveItemCount > 1 {
                    indicatorBar(proxy: proxy)
                }
            }
            .background(
                GeometryReader { geo in
                    Color.clear
                        .preference(key: ContainerWidthPreferenceKey.self, value: geo.size.width)
                }
            )
            .onPreferenceChange(ContainerWidthPreferenceKey.self) { width in
                if width > 0 {
                    containerWidth = width
                }
            }
            .onPreferenceChange(CarouselScrollOffsetPreferenceKey.self) { minX in
                updateActiveIndexFromScrollOffset(-minX)
            }
            .task(id: effectiveConfig.autoScrollInterval) {
                guard let interval = effectiveConfig.autoScrollInterval, interval > 0, effectiveItemCount > 1 else { return }
                while !Task.isCancelled {
                    try? await Task.sleep(nanoseconds: UInt64(interval * 1_000_000_000))
                    if Task.isCancelled { break }
                    let next = (activeIndex + 1) % effectiveItemCount
                    withAnimation(.easeInOut(duration: 0.35)) {
                        activeIndex = next
                        proxy.scrollTo(next, anchor: .center)
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var scrollViewBody: some View {
        let isRegular = sizeClass == .regular
        let layoutView = MarkdownCarouselLayout(
            spacing: spacing,
            itemWidthRatio: effectiveConfig.itemWidthRatio,
            regularWidth: effectiveConfig.regularWidth,
            isRegularSizeClass: isRegular,
            containerWidth: containerWidth > 0 ? containerWidth : nil
        ) {
            content()
        }

        if #available(iOS 18.0, macOS 15.0, *) {
            ScrollView(.horizontal, showsIndicators: false) {
                layoutView
            }
            .coordinateSpace(name: "MarkdownCarouselScroll")
            .onScrollGeometryChange(for: CGFloat.self) { geo in
                geo.contentOffset.x
            } action: { _, newOffset in
                updateActiveIndexFromScrollOffset(newOffset)
            }
        } else {
            let trackedLayout = layoutView
                .background(
                    GeometryReader { geo in
                        Color.clear.preference(
                            key: CarouselScrollOffsetPreferenceKey.self,
                            value: geo.frame(in: .named("MarkdownCarouselScroll")).minX
                        )
                    }
                )

            ScrollView(.horizontal, showsIndicators: false) {
                trackedLayout
            }
            .coordinateSpace(name: "MarkdownCarouselScroll")
        }
    }

    func updateActiveIndexFromScrollOffset(_ scrollOffset: CGFloat) {
        guard effectiveItemCount > 1 else { return }
        let effectiveWidth = containerWidth > 0 ? containerWidth : 320
        let isRegular = sizeClass == .regular
        let layout = MarkdownCarouselLayout(
            spacing: spacing,
            itemWidthRatio: effectiveConfig.itemWidthRatio,
            regularWidth: effectiveConfig.regularWidth,
            isRegularSizeClass: isRegular,
            containerWidth: effectiveWidth
        )
        let itemW = layout.resolveItemWidth(availableWidth: effectiveWidth, count: effectiveItemCount)
        let itemPitch = itemW + spacing
        guard itemPitch > 0 else { return }

        let viewportCenter = scrollOffset + (effectiveWidth / 2)
        let rawIndex = Int(round((viewportCenter - (itemW / 2)) / itemPitch))
        let clampedIndex = max(0, min(effectiveItemCount - 1, rawIndex))

        if clampedIndex != activeIndex {
            withAnimation(.easeInOut(duration: 0.2)) {
                activeIndex = clampedIndex
            }
        }
    }

    func navigatePrevious(proxy: ScrollViewProxy? = nil) {
        if activeIndex > 0 {
            let next = activeIndex - 1
            withAnimation(.easeInOut(duration: 0.35)) {
                activeIndex = next
                proxy?.scrollTo(next, anchor: .center)
            }
        } else if effectiveConfig.loop {
            let next = effectiveItemCount - 1
            withAnimation(.easeInOut(duration: 0.35)) {
                activeIndex = next
                proxy?.scrollTo(next, anchor: .center)
            }
        }
    }

    func navigateNext(proxy: ScrollViewProxy? = nil) {
        if activeIndex < effectiveItemCount - 1 {
            let next = activeIndex + 1
            withAnimation(.easeInOut(duration: 0.35)) {
                activeIndex = next
                proxy?.scrollTo(next, anchor: .center)
            }
        } else if effectiveConfig.loop {
            let next = 0
            withAnimation(.easeInOut(duration: 0.35)) {
                activeIndex = next
                proxy?.scrollTo(next, anchor: .center)
            }
        }
    }

    func selectIndicator(at index: Int, proxy: ScrollViewProxy? = nil) {
        withAnimation(.easeInOut(duration: 0.35)) {
            activeIndex = index
            proxy?.scrollTo(index, anchor: .center)
        }
    }

    @ViewBuilder
    private func navigationControls(proxy: ScrollViewProxy) -> some View {
        HStack {
            Button {
                navigatePrevious(proxy: proxy)
            } label: {
                Image(systemName: "chevron.left")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(.primary)
                    .frame(width: 32, height: 32)
                    .background(.ultraThinMaterial)
                    .clipShape(Circle())
                    .shadow(color: .black.opacity(0.15), radius: 4, x: 0, y: 2)
            }
            .buttonStyle(.plain)
            .opacity((activeIndex > 0 || effectiveConfig.loop) ? 1.0 : 0.3)
            .disabled(activeIndex == 0 && !effectiveConfig.loop)

            Spacer()

            Button {
                navigateNext(proxy: proxy)
            } label: {
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(.primary)
                    .frame(width: 32, height: 32)
                    .background(.ultraThinMaterial)
                    .clipShape(Circle())
                    .shadow(color: .black.opacity(0.15), radius: 4, x: 0, y: 2)
            }
            .buttonStyle(.plain)
            .opacity((activeIndex < effectiveItemCount - 1 || effectiveConfig.loop) ? 1.0 : 0.3)
            .disabled(activeIndex == effectiveItemCount - 1 && !effectiveConfig.loop)
        }
        .padding(.horizontal, 8)
    }

    @ViewBuilder
    private func indicatorBar(proxy: ScrollViewProxy) -> some View {
        HStack(spacing: 6) {
            ForEach(0..<max(0, effectiveItemCount), id: \.self) { index in
                Button {
                    selectIndicator(at: index, proxy: proxy)
                } label: {
                    indicatorDot(for: index)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.top, 4)
    }

    @ViewBuilder
    private func indicatorDot(for index: Int) -> some View {
        if index == activeIndex {
            Capsule()
                .fill(colorPalette.color(for: .accent))
                .frame(width: 20, height: 6)
        } else {
            Circle()
                .fill(Color.secondary.opacity(0.35))
                .frame(width: 6, height: 6)
        }
    }
}
