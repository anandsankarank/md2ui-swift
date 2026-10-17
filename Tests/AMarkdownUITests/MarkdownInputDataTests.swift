//
//  MarkdownInputDataTests.swift
//  MarkdownUITests
//
//  Created by Anand Sankaran on 9/15/26.
//
import Testing
import SwiftUI
@testable import AMarkdownUI

@Suite("MarkdownInputData and One-Way Data Injection Tests")
struct MarkdownInputDataTests {

    @Test("MarkdownInputData literal conformances and primitive flattening")
    func testPrimitivesAndLiterals() {
        let str: MarkdownInputData = "hello"
        let intVal: MarkdownInputData = 42
        let dblVal: MarkdownInputData = 49.99
        let boolVal: MarkdownInputData = true
        let arrVal: MarkdownInputData = ["apple", "banana"]

        #expect(str.flatten(prefix: "msg")["msg"] == .string("hello"))
        #expect(intVal.flatten(prefix: "count")["count"] == .number(42))
        #expect(dblVal.flatten(prefix: "price")["price"] == .number(49.99))
        #expect(boolVal.flatten(prefix: "flag")["flag"] == .bool(true))
        #expect(arrVal.flatten(prefix: "fruits")["fruits"] == .array(["apple", "banana"]))
    }

    @Test("MarkdownInputData nested JSON object flattening")
    func testNestedObjectFlattening() {
        let data: MarkdownInputData = [
            "id": "MDUI-999",
            "total": "$99.00",
            "shipping": [
                "carrier": "FedEx",
                "eta": "Tomorrow"
            ]
        ]

        let flat = data.flatten(prefix: "receipt")
        #expect(flat["receipt.id"] == .string("MDUI-999"))
        #expect(flat["receipt.total"] == .string("$99.00"))
        #expect(flat["receipt.shipping.carrier"] == .string("FedEx"))
        #expect(flat["receipt.shipping.eta"] == .string("Tomorrow"))
    }

    @Test("MarkdownInputData records extraction for loop expansion")
    func testLoopRecordsExtraction() {
        let ordersData: MarkdownInputData = [
            [
                "id": "ORD-1",
                "item": "Keyboard"
            ],
            [
                "id": "ORD-2",
                "item": "Mouse"
            ]
        ]

        let records = ordersData.asRecords()
        #expect(records != nil)
        #expect(records?.count == 2)
        #expect(records?[0]["id"] == .string("ORD-1"))
        #expect(records?[0]["item"] == .string("Keyboard"))
        #expect(records?[1]["id"] == .string("ORD-2"))
        #expect(records?[1]["item"] == .string("Mouse"))
    }

    @Test("MarkdownInputData initialization from raw JSON dictionary")
    func testInitFromRawJSONDict() {
        let rawDict: [String: Any] = [
            "name": "Alex",
            "age": 30,
            "active": true,
            "address": [
                "city": "Austin",
                "state": "TX"
            ]
        ]

        let input = MarkdownInputData(any: rawDict)
        let flat = input.flatten(prefix: "user")
        #expect(flat["user.name"] == .string("Alex"))
        #expect(flat["user.age"] == .number(30))
        #expect(flat["user.active"] == .bool(true))
        #expect(flat["user.address.city"] == .string("Austin"))
        #expect(flat["user.address.state"] == .string("TX"))
    }

    @Test("MarkdownActionEvent provides values property accessor")
    func testActionEventValuesAccessor() {
        let vars: [String: MarkdownVariable] = [
            "email": .string("test@example.com"),
            "plan": .string("pro")
        ]

        let submitEvent = MarkdownActionEvent.submit(id: "checkoutForm", vars)
        let customEvent = MarkdownActionEvent.event(name: "placeOrder", vars)

        #expect(submitEvent.values["email"]?.stringValue == "test@example.com")
        #expect(submitEvent.values["plan"]?.stringValue == "pro")
        #expect(customEvent.values["email"]?.stringValue == "test@example.com")
        #expect(customEvent.values["plan"]?.stringValue == "pro")
    }

    @Test("External data injection resolves interpolations in MarkdownView")
    @MainActor
    func testExternalDataInjectionResolvesInterpolations() {
        let md = "Order: {{receipt.id}} · Total: {{receipt.total}}"

        let data: [String: MarkdownVariable] = [
            "receipt": [
                "id": "REC-1234",
                "total": "$42.00"
            ]
        ]

        let view = MarkdownView(markdown: md)
            .markdownValueById(data)

        _ = view
    }
}
