//
//  MarkdownImageStyle.swift
//  MarkdownUI
//
import SwiftUI

struct MarkdownImageStyle: ViewModifier {
    let alt: String
    let attributes: MarkdownImageAttributes

    private var needsSquareAspect: Bool {
        attributes.shape == .circle || attributes.shape == .square
    }

    private var resolvedAbsoluteHeight: CGFloat? {
        if case .absolute(let h) = attributes.height { return h }
        if needsSquareAspect, case .absolute(let w) = attributes.width { return w }
        return nil
    }

    func body(content: Content) -> some View {
        buildSized(content)
            // Images bleed horizontally AND up into the top edge of their container.
            .markdownBleed(attributes.bleed, edges: [.horizontal, .top])
    }

    private func buildSized(_ content: Content) -> AnyView {
        let label = alt.isEmpty ? "Image" : alt
        let mode: ContentMode = (needsSquareAspect || attributes.bleed) ? .fill : .fit

        // FIX 1: Split aspect ratio into two steps.
        // Step A: Tell the content how to scale internally.
        let innerContent = content
            .aspectRatio(nil, contentMode: mode)
            .accessibilityLabel(label)

        // Step B: Define the bounding box so it never exceeds the parent container.
        let baseContent = innerContent
            .aspectRatio(needsSquareAspect ? 1 : nil, contentMode: .fit)

        // FIX 2: Constrain both width AND height in the default case.
        let framedContent: AnyView
        switch attributes.width {
        case .absolute(let w):
            framedContent = AnyView(baseContent.frame(width: w, height: resolvedAbsoluteHeight, alignment: .top))
        case .percentage(let p):
            framedContent = AnyView(PercentWidthLayout(percent: p, squareAspect: needsSquareAspect) { baseContent })
        case nil:
            if let h = resolvedAbsoluteHeight {
                framedContent = AnyView(
                    baseContent
                        .frame(maxWidth: .infinity, alignment: .top)
                        .frame(height: h, alignment: .top)
                )
            } else {
                // By adding maxHeight: .infinity, the frame is forced to respect
                // the parent's vertical limits rather than adopting the oversized child.
                framedContent = AnyView(
                    baseContent.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                )
            }
        }

        // FIX 3: Apply the clipping LAST so it perfectly matches the strictly constrained frame
        return applyClip(framedContent)
    }

    private func applyClip<V: View>(_ view: V) -> AnyView {
        switch attributes.shape {
        case .circle:   return AnyView(view.clipShape(Circle()))
        case .square:   return AnyView(view.clipShape(Rectangle()))
        case .rounded:  return AnyView(view.clipShape(RoundedRectangle(cornerRadius: 8)))
        case .original: return AnyView(view.clipped())
        }
    }
}

// Layout that constrains its single child to a percentage of the available container width.
// For square shapes (circle/square), the height matches the computed width so the crop is 1:1.
private struct PercentWidthLayout: Layout {
    let percent: CGFloat
    let squareAspect: Bool

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let subview = subviews.first else { return .zero }
        let available = proposal.width ?? 0
        let target = available * percent / 100
        if squareAspect {
            return CGSize(width: available, height: target)
        }
        let childSize = subview.sizeThatFits(ProposedViewSize(width: target, height: nil))
        return CGSize(width: available, height: childSize.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let subview = subviews.first else { return }
        let target = bounds.width * percent / 100
        let height: CGFloat = squareAspect
            ? target
            : subview.sizeThatFits(ProposedViewSize(width: target, height: nil)).height
        subview.place(at: bounds.origin, proposal: ProposedViewSize(width: target, height: height))
    }
}

extension View {
    /// Applies image decoration — shape clip, size constraints, and accessibility label.
    /// Call inside a custom `.markdownBlockStyle` closure to build on the defaults.
    public func markdownImage(alt: String, attributes: MarkdownImageAttributes = .default) -> some View {
        self.modifier(MarkdownImageStyle(alt: alt, attributes: attributes))
    }
}
