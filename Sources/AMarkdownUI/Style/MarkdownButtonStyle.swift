//
//  MarkdownButtonStyle.swift
//  MarkdownUI
//

import SwiftUI

struct MarkdownButtonStyle: ButtonStyle {
    let style: MarkdownAction.ActionStyle
    let full: Bool
    @Environment(\.markdownFillContainerHeight) private var fillContainerHeight
    @Environment(\.markdownIsDarkBackground) private var isDarkBackground
    @Environment(\.markdownLayoutContext) private var layoutContext
    @Environment(\.markdownFillContainerWidth) private var fillContainerWidth
    @Environment(\.redactionReasons) private var redactionReasons
    #if os(iOS) || os(tvOS) || os(visionOS)
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    #endif

    public init(style: MarkdownAction.ActionStyle, full: Bool = false) {
        self.style = style
        self.full = full
    }

    /// Autonomous width allocation:
    /// - In horizontal rows or flex flows: buttons always hug their content.
    /// - In uniform grids: buttons expand to fill the allocated grid cell column.
    /// - Ghost and plain actions: always hug content with leading alignment.
    /// - In auto (AdaptiveFlexLayout): managed dynamically via intrinsic measurement.
    /// - In cards, vertical stacks, or hero containers: expands to full container width.
    /// - At root document level: expands on compact screens (mobile), hugs content on wide displays.
    private var shouldFillWidth: Bool {
        if full || style == .chevron { return true }
        if layoutContext == .horizontal || layoutContext == .flex {
            return false
        }
        if layoutContext == .grid || layoutContext == .auto {
            return true
        }
        if style == .ghost || style == .plain {
            return false
        }
        if fillContainerWidth {
            return true
        }
        #if os(iOS) || os(tvOS) || os(visionOS)
        return horizontalSizeClass == .compact
        #else
        return false
        #endif
    }

    private var alignment: Alignment {
        switch style {
        case .ghost, .plain, .chevron:
            return .leading
        default:
            return .center
        }
    }

    private var horizontalPadding: CGFloat {
        if layoutContext == .horizontal {
            return style == .ghost ? 8 : 14
        }
        return style == .ghost ? 16 : 20
    }

    private var multilineAlignment: TextAlignment {
        switch style {
        case .ghost, .plain, .chevron:
            return .leading
        default:
            return .center
        }
    }

    func makeBody(configuration: Self.Configuration) -> some View {
        decorateBorder(style: style, isPressed: configuration.isPressed, full: shouldFillWidth) {
            configuration.label
                .lineLimit(nil)
                .multilineTextAlignment(multilineAlignment)
                .fixedSize(horizontal: false, vertical: true)
        }
        .contentShape(Rectangle())
        .layoutPriority(layoutContext == .horizontal ? 1 : 0)
    }

