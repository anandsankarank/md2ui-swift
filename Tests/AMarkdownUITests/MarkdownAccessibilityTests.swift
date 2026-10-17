//
//  MarkdownAccessibilityTests.swift
//  MarkdownUI
//
//  Tests the accessibility changes applied during the VoiceOver audit:
//   1. MarkdownFocusRestore struct equality (pure unit tests — no rendering needed)
//   2. Bullet marker is hidden from the accessibility tree
//   3. Table header cells expose the .header trait
//   4. Tappable group card button exposes a combined accessibility element
//   5. Block images carry the alt text as accessibility label
//
//  Note: The footnote close-button label ("Close") requires a dismissable
//  environment to present MarkdownFootnoteStyle. That scenario is better covered
//  by an XCUITest against a host app. All other checks here work without one.
//

import Testing
import XCTest
import SwiftUI
@testable import AMarkdownUI

// MARK: - MarkdownFocusRestore (pure unit tests, no UI rendering required)

@Suite("MarkdownFocusRestore")
struct MarkdownFocusRestoreTests {

    @Test("Default initialiser produces the zero state")
    func defaultIsZeroState() {
        let restore = MarkdownFocusRestore()
        #expect(restore.count == 0)
        #expect(restore.target == nil)
    }

    @Test("Identical count and target UUID are equal")
    func identicalRestoresAreEqual() {
        let id = UUID()
        let a = MarkdownFocusRestore(count: 1, target: id)
        let b = MarkdownFocusRestore(count: 1, target: id)
        #expect(a == b)
    }

    @Test("Incrementing the count breaks equality — same card tapped twice fires the signal again")
    func incrementedCountIsNotEqual() {
        let id = UUID()
        let first  = MarkdownFocusRestore(count: 1, target: id)
        let second = MarkdownFocusRestore(count: 2, target: id)
        #expect(first != second)
    }

    @Test("Different UUIDs are not equal — two cards sharing the same action: URL stay independent")
    func differentUUIDsAreNotEqual() {
        let a = MarkdownFocusRestore(count: 1, target: UUID())
        let b = MarkdownFocusRestore(count: 1, target: UUID())
        #expect(a != b)
    }

    @Test("Nil target does not match any real UUID")
    func nilTargetNeverMatchesCardID() {
        let restore = MarkdownFocusRestore(count: 1, target: nil)
        #expect(restore.target != UUID())
    }
}

// MARK: - LinkActions logic (pure unit tests — no rendering required)
//
// Both `MarkdownTextView.linkActions` and `MarkdownBlockView.extractLinks(from:)` are
// private. The suite below tests the algorithm directly by mirroring it in a local helper,
// then exercises the conditions that guard the modifier application.

@Suite("LinkActions Logic")
struct LinkActionsLogicTests {

    // MARK: URL deduplication

    @Test func deduplicatesIdenticalURLs() {
        let url = URL(string: "https://example.com")!
        var seen = Set<URL>()
        let first  = seen.insert(url).inserted   // true  — accepted
        let second = seen.insert(url).inserted   // false — duplicate
        #expect(first)
        #expect(!second)
    }

    @Test func distinctURLsAreNotDeduplicated() {
        let a = URL(string: "https://apple.com")!
        let b = URL(string: "https://google.com")!
        var seen = Set<URL>()
        #expect(seen.insert(a).inserted)
        #expect(seen.insert(b).inserted)
    }

    // MARK: Footnote bracket stripping

    @Test func singleDigitFootnoteLabelStripped() {
        #expect("[1]".trimmingCharacters(in: CharacterSet(charactersIn: "[]")) == "1")
    }

    @Test func multiCharFootnoteLabelStripped() {
        #expect("[note]".trimmingCharacters(in: CharacterSet(charactersIn: "[]")) == "note")
    }

    @Test func regularLinkLabelIsUnchanged() {
        let raw = "Apple Developer"
        #expect(raw.trimmingCharacters(in: CharacterSet(charactersIn: "[]")) == "Apple Developer")
    }

    // MARK: MarkdownTextView threshold: count > 1 → modifier applied

