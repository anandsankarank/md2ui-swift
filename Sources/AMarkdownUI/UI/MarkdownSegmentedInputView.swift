//
//  MarkdownSegmentedInputView.swift
//  MarkdownUI
//
import SwiftUI

/// Pure functional SwiftUI view for segmented / option selection.
/// Strictly contains NO decoration, borders, error chrome, picker styles, or custom container padding.
/// All visual presentation (segmented, chip, menu/dropdown, or custom app style) is delegated to the Style layer.
public struct MarkdownSegmentedInputView: View {
    public let config: SegmentedConfig
    public let style: MarkdownInput.InputStyle
    @Binding public var selection: String

    public init(
        config: SegmentedConfig,
        style: MarkdownInput.InputStyle = .default,
        selection: Binding<String>
    ) {
        self.config = config
        self.style = style
        self._selection = selection
    }

    public var body: some View {
        MarkdownSegmentedPresentationView(
            configuration: MarkdownSegmentedConfiguration(
                options: config.options,
                selection: $selection,
                style: style
            )
        )
    }
}
