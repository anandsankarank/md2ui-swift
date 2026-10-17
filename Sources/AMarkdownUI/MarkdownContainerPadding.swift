//
//  MarkdownContainerPadding.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 8/16/26.
//

import SwiftUI

// Environment key through which a container (e.g. a group card) advertises its internal padding
// so that an image with `bleed:true` can apply an equal negative inset to escape the padding.
private struct MarkdownContainerInsetKey: EnvironmentKey {
    static let defaultValue: EdgeInsets = .init()
}

extension EnvironmentValues {
    /// The edge insets applied by the nearest Markdown container.
    ///
    /// Images with `{bleed:true}` read this value and apply equal negative padding to escape
    /// the container edges. You only need to set this manually if you apply a **custom padding**
    /// in a `markdownBlockStyle` override — in that case pair it with `markdownPadding`
    /// so the bleed amount stays in sync with the actual padding.
    public var markdownContainerInset: EdgeInsets {
        get { self[MarkdownContainerInsetKey.self] }
        set { self[MarkdownContainerInsetKey.self] = newValue }
    }
}

extension View {
    /// Applies uniform padding and registers it as the container inset so that child images
    /// with `{bleed:true}` know exactly how far to expand to reach the container edges.
    ///
    /// Use this instead of plain `.padding()` wherever you want `bleed:true` images to work.
    public func markdownPadding(_ amount: CGFloat = 16) -> some View {
        let insets = EdgeInsets(top: amount, leading: amount, bottom: amount, trailing: amount)
        return self
            .environment(\.markdownContainerInset, insets)
            .padding(amount)
    }

    /// Applies padding to the specified edges and registers it as the container inset.
    public func markdownPadding(_ edges: Edge.Set, _ length: CGFloat? = nil) -> some View {
        let amount = length ?? 16
        var insets = EdgeInsets()
        if edges.contains(.leading)  { insets.leading  = amount }
        if edges.contains(.trailing) { insets.trailing = amount }
        if edges.contains(.top)      { insets.top      = amount }
        if edges.contains(.bottom)   { insets.bottom   = amount }
        return self
            .environment(\.markdownContainerInset, insets)
            .padding(edges, length)
    }

    /// Applies the given `EdgeInsets` as padding and registers them as the container inset.
    public func markdownPadding(_ insets: EdgeInsets) -> some View {
        return self
            .environment(\.markdownContainerInset, insets)
            .padding(insets)
    }

    /// Escapes the nearest Markdown container's padding on the specified edges by applying
    /// equal negative padding, so the view fills edge-to-edge within the container.
    ///
    /// Use this in a custom `markdownBlockStyle` override when you want to honour the
    /// `bleed` flag from `MarkdownGroup.bleed` or `MarkdownImageAttributes.bleed`:
    ///
    /// ```swift
    /// // Custom group style that respects bleed:
    /// .markdownBlockStyle { config in
    ///     guard case .group(let type) = config.type else { return nil }
    ///     return AnyView(
    ///         VStack { config.content }
    ///             .markdownPadding(20)
    ///             .background(Color.blue.opacity(0.1))
    ///             .clipShape(RoundedRectangle(cornerRadius: 16))
    ///             .markdownBleed(type.style == .hero) // bleed edge-to-edge for hero style
    ///     )
    /// }
    ///
    /// // Custom image style that respects bleed:
    /// .markdownBlockStyle { config in
    ///     guard case .image(let alt, _, let attributes) = config.type else { return nil }
    ///     return AnyView(
    ///         config.content
    ///             .resizable().scaledToFill()
    ///             .clipShape(RoundedRectangle(cornerRadius: 12))
    ///             .markdownBleed(attributes.bleed, edges: [.horizontal, .top])
    ///     )
    /// }
    /// ```
    ///
    /// - Parameters:
    ///   - bleed: When `false` the modifier is a no-op, so you can pass the flag directly.
    ///   - edges: Which edges to negate. Defaults to `.horizontal` (leading + trailing).
    ///            Pass `[.horizontal, .top]` for images that should also touch the top edge.
    public func markdownBleed(_ bleed: Bool, edges: Edge.Set = .horizontal) -> some View {
        self.modifier(MarkdownBleedModifier(bleed: bleed, edges: edges))
    }
}

private struct MarkdownBleedModifier: ViewModifier {
    let bleed: Bool
    let edges: Edge.Set
    @Environment(\.markdownContainerInset) private var inset

    func body(content: Content) -> some View {
        if bleed {
            content
                .padding(.leading,  edges.contains(.leading)  ? -inset.leading  : 0)
                .padding(.trailing, edges.contains(.trailing) ? -inset.trailing : 0)
                .padding(.top,      edges.contains(.top)      ? -inset.top      : 0)
                .padding(.bottom,   edges.contains(.bottom)   ? -inset.bottom   : 0)
                .markdownBleedLayout(true)
        } else {
            content
        }
    }
}
