//
//  MarkdownListItemStyle.swift
//  MarkdownUI
//

import SwiftUI

struct MarkdownListItemStyle: ViewModifier {
    let depth: Int
    let index: Int?
    let children: AnyView?

    func body(content: Content) -> some View {
        Group {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                markerView
                content
            }
            if let children {
                children.markdownPadding(.leading, 16)

            }
        }
        .markdownListBlock(type: index != nil ? .ordered: .unordered)
    }

    @ViewBuilder
    private var markerView: some View {
        if let index {
            Text(orderedMarker(depth: depth, index: index))
                .foregroundStyle(.primary)
                .frame(minWidth: 20, alignment: .trailing)
        } else {
            Image(systemName: unorderedSymbol(depth: depth))
                .font(.system(size: 7, weight: .bold))
                .foregroundStyle(.primary)
                // Center the symbol at the cap-height midpoint (~6pt above the baseline in SF Pro body)
                .alignmentGuide(.firstTextBaseline) { d in d[VerticalAlignment.center] + 6 }
                .accessibilityHidden(true)
        }
    }

    private func orderedMarker(depth: Int, index: Int) -> String {
        switch depth % 3 {
        case 0:  return "\(index)."
        case 1:  return "\(romanNumeral(index))."
        default: return "\(alphabeticMarker(index))."
        }
    }

    private func unorderedSymbol(depth: Int) -> String {
        switch depth % 3 {
        case 0:  return "circle.fill"
        case 1:  return "circle"
        default: return "square.fill"
        }
    }
}

extension View {
    /// Applies the default list-item decoration (marker + optional nested children indent).
    /// Call this inside a custom `.markdownBlockStyle` closure or your own `ViewModifier`
    /// to build on top of the default rendering while changing only what you need.
    public func markdownListItem(depth: Int, index: Int?, children: AnyView?) -> some View {
        self.modifier(MarkdownListItemStyle(depth: depth, index: index, children: children))
    }
}

private func romanNumeral(_ n: Int) -> String {
    let values  = [1000, 900, 500, 400, 100, 90, 50, 40, 10, 9, 5, 4, 1]
    let symbols = ["m","cm","d","cd","c","xc","l","xl","x","ix","v","iv","i"]
    var result = ""
    var remaining = max(n, 1)
    for (value, symbol) in zip(values, symbols) {
        while remaining >= value {
            result += symbol
            remaining -= value
        }
    }
    return result
}

private func alphabeticMarker(_ n: Int) -> String {
    let letters = "abcdefghijklmnopqrstuvwxyz"
    let i = (n - 1) % 26
    return String(letters[letters.index(letters.startIndex, offsetBy: i)])
}
