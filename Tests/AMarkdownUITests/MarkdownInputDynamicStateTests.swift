//
//  MarkdownInputDynamicStateTests.swift
//  MarkdownUI
//
import Testing
import SwiftUI
@testable import AMarkdownUI

#if canImport(AppKit) && !targetEnvironment(macCatalyst)
import AppKit
#else
import UIKit
#endif

@Suite("Dynamic Input Enable/Disable & State Change Tests")
struct MarkdownInputDynamicStateTests {

    @MainActor
    private func parseBlocks(_ markdown: String) -> [ParsedBlockType] {
        let parser = MarkdownSAXParser(markdown: markdown)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()
        return accumulator.UIBlocks
    }

    @MainActor
    private func render<V: View>(_ view: V) -> Bool {
        #if canImport(AppKit) && !targetEnvironment(macCatalyst)
        let hosting = NSHostingView(rootView: view.frame(width: 400, height: 400))
        hosting.frame = CGRect(x: 0, y: 0, width: 400, height: 400)
        hosting.layout()
        return true
        #else
        let hosting = UIHostingController(rootView: view.frame(width: 400, height: 400))
        hosting.view.frame = CGRect(x: 0, y: 0, width: 400, height: 400)
        hosting.view.layoutIfNeeded()
        return true
        #endif
    }

    @Test("Shorthand disabled condition parsing")
    @MainActor
    func testShorthandDisabledConditionParsing() {
        let markdown = """
        ??? licenseNumber "License Number" disabled:!hasLicense
        """
        let blocks = parseBlocks(markdown)
        var found = false
        for block in blocks {
            if case .input(let input, _) = block, input.id.lowercased() == "licensenumber" {
                found = true
                #expect(input.disabledCondition == .not(.truthy("hasLicense")))
                
                // When hasLicense is false or missing -> !hasLicense is true -> effectively disabled
                #expect(input.isEffectivelyDisabled(state: [:]) == true)
                #expect(input.isEffectivelyDisabled(state: ["hasLicense": .bool(false)]) == true)
                
                // When hasLicense is true -> !hasLicense is false -> effectively enabled
                #expect(input.isEffectivelyDisabled(state: ["hasLicense": .bool(true)]) == false)
            }
        }
        #expect(found)
    }

    @Test("Multi-line disabled parsing")
    @MainActor
    func testMultilineDisabledParsing() {
        let markdown = """
        ??? studentId
        label: Student ID
        disabled: age >= 30
        ???
        """
        let blocks = parseBlocks(markdown)
        var foundStudent = false
        for block in blocks {
            if case .input(let input, _) = block, input.id.lowercased() == "studentid" {
                foundStudent = true
                #expect(input.disabledCondition == .numericGTE(field: "age", rhs: "30"))
                
                #expect(input.isEffectivelyDisabled(state: ["age": .number(20)]) == false)
                #expect(input.isEffectivelyDisabled(state: ["age": .number(30)]) == true)
                #expect(input.isEffectivelyDisabled(state: ["age": .number(35)]) == true)
            }
        }
        #expect(foundStudent)
    }

    @Test("Static disabled flag takes absolute precedence")
    @MainActor
    func testStaticDisabledTakesPrecedence() {
        let input = MarkdownInput(
            id: "test",
            typeOf: .text(TextConfig(widget: .text(valueType: .string, isSecure: false, inputMask: nil), placeholder: nil)),
            isDisabled: true,
            disabledCondition: .not(.truthy("alwaysTrue"))
        )
        // isDisabled=true forces it disabled regardless of dynamic condition
        #expect(input.isEffectivelyDisabled(state: ["alwaysTrue": .bool(true)]) == true)
        #expect(input.isEffectivelyDisabled(state: ["alwaysTrue": .bool(false)]) == true)
    }

    @Test("Interactive MarkdownView renders with driving license dependency")
    @MainActor
    func testMarkdownViewDrivingLicenseDependency() {
        let md = """
        ??? hasLicense "Do you have a driving license?" toggle
        ??? licenseNumber "Enter License Number" disabled:!hasLicense
        """
        var values: [String: MarkdownVariable] = [:]
        let view = MarkdownView(markdown: md)
            .environment(\.markdownValueById, Binding(get: { values }, set: { values = $0 }))

        #expect(render(view))

        // Set state to true
        values["hasLicense"] = .bool(true)
        #expect(render(view))
        #expect(values["hasLicense"]?.boolValue == true)
    }

    @Test("Disabled selections block user interaction")
    @MainActor
    func testDisabledSelectionsBlockTap() {
        let input = MarkdownInput(
            id: "optA",
            typeOf: .selections(group: "grp", style: .default),
            isDisabled: false,
            disabledCondition: .not(.truthy("allowSelection"))
        )
        var values: [String: MarkdownVariable] = [:]
        var errors: [String: String] = [:]

        let inputView = MarkdownInputView(input: input) { Text("Option A") }
        
        // When allowSelection is false/absent, selection tap must be blocked
        inputView.handleSelectionTap(
            values: Binding(get: { values }, set: { values = $0 }),
            inputErrors: Binding(get: { errors }, set: { errors = $0 })
        )
        #expect(values["grp"] == nil)

        // When allowSelection is true, selection tap proceeds
        values["allowSelection"] = .bool(true)
        inputView.handleSelectionTap(
            values: Binding(get: { values }, set: { values = $0 }),
            inputErrors: Binding(get: { errors }, set: { errors = $0 })
        )
        #expect(values["grp"]?.contains("optA") == true)
    }
}
