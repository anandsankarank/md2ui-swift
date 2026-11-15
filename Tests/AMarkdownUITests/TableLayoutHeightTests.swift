import Testing
import XCTest
import SwiftUI
@testable import AMarkdownUI

@Suite("Table Layout Height Tests")
@MainActor
struct TableLayoutHeightTests {
    @Test func testMarkdownViewTableRendering() {
        let markdown = """
        | Feature | Dialect Support | Rendering Engine |
        | :--- | :---: | :--- |
        | **Inline Formatting** | CommonMark + GFM | Native AttributedString |
        | **Grid & Flow** | Custom Extension | Swift 2024 Layout Protocol |
        | **Forms & Actions** | Custom Extension | Stateful SwiftUI Components |
        """

        let view = MarkdownView(markdown: markdown)
            .frame(width: 360)

        #if canImport(AppKit) && !targetEnvironment(macCatalyst)
        let host = NSHostingView(rootView: view)
        host.frame = CGRect(x: 0, y: 0, width: 360, height: 600)
        host.layout()
        print("MarkdownView table rendered successfully with size: \(host.fittingSize)")
        #elseif canImport(UIKit)
        let host = UIHostingController(rootView: view)
        host.view.frame = CGRect(x: 0, y: 0, width: 360, height: 600)
        host.view.layoutIfNeeded()
        #endif
    }

    @Test func testActualTableStylesHeights() {
        struct RowColHeightKey: PreferenceKey {
            static let defaultValue: [String: CGFloat] = [:]
            static func reduce(value: inout [String: CGFloat], nextValue: () -> [String: CGFloat]) {
                value.merge(nextValue(), uniquingKeysWith: { $1 })
            }
        }

        var heights: [String: CGFloat] = [:]

        @ViewBuilder
        func cell(text: String, isHeader: Bool, row: Int, col: Int, align: TextAlignment = .leading) -> some View {
            Text(text)
                .markdownTableCell(isHeader: isHeader, row: row, column: col, totalRows: 4, totalColumns: 3, alignment: align)
                .background(GeometryReader { geo in
                    Color.clear.preference(key: RowColHeightKey.self, value: ["r\(row)c\(col)": geo.size.height])
                })
        }

        let table = VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 0) {
                cell(text: "Feature", isHeader: true, row: 0, col: 0, align: .leading)
                cell(text: "Dialect Support", isHeader: true, row: 0, col: 1, align: .center)
                cell(text: "Rendering Engine", isHeader: true, row: 0, col: 2, align: .leading)
            }
            .markdownTableRow(isHeader: true, row: 0)

            HStack(alignment: .top, spacing: 0) {
                cell(text: "Inline Formatting", isHeader: false, row: 1, col: 0, align: .leading)
                cell(text: "Common-Mark + GFM", isHeader: false, row: 1, col: 1, align: .center)
                cell(text: "Native Attributed-String", isHeader: false, row: 1, col: 2, align: .leading)
            }
            .markdownTableRow(isHeader: false, row: 1)

            HStack(alignment: .top, spacing: 0) {
                cell(text: "Grid & Flow", isHeader: false, row: 2, col: 0, align: .leading)
                cell(text: "Custom Extension", isHeader: false, row: 2, col: 1, align: .center)
                cell(text: "Swift 2024 Layout Protocol", isHeader: false, row: 2, col: 2, align: .leading)
            }
            .markdownTableRow(isHeader: false, row: 2)