    @ViewBuilder
    func decorateBorder<Container: View>(
        style: MarkdownAction.ActionStyle,
        isPressed: Bool,
        full: Bool,
        container: () -> Container,
    ) -> some View {
        if redactionReasons.contains(.placeholder) {
            let placeholderFill = isDarkBackground ? Color.white.opacity(0.18) : Color.gray.opacity(0.35)
            container()
                .font(.body.weight(.medium))
                .padding(.horizontal, horizontalPadding).padding(.vertical, 12)
                .frame(maxWidth: full ? .infinity : nil, maxHeight: fillContainerHeight ? .infinity : nil, alignment: alignment)
                .background(Capsule().fill(placeholderFill))
        } else {
            switch style {
        case .primary:
            let bgFill: AnyShapeStyle = isDarkBackground
                ? AnyShapeStyle(isPressed ? Color.white.opacity(0.8) : Color.white)
                : AnyShapeStyle(isPressed ? Color.white : Color.black)
            let fgColor: Color = isDarkBackground
                ? (isPressed ? .black.opacity(0.8) : .black)
                : (isPressed ? .black : .white)
            container()
                .font(.body.weight(.medium))
                .lineLimit(1)
                .foregroundStyle(fgColor)
                .padding(.horizontal, horizontalPadding).padding(.vertical, 12)
                .frame(maxWidth: full ? .infinity : nil, maxHeight: fillContainerHeight ? .infinity : nil, alignment: alignment)
                .background(Capsule().fill(bgFill))
                .opacity(isPressed ? 0.75 : 1.0)
                .scaleEffect(isPressed ? 0.97 : 1.0)
                .animation(.easeOut(duration: 0.12), value: isPressed)
        case .secondary:
            let fgColor: Color = isDarkBackground ? .white : .primary
            let strokeColor: Color = isDarkBackground ? Color.white.opacity(0.5) : Color.primary.opacity(0.3)
            let bgFill: AnyShapeStyle = isPressed
                ? AnyShapeStyle(isDarkBackground ? Color.white.opacity(0.25) : Color.primary.opacity(0.1))
                : (isDarkBackground ? AnyShapeStyle(.ultraThinMaterial) : AnyShapeStyle(Color.clear))
            container()
                .font(.body.weight(.medium))
                .lineLimit(1)
                .foregroundStyle(fgColor)
                .padding(.horizontal, horizontalPadding)
                .padding(.vertical, 12)
                .frame(maxWidth: full ? .infinity : nil, maxHeight: fillContainerHeight ? .infinity : nil, alignment: alignment)
                .background(Capsule().fill(bgFill))
                .overlay(Capsule().stroke(strokeColor, lineWidth: 1.5))
                .opacity(isPressed ? 0.75 : 1.0)
                .scaleEffect(isPressed ? 0.97 : 1.0)
                .animation(.easeOut(duration: 0.12), value: isPressed)
            
        case .chevron:
            let fgColor: Color = isDarkBackground ? .white : .primary
            let chevronColor: Color = isDarkBackground ? Color.white.opacity(0.35) : Color.secondary.opacity(0.55)
            let pressBg: Color = isDarkBackground ? Color.white.opacity(0.12) : Color.black.opacity(0.06)

            HStack(spacing: 12) {
                container()
                    .font(.body)
                    .foregroundStyle(fgColor)
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(chevronColor)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .frame(minHeight: 48)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                Rectangle()
                    .fill(isPressed ? pressBg : Color.clear)
            )
            .contentShape(Rectangle())
            .animation(.easeOut(duration: 0.12), value: isPressed)

        case .ghost:
            let fgColor: Color = isDarkBackground ? .white : .primary
            container()
                .font(.body.weight(.medium))
                .lineLimit(1)
                .foregroundStyle(fgColor)
                .padding(.horizontal, horizontalPadding)
                .padding(.vertical, 8)
                .frame(maxWidth: full ? .infinity : nil, maxHeight: fillContainerHeight ? .infinity : nil, alignment: alignment)
                .contentShape(Rectangle())
                .opacity(isPressed ? 0.75 : 1.0)
                .scaleEffect(isPressed ? 0.97 : 1.0)
                .animation(.easeOut(duration: 0.12), value: isPressed)

        case .destructive:
            container()
                .font(.body.weight(.semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, horizontalPadding)
                .padding(.vertical, 12)
                .frame(maxWidth: full ? .infinity : nil, maxHeight: fillContainerHeight ? .infinity : nil, alignment: alignment)
                .background(Capsule().fill(Color.red))
                .opacity(isPressed ? 0.75 : 1.0)
                .scaleEffect(isPressed ? 0.97 : 1.0)
                .animation(.easeOut(duration: 0.12), value: isPressed)

        case .processing:
            let fgColor: Color = isDarkBackground ? .white : .primary
            let strokeColor: Color = isDarkBackground ? Color.white.opacity(0.45) : Color.primary.opacity(0.25)
            let bgFill: AnyShapeStyle = isDarkBackground
                ? AnyShapeStyle(Color.white.opacity(0.12))
                : AnyShapeStyle(Color.primary.opacity(0.06))
            HStack(spacing: 10) {
                ProgressView()
                    .controlSize(.small)
                container()
            }
            .font(.body.weight(.medium))
            .foregroundStyle(fgColor)
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .frame(maxWidth: full ? .infinity : nil, maxHeight: fillContainerHeight ? .infinity : nil, alignment: alignment)
            .background(Capsule().fill(bgFill))
            .overlay(Capsule().stroke(strokeColor, lineWidth: 1.5))
            .opacity(0.88)
            .scaleEffect(isPressed ? 0.98 : 1.0)
            .animation(.easeOut(duration: 0.12), value: isPressed)

        default:
            container()
                .font(.body)
                .frame(maxWidth: full ? .infinity : nil, maxHeight: fillContainerHeight ? .infinity : nil, alignment: alignment)
                .opacity(isPressed ? 0.75 : 1.0)
                .scaleEffect(isPressed ? 0.97 : 1.0)
                .animation(.easeOut(duration: 0.12), value: isPressed)
        }
        }
    }
}

extension View {
    public func markdownButton(style: MarkdownAction.ActionStyle, full: Bool = false) -> some View {
        self.buttonStyle(MarkdownButtonStyle(style: style, full: full))
    }
}