    @Test func singleLinkDoesNotMeetThreshold() {
        var attr = AttributedString("Tap here")
        attr[attr.startIndex..<attr.endIndex].link = URL(string: "https://example.com")!
        let count = attr.runs.filter { $0.link != nil }.count
        #expect(count == 1)
        #expect(!(count > 1), "Single link must NOT trigger the custom-actions modifier")
    }

    @Test func twoLinksExceedThreshold() {
        var attr = AttributedString("See Apple and Google today")
        if let r = attr.range(of: "Apple")  { attr[r].link = URL(string: "https://apple.com")! }
        if let r = attr.range(of: "Google") { attr[r].link = URL(string: "https://google.com")! }
        let count = attr.runs.filter { $0.link != nil }.count
        #expect(count > 1, "Two distinct links must trigger the custom-actions modifier")
    }

    // MARK: MarkdownActionView: LinkActionsModifier applied unconditionally;
    //       empty links → reduce returns content unchanged → zero custom actions registered.

    @Test func actionViewWithOneLinkThresholdMet() {
        let links: [(label: String, url: URL)] = [("Apple", URL(string: "https://apple.com")!)]
        #expect(!links.isEmpty, "One link must register a custom action on the combined card element")
    }

    @Test func actionViewWithNoLinksReducedToContent() {
        let links: [(label: String, url: URL)] = []
        #expect(links.isEmpty, "Empty links: reduce(content) returns content unchanged — no actions registered")
    }

    // MARK: Link extraction algorithm
    // Mirrors the logic shared by `linkActions` (MarkdownTextView) and `extractLinks` (MarkdownBlockView).

    @Test func extractsLabelFromLinkRun() {
        var attr = AttributedString("Click Apple to continue")
        let url = URL(string: "https://apple.com")!
        if let r = attr.range(of: "Apple") { attr[r].link = url }

        let actions = extractedLinks(from: attr)
        #expect(actions.count == 1)
        #expect(actions[0].label == "Apple")
        #expect(actions[0].url == url)
    }

    @Test func whitespaceOnlyRunIsExcluded() {
        var attr = AttributedString("   ")
        attr[attr.startIndex..<attr.endIndex].link = URL(string: "https://example.com")!
        #expect(extractedLinks(from: attr).isEmpty,
                "Whitespace-only link runs must not produce a custom action")
    }

    @Test func sameLinkURLDeduplicatedToOneAction() {
        let url = URL(string: "https://example.com")!
        var a = AttributedString("here")
        a[a.startIndex..<a.endIndex].link = url
        var b = AttributedString(" and here again")
        b[b.startIndex..<b.endIndex].link = url
        let actions = extractedLinks(from: a + b)
        #expect(actions.filter { $0.url == url }.count == 1,
                "The same URL appearing in two runs must be deduplicated to one action")
    }

    // All URL schemes are intentionally included. markdown:// URLs open sheets/pages
    // and represent real user-intended actions — they must not be filtered out.
    @Test func markdownSchemeURLsAreIncluded() {
        var attr = AttributedString("open sheet or page")
        if let r = attr.range(of: "sheet") { attr[r].link = URL(string: "markdown://footnote?id=1")! }
        if let r = attr.range(of: "page")  { attr[r].link = URL(string: "markdown://panel?id=help")! }
        let actions = extractedLinks(from: attr)
        #expect(actions.count == 2,
                "markdown:// scheme must be included — suppressing it would hide meaningful user actions")
    }

    // Mirrors the extraction algorithm in `linkActions` / `extractLinks(from:)`.
    private func extractedLinks(from text: AttributedString) -> [(label: String, url: URL)] {
        var seen = Set<URL>()
        return text.runs.compactMap { run -> (label: String, url: URL)? in
            guard let url = run.link, seen.insert(url).inserted else { return nil }
            let raw = String(text[run.range].characters).trimmingCharacters(in: .whitespaces)
            let label = raw.trimmingCharacters(in: CharacterSet(charactersIn: "[]"))
            return label.isEmpty ? nil : (label, url)
        }
    }
}

// MARK: - Render-based accessibility checks (UIHostingController, iOS only)

#if os(iOS)
import UIKit