            HStack(alignment: .top, spacing: 0) {
                cell(text: "Forms & Actions", isHeader: false, row: 3, col: 0, align: .leading)
                cell(text: "Custom Extension", isHeader: false, row: 3, col: 1, align: .center)
                cell(text: "Stateful SwiftUI Components", isHeader: false, row: 3, col: 2, align: .leading)
            }
            .markdownTableRow(isHeader: false, row: 3)
        }
        .frame(width: 360)
        .markdownTable()
        .onPreferenceChange(RowColHeightKey.self) { heights = $0 }

        #if canImport(AppKit)
        let host = NSHostingView(rootView: table)
        host.frame = CGRect(x: 0, y: 0, width: 360, height: 600)
        host.layout()
        #elseif canImport(UIKit)
        let controller = UIHostingController(rootView: table)
        let window = UIWindow(frame: CGRect(x: 0, y: 0, width: 360, height: 600))
        window.rootViewController = controller
        window.makeKeyAndVisible()
        controller.view.layoutIfNeeded()
        #endif

        #expect(heights["r0c0"] != nil && heights["r0c0"] == heights["r0c1"])
        #expect(heights["r0c1"] == heights["r0c2"])
        #expect(heights["r1c0"] == heights["r1c1"])
        #expect(heights["r1c1"] == heights["r1c2"])
        #expect(heights["r2c0"] == heights["r2c1"])
        #expect(heights["r2c1"] == heights["r2c2"])
        #expect(heights["r3c0"] == heights["r3c1"])
        #expect(heights["r3c1"] == heights["r3c2"])
    }

    @Test func testLandscapeToPortraitAdaptiveReflow() {
        let markdown = """
        | Component | Role |
        | :--- | :--- |
        | MarkdownView | Root document renderer |
        | MarkdownFlowLayout | Horizontal wrap layout |
        | MarkdownCarousel | Equal-height paging |
        | MarkdownActionView | Button and trigger bridge |
        """

        let landscapeView = MarkdownView(markdown: markdown)
            .frame(width: 750)

        let portraitView = MarkdownView(markdown: markdown)
            .frame(width: 360)

        #if canImport(AppKit) && !targetEnvironment(macCatalyst)
        let landscapeHost = NSHostingView(rootView: landscapeView)
        landscapeHost.frame = CGRect(x: 0, y: 0, width: 750, height: 600)
        landscapeHost.layout()

        let portraitHost = NSHostingView(rootView: portraitView)
        portraitHost.frame = CGRect(x: 0, y: 0, width: 360, height: 600)
        portraitHost.layout()

        #expect(landscapeHost.fittingSize.width > 0)
        #expect(portraitHost.fittingSize.width > 0)
        #endif
    }

    @Test func testGuideTableFittingAndModeWeights() {
        let markdown = """
        | Component | Role | Customization Modifier |
        | :--- | :--- | :--- |
        | `MarkdownView` | Root document renderer | `.markdownBlockStyle(...)` |
        | `MarkdownFlowLayout` | Horizontal wrap layout | `.markdownGroupStyle(...)` |
        | `MarkdownCarousel` | Equal-height paging | `.markdownCarouselStyle(...)` |
        | `MarkdownActionView` | Button and trigger bridge | `.onMarkdownActionEvent(...)` |
        """

        let table = MarkdownTableView(
            headers: [AttributedString("Component"), AttributedString("Role"), AttributedString("Customization Modifier")],
            rows: [
                [AttributedString("`MarkdownView`"), AttributedString("Root document renderer"), AttributedString("`.markdownBlockStyle(...)`")],
                [AttributedString("`MarkdownFlowLayout`"), AttributedString("Horizontal wrap layout"), AttributedString("`.markdownGroupStyle(...)`")],
                [AttributedString("`MarkdownCarousel`"), AttributedString("Equal-height paging"), AttributedString("`.markdownCarouselStyle(...)`")],
                [AttributedString("`MarkdownActionView`"), AttributedString("Button and trigger bridge"), AttributedString("`.onMarkdownActionEvent(...)`")]
            ],
            alignments: [.leading, .leading, .leading]
        )
        let weights = table.calculateColumnWeights()
        let minFeasible = table.minimumFeasibleWidth(weights: weights)
        print("TABLE WEIGHTS: \(weights), MIN FEASIBLE: \(minFeasible)")
        #if canImport(UIKit)
        let font = UIFont.preferredFont(forTextStyle: .body)
        let charW = ("0" as NSString).size(withAttributes: [.font: font]).width
        print("UIKIT charW: \(charW)")
        #elseif canImport(AppKit)
        let font = NSFont.preferredFont(forTextStyle: .body)
        let charW = ("0" as NSString).size(withAttributes: [.font: font]).width
        print("APPKIT charW: \(charW)")
        #endif

        let view360 = MarkdownView(markdown: markdown).frame(width: 360)
        let view800 = MarkdownView(markdown: markdown).frame(width: 800)

        #if canImport(AppKit) && !targetEnvironment(macCatalyst)
        let host360 = NSHostingView(rootView: view360)
        host360.frame = CGRect(x: 0, y: 0, width: 360, height: 800)
        host360.layout()
        print("HOST 360 fittingSize: \(host360.fittingSize)")

        let host800 = NSHostingView(rootView: view800)
        host800.frame = CGRect(x: 0, y: 0, width: 800, height: 800)
        host800.layout()
        print("HOST 800 fittingSize: \(host800.fittingSize)")
        #endif

        // Test with LazyVStack and ScrollView exactly like SampleView
        let sampleLandscape = ScrollView {
            MarkdownView(markdown: markdown)
                .markdownPadding()
                .markdownLazyContent()
        }
        .frame(width: 852, height: 393)

        #if canImport(AppKit) && !targetEnvironment(macCatalyst)
        let hostSample = NSHostingView(rootView: sampleLandscape)
        hostSample.frame = CGRect(x: 0, y: 0, width: 852, height: 393)
        hostSample.layout()
        print("SAMPLE LANDSCAPE fittingSize: \(hostSample.fittingSize)")
        #endif
    }

    @Test func testConfigurableTableMinCharsAndCellPadding() {
        let markdown = """
        | Approach | What goes wrong |
        | :--- | :--- |
        | WebView | Slower to load and weak accessibility |
        | Custom JSON UI | Verbose and hard to maintain across apps |
        """

        let defaultView = MarkdownView(markdown: markdown)
            .frame(width: 320)

        let customizedView = MarkdownView(markdown: markdown)
            .markdownTableMinSingleLineChars(8)
            .markdownTableCellPadding(6)
            .frame(width: 320)

        #if canImport(AppKit) && !targetEnvironment(macCatalyst)
        let defaultHost = NSHostingView(rootView: defaultView)
        defaultHost.frame = CGRect(x: 0, y: 0, width: 320, height: 600)
        defaultHost.layout()

        let customHost = NSHostingView(rootView: customizedView)
        customHost.frame = CGRect(x: 0, y: 0, width: 320, height: 600)
        customHost.layout()

        #expect(defaultHost.fittingSize.width > 0)
        #expect(customHost.fittingSize.width > 0)
        #endif
    }
}
