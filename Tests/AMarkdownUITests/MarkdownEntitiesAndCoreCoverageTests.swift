//
//  MarkdownEntitiesAndCoreCoverageTests.swift
//  MarkdownUITests
//
//  Created by Anand Sankaran on 9/13/26.
//

import Testing
import Foundation
import SwiftUI
@testable import AMarkdownUI

@Suite("MarkdownUI Entities & Core Coverage Tests")
@MainActor
struct MarkdownEntitiesAndCoreCoverageTests {

    // MARK: - MarkdownVariable & Bindings Tests

    @Test func testMarkdownVariableAccessorsAndConversions() {
        // String
        var vStr = MarkdownVariable.string("hello")
        #expect(vStr.stringValue == "hello")
        #expect(vStr.displayValue == "hello")
        #expect(vStr.interpolationValue == "hello")
        #expect(vStr.doubleValue == nil)
        #expect(vStr.boolValue == true)
        #expect(vStr.countValue == 1)
        #expect(vStr.contains("hello") == true)
        #expect(vStr.contains("world") == false)

        vStr.assign("world")
        #expect(vStr.stringValue == "world")

        // Number (integer vs fractional)
        var vNumInt = MarkdownVariable.number(42.0)
        #expect(vNumInt.stringValue == "42")
        #expect(vNumInt.displayValue == "42")
        #expect(vNumInt.doubleValue == 42.0)
        #expect(vNumInt.boolValue == true)
        #expect(vNumInt.countValue == 1)

        vNumInt.assign("100")
        #expect(vNumInt.doubleValue == 100.0)

        let vNumFrac = MarkdownVariable.number(42.5)
        #expect(vNumFrac.stringValue == "42.5")

        let vNumZero = MarkdownVariable.number(0.0)
        #expect(vNumZero.boolValue == false)

        // Boolean
        var vBool = MarkdownVariable.bool(true)
        #expect(vBool.stringValue == "true")
        #expect(vBool.displayValue == "true")
        #expect(vBool.doubleValue == 1.0)
        #expect(vBool.boolValue == true)
        #expect(vBool.countValue == 1)

        vBool.toggle()
        #expect(vBool.boolValue == false)

        // Number toggle (0 -> 1 -> 0)
        var vNumZeroMut = MarkdownVariable.number(0)
        vNumZeroMut.toggle()
        #expect(vNumZeroMut == .number(1))
        vNumZeroMut.toggle()
        #expect(vNumZeroMut == .number(0))

        // String toggle ("0" -> "1" -> "0", "false" -> "true")
        var vStrFalse = MarkdownVariable.string("false")
        vStrFalse.toggle()
        #expect(vStrFalse == .string("true"))
        var vStrZero = MarkdownVariable.string("0")
        vStrZero.toggle()
        #expect(vStrZero == .string("1"))
        #expect(vBool.doubleValue == 0.0)

        vBool.assign("true")
        #expect(vBool.boolValue == true)

        vBool.assign("false")
        #expect(vBool.boolValue == false)

        // Date
        let now = Date()
        var vDate = MarkdownVariable.date(now)
        #expect(!vDate.stringValue.isEmpty)
        #expect(vDate.boolValue == true)
        #expect(vDate.doubleValue == nil)
        #expect(vDate.countValue == 1)

        let isoDateStr = "2026-01-01T12:00:00Z"
        vDate.assign(isoDateStr)
        #expect(vDate.stringValue.contains("2026-01-01"))

        // Array
        var vArr = MarkdownVariable.array(["apple", "banana"])
        #expect(vArr.stringValue == "apple,banana")
        #expect(vArr.displayValue == "apple, banana")
        #expect(vArr.interpolationValue == "[apple,banana]")
        #expect(vArr.countValue == 2)
        #expect(vArr.boolValue == true)
        #expect(vArr.contains("apple") == true)
        #expect(vArr.contains("orange") == false)

        vArr.insert("cherry")
        #expect(vArr.countValue == 3)
        #expect(vArr.contains("cherry") == true)

        let removed = vArr.remove("banana")
        #expect(removed == "banana")
        #expect(vArr.countValue == 2)
        #expect(vArr.contains("banana") == false)

        vArr.assign("dog, cat, bird")
        #expect(vArr.countValue == 3)
        #expect(vArr.contains("cat") == true)

        let vEmptyArr = MarkdownVariable.array([])
        #expect(vEmptyArr.boolValue == false)
        #expect(vEmptyArr.countValue == 0)

        // Equatable equality
        #expect(MarkdownVariable.string("a") == MarkdownVariable.string("a"))
        #expect(MarkdownVariable.string("a") != MarkdownVariable.string("b"))
        #expect(MarkdownVariable.string("a") != MarkdownVariable.number(1))
        #expect(MarkdownVariable.bool(true) == MarkdownVariable.bool(true))
        #expect(MarkdownVariable.number(5) == MarkdownVariable.number(5))
        #expect(MarkdownVariable.array(["x"]) == MarkdownVariable.array(["x"]))
        #expect(MarkdownVariable.date(now) == MarkdownVariable.date(now))
    }