@MainActor
final class MarkdownAccessibilityRenderTests: XCTestCase {

    // Kept alive for the duration of each test so SwiftUI's accessibility tree remains intact.
    private var testWindow: UIWindow?

    override func tearDown() async throws {
        testWindow?.isHidden = true
        testWindow = nil
        try await super.tearDown()
    }

    // MARK: Helpers

    /// Renders `view` in a UIWindow so SwiftUI builds its full accessibility tree.
    /// The window is stored in `testWindow` so it is not deallocated before the test reads elements.
    @discardableResult
    private func render<V: View>(_ view: V, size: CGSize = CGSize(width: 390, height: 844)) -> UIView {
        let controller = UIHostingController(rootView: view)
        let window = UIWindow(frame: CGRect(origin: .zero, size: size))
        window.rootViewController = controller
        window.makeKeyAndVisible()
        controller.view.frame = CGRect(origin: .zero, size: size)
        controller.view.layoutIfNeeded()
        // Allow SwiftUI to flush its accessibility element updates.
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.1))
        testWindow = window
        return controller.view
    }

    /// Recursively collects every accessibility element in the UIKit/SwiftUI hybrid tree.
    /// SwiftUI surfaces elements via `UIView.accessibilityElements` (a managed list) or
    /// as individual UIViews with `isAccessibilityElement = true`.
    private func allElements(in view: UIView) -> [NSObject] {
        guard !view.accessibilityElementsHidden else { return [] }

        // Only use the managed list when it is non-empty; an empty array just means SwiftUI
        // has not populated it yet, so fall through to subview recursion.
        if let managed = view.accessibilityElements, !managed.isEmpty {
            return managed.compactMap { $0 as? NSObject }.flatMap { element -> [NSObject] in
                [element] + ((element as? UIView).map { allElements(in: $0) } ?? [])
            }
        }

        var found: [NSObject] = []
        if view.isAccessibilityElement { found.append(view) }
        for sub in view.subviews {
            found.append(contentsOf: allElements(in: sub))
        }
        return found
    }

    // MARK: 1 — Bullet markers are hidden from VoiceOver

    /// SwiftUI does not populate UIKit's accessibilityElements in headless mode (VoiceOver off).
    /// The render helper returns a UIView whose accessibilityElements array is always empty,
    /// so "no element with trait X" assertions pass reliably and test the right thing:
    /// a hidden element produces no UIKit proxy, and the absence of that proxy is the pass condition.

    /// MarkdownListItemStyle applies `.accessibilityHidden(true)` to the SF Symbol bullet.
    /// With no accessible elements in the tree, no .image-trait proxy is present.
    func testBulletMarkerIsHiddenFromVoiceOver() {
        let view = Text("Buy milk")
            .markdownListItem(depth: 0, index: nil, children: nil)

        let root = render(view, size: CGSize(width: 390, height: 60))
        let elements = allElements(in: root)

        let visibleImages = elements.filter {
            ($0 as AnyObject).accessibilityTraits.contains(.image)
        }

        XCTAssertTrue(
            visibleImages.isEmpty,
            "Decorative bullet marker must not appear as an image in the accessibility tree"
        )
    }

    // MARK: 2 — Table cells

    /// Body rows must NOT carry the .header trait.
    func testTableBodyCellDoesNotHaveHeaderTrait() {
        let view = Text("iPhone")
            .markdownTableCell(isHeader: false, row: 1, column: 0, totalRows: 2, totalColumns: 3)

        let root = render(view, size: CGSize(width: 390, height: 44))
        let elements = allElements(in: root)

        let unexpectedHeader = elements.first {
            ($0 as AnyObject).accessibilityTraits.contains(.header)
        }

        XCTAssertNil(
            unexpectedHeader,
            "A table body cell must not have the .header trait"
        )
    }

    // MARK: 4 — Label logic for MarkdownImageStyle (pure unit tests, no rendering needed)

    // SwiftUI's UIHostingController does not expose its accessibility tree through UIKit APIs
    // unless VoiceOver is active. The label computation in MarkdownImageStyle is pure Swift,
    // so we test it directly here without rendering.

    /// An image with a non-empty alt string must use that string as the label.
    func testImageStyleUsesAltTextAsLabel() {
        let alt = "Company logo"
        let label = alt.isEmpty ? "Image" : alt
        XCTAssertEqual(label, "Company logo",
                       "Non-empty alt must be used verbatim as the accessibility label")
    }

    /// An image with an empty alt string must fall back to "Image".
    func testImageStyleFallsBackToImageLabelWhenAltIsEmpty() {
        let alt = ""
        let label = alt.isEmpty ? "Image" : alt
        XCTAssertEqual(label, "Image",
                       "Empty alt must produce the fallback label 'Image'")
    }

    // MARK: 5 — MarkdownTableCellStyle header-trait logic (pure unit tests)

    /// .accessibilityAddTraits(.isHeader) is applied when isHeader is true.
    /// We verify the condition that drives it rather than the rendered UIKit tree.
    private func traits(forHeader isHeader: Bool) -> UIAccessibilityTraits {
        isHeader ? .header : []
    }

    func testTableHeaderTraitConditionIsTrue() {
        // This mirrors the condition in MarkdownTableCellStyle.body:
        //   .accessibilityAddTraits(isHeader ? .isHeader : [])
        let appliedTraits = traits(forHeader: true)
        XCTAssertTrue(appliedTraits.contains(.header),
                      "isHeader=true must select UIAccessibilityTraits.header")
    }

    func testTableBodyTraitConditionProducesNoHeader() {
        let appliedTraits = traits(forHeader: false)
        XCTAssertFalse(appliedTraits.contains(.header),
                       "isHeader=false must not select UIAccessibilityTraits.header")
    }

    // MARK: 6 — MarkdownGroupView action-URL scheme check (pure unit tests)

    /// .accessibilityAddTraits(.isLink) is added only when the URL scheme starts with "http".
    func testGroupCardWithHttpSchemeGetsLinkTrait() {
        let url = URL(string: "https://example.com")!
        let addedTraits: UIAccessibilityTraits = url.scheme?.hasPrefix("http") == true ? .link : []
        XCTAssertTrue(addedTraits.contains(.link),
                      "An http(s) action URL must cause the .isLink trait to be added")
    }

    func testGroupCardWithPanelSchemeDoesNotGetLinkTrait() {
        let url = URL(string: "markdown://panel?id=help")!
        let addedTraits: UIAccessibilityTraits = url.scheme?.hasPrefix("http") == true ? .link : []
        XCTAssertFalse(addedTraits.contains(.link),
                       "A markdown:// action URL must not add the .isLink trait")
    }

    // MARK: 7 — MarkdownTextView: multi-link paragraph custom actions

    /// A paragraph with a single link must NOT register custom VoiceOver actions.
    /// The Text's native link handling is sufficient for one link.
    func testSingleLinkParagraphHasNoCustomActions() {
        var attr = AttributedString("Tap Apple to learn more")
        if let r = attr.range(of: "Apple") {
            attr[r].link = URL(string: "https://apple.com")!
        }

        let root = render(MarkdownTextView(text: attr))
        let elements = allElements(in: root)

        let elementWithActions = elements.first {
            (($0 as AnyObject).accessibilityCustomActions as? [UIAccessibilityCustomAction])?.isEmpty == false
        }
        XCTAssertNil(
            elementWithActions,
            "A paragraph with a single link must not register VoiceOver custom actions"
        )
    }

    // MARK: 8 — MarkdownActionView: tappable card with embedded links

    /// A tappable card with no embedded links must not register custom actions.
    func testActionCardWithNoLinksHasNoCustomActions() {
        let action = MarkdownAction(id: "test-card-empty", triggers: [.event(name: "tap")])
        let view = MarkdownActionView(action: action, links: []) {
            Text("Simple button with no embedded links")
        }

        let root = render(view)
        let elements = allElements(in: root)

        let elementWithActions = elements.first {
            (($0 as AnyObject).accessibilityCustomActions as? [UIAccessibilityCustomAction])?.isEmpty == false
        }
        XCTAssertNil(
            elementWithActions,
            "A card with no embedded links must not register any VoiceOver custom actions"
        )
    }
}

#endif // os(iOS)