    @Test func testMarkdownVariableBindingProjections() {
        var state = MarkdownVariable.string("init")
        let binding = Binding(get: { state }, set: { state = $0 })

        // String projection
        let strBind = binding.stringBinding()
        #expect(strBind.wrappedValue == "init")
        strBind.wrappedValue = "updated"
        #expect(state == .string("updated"))

        // Double projection
        state = .number(12.5)
        let dblBind = binding.doubleBinding()
        #expect(dblBind.wrappedValue == 12.5)
        dblBind.wrappedValue = 99.0
        #expect(state == .number(99.0))

        // Bool projection
        state = .bool(false)
        let boolBind = binding.boolBinding()
        #expect(boolBind.wrappedValue == false)
        boolBind.wrappedValue = true
        #expect(state == .bool(true))

        // Date projection
        let targetDate = Date(timeIntervalSince1970: 1000)
        state = .date(targetDate)
        let dateBind = binding.dateBinding()
        #expect(dateBind.wrappedValue == targetDate)
        let newDate = Date(timeIntervalSince1970: 2000)
        dateBind.wrappedValue = newDate
        #expect(state == .date(newDate))
    }

    // MARK: - MarkdownDataParser Tests

    @Test func testMarkdownDataParserPayloads() {
        // Record Array
        let jsonArray = "[{\"id\": 1, \"name\": \"John\"}, {\"id\": 2, \"name\": \"Jane\"}]"
        let payloadArray = MarkdownDataParser.parsePayload(jsonArray)
        if case .array(let records) = payloadArray {
            #expect(records.count == 2)
            #expect(records[0]["name"] == .string("John"))
        } else {
            Issue.record("Expected array payload")
        }

        // Object
        let jsonObject = "{\"title\": \"App\", \"version\": 2.0}"
        let payloadObj = MarkdownDataParser.parsePayload(jsonObject)
        if case .object(let obj) = payloadObj {
            #expect(obj["title"] == .string("App"))
            #expect(obj["version"] == .number(2.0))
        } else {
            Issue.record("Expected object payload")
        }

        // Single value
        let singlePayload = MarkdownDataParser.parsePayload("true")
        #expect(singlePayload == .bool(true))

        // Value parsing
        #expect(MarkdownDataParser.parseValue("[x, y, z]") == .array(["x", "y", "z"]))
        #expect(MarkdownDataParser.parseValue("[]") == .array([]))
        #expect(MarkdownDataParser.parseValue("false") == .bool(false))
        #expect(MarkdownDataParser.parseValue("123.45") == .number(123.45))
        #expect(MarkdownDataParser.parseValue("plain text") == .string("plain text"))
    }

    // MARK: - MarkdownBlockType StyleTarget Coverage

    @Test func testMarkdownBlockTypeStyleTargets() {
        let groupBlock = MarkdownBlockType.group(MarkdownGroup(style: .card))
        #expect(groupBlock.styleTarget == .card)

        let heroBlock = MarkdownBlockType.group(MarkdownGroup(style: .hero))
        #expect(heroBlock.styleTarget == .hero)

        let buttonBlock = MarkdownBlockType.button(style: .primary, full: false)
        #expect(buttonBlock.styleTarget == .primary)

        let accordionBlock = MarkdownBlockType.accordion(style: .chevron)
        #expect(accordionBlock.styleTarget == .chevron)

        let inputBlock = MarkdownBlockType.inputField(style: .default, full: false)
        #expect(inputBlock.styleTarget == .default)

        let selectionsBlock = MarkdownBlockType.selections(style: .card, full: false)
        #expect(selectionsBlock.styleTarget == .card)

        let singleSelBlock = MarkdownBlockType.singleSelection(style: .default, full: false)
        #expect(singleSelBlock.styleTarget == .default)

        let nonStyledBlock = MarkdownBlockType.paragraph
        #expect(nonStyledBlock.styleTarget == nil)

        // StyleTarget initializers
        #expect(MarkdownBlockStyleTarget("customTag") == .custom("customTag"))
        #expect(MarkdownBlockStyleTarget(MarkdownGroup.Style.grid) == .grid)
        #expect(MarkdownBlockStyleTarget(MarkdownAction.ActionStyle.destructive) == .destructive)
        #expect(MarkdownBlockStyleTarget(MarkdownAccordion.Style.showMore) == .showMore)
    }

    // MARK: - MarkdownBlockStyle Fallback & Chaining

    @Test func testMarkdownBlockStyleFallbackResolution() {
        var hostRendered = false
        var defaultRendered = false

        let innerStyle = MarkdownBlockStyle { config in
            defaultRendered = true
            return AnyView(Text("Inner fallback"))
        }

        let outerStyle = MarkdownBlockStyle { config in
            if case .paragraph = config.type {
                hostRendered = true
                return AnyView(Text("Outer override"))
            }
            return nil
        }

        let configParagraph = MarkdownBlockConfiguration(
            content: AnyView(Text("Hello")),
            type: .paragraph
        )
        _ = outerStyle.render(configParagraph, fallback: innerStyle)
        #expect(hostRendered == true)

        let configHeader = MarkdownBlockConfiguration(
            content: AnyView(Text("Title")),
            type: .header(level: 1)
        )
        _ = outerStyle.render(configHeader, fallback: innerStyle)
        #expect(defaultRendered == true)
    }
}
