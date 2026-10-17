//
//  MarkdownVariableTreeTests.swift
//  MarkdownUITests
//
import Testing
import Foundation
@testable import AMarkdownUI

@Suite("MarkdownVariable Recursive Tree Tests")
struct MarkdownVariableTreeTests {

    @Test("Literal initialization of primitive types")
    func testPrimitiveLiterals() {
        let str: MarkdownVariable = "Hello"
        #expect(str == .string("Hello"))
        #expect(str.stringValue == "Hello")

        let intNum: MarkdownVariable = 42
        #expect(intNum == .number(42.0))
        #expect(intNum.doubleValue == 42.0)

        let floatNum: MarkdownVariable = 199.99
        #expect(floatNum == .number(199.99))
        #expect(floatNum.doubleValue == 199.99)

        let boolVal: MarkdownVariable = true
        #expect(boolVal == .bool(true))
        #expect(boolVal.boolValue == true)
    }

    @Test("Structured object creation with dictionary literals")
    func testDictionaryLiteralObject() {
        let product: MarkdownVariable = [
            "title": "Studio Pro Wireless Headphones",
            "price": 199.00,
            "qty": 1,
            "inStock": true
        ]

        guard case .object(let dict) = product else {
            Issue.record("Expected .object, got \(product)")
            return
        }

        #expect(dict["title"] == .string("Studio Pro Wireless Headphones"))
        #expect(dict["price"] == .number(199.00))
        #expect(dict["qty"] == .number(1.0))
        #expect(dict["inStock"] == .bool(true))
        #expect(product.countValue == 4)
        #expect(product.boolValue == true)
    }

    @Test("Nested object tree and key subscripting")
    func testNestedObjectSubscripts() {
        var user: MarkdownVariable = [
            "name": "Alice",
            "address": [
                "city": "Cupertino",
                "zip": 95014
            ]
        ]

        #expect(user["name"] == .string("Alice"))
        #expect(user["address"]?["city"] == .string("Cupertino"))
        #expect(user["address"]?["zip"] == .number(95014.0))
        #expect(user["nonExistent"] == nil)

        // Subscript mutation
        user["name"] = "Alicia"
        #expect(user["name"] == .string("Alicia"))

        var updatedAddress = user["address"]!
        updatedAddress["city"] = "San Francisco"
        user["address"] = updatedAddress
        #expect(user["address"]?["city"] == .string("San Francisco"))
    }

    @Test("Array of objects and index subscripting")
    func testArrayOfObjectsSubscripts() {
        var cart: MarkdownVariable = [
            [
                "title": "Headphones",
                "price": 199.00,
                "qty": 1
            ],
            [
                "title": "USB-C Cable",
                "price": 29.00,
                "qty": 2
            ]
        ]

        guard let items = cart.arrayValue else {
            Issue.record("Expected arrayValue, got nil")
            return
        }
        #expect(items.count == 2)
        #expect(cart.countValue == 2)

        #expect(cart[0]?["title"] == .string("Headphones"))
        #expect(cart[0]?["price"] == .number(199.00))
        #expect(cart[1]?["title"] == .string("USB-C Cable"))
        #expect(cart[1]?["qty"] == .number(2.0))
        #expect(cart[2] == nil) // out of bounds

        // Mutate array element
        var firstItem = cart[0]!
        firstItem["qty"] = 3
        cart[0] = firstItem
        #expect(cart[0]?["qty"] == .number(3.0))

        // Appending / inserting into array
        cart.insert([
            "title": "MagSafe Wallet",
            "price": 60.00,
            "qty": 1
        ])
        #expect(cart.countValue == 3)
        #expect(cart[2]?["title"] == .string("MagSafe Wallet"))
    }

    @Test("String array backward compatibility operations")
    func testStringArrayOperations() {
        var tags: MarkdownVariable = ["electronics", "audio", "sale"]
        #expect(tags.contains("audio"))
        #expect(!tags.contains("clothing"))
        #expect(tags.countValue == 3)
        #expect(tags.stringArrayValue == ["electronics", "audio", "sale"])

        // Remove item
        let removed = tags.remove("audio")
        #expect(removed == .string("audio"))
        #expect(!tags.contains("audio"))
        #expect(tags.countValue == 2)

        // Insert item
        tags.insert("wireless")
        #expect(tags.contains("wireless"))
        #expect(tags.countValue == 3)
    }

    @Test("Flattening recursive object trees to dot notation paths")
    func testObjectFlattening() {
        let product: MarkdownVariable = [
            "title": "Wireless Earbuds",
            "specs": [
                "color": "Black",
                "battery": 24
            ]
        ]

        let flattened = product.flatten(prefix: "product")
        #expect(flattened["product.title"] == .string("Wireless Earbuds"))
        #expect(flattened["product.specs.color"] == .string("Black"))
        #expect(flattened["product.specs.battery"] == .number(24.0))
        #expect(flattened["product"] != nil)
    }

    @Test("JSON parsing via MarkdownDataParser")
    func testMarkdownDataParserWithJSON() {
        let jsonObject = """
        {
            "name": "Wireless Mouse",
            "price": 49.99,
            "features": ["ergonomic", "bluetooth"]
        }
        """

        let parsed = MarkdownDataParser.parsePayload(jsonObject)
        #expect(parsed["name"] == .string("Wireless Mouse"))
        #expect(parsed["price"] == .number(49.99))
        #expect(parsed["features"]?.arrayValue?.count == 2)
        #expect(parsed["features"]?[0] == .string("ergonomic"))
        #expect(parsed["features"]?[1] == .string("bluetooth"))

        let jsonArray = """
        [
            {"id": "item1", "qty": 5},
            {"id": "item2", "qty": 10}
        ]
        """

        let parsedArray = MarkdownDataParser.parsePayload(jsonArray)
        #expect(parsedArray.countValue == 2)
        #expect(parsedArray[0]?["id"] == .string("item1"))
        #expect(parsedArray[0]?["qty"] == .number(5.0))
        #expect(parsedArray[1]?["id"] == .string("item2"))
        #expect(parsedArray[1]?["qty"] == .number(10.0))
    }

    @Test("Display and string serialization")
    func testDisplayAndStringValues() {
        let tags: MarkdownVariable = ["red", "blue", "green"]
        #expect(tags.stringValue == "red,blue,green")
        #expect(tags.displayValue == "red, blue, green")

        let obj: MarkdownVariable = ["a": 1, "b": "two"]
        #expect(obj.displayValue.contains("a: 1"))
        #expect(obj.displayValue.contains("b: two"))
    }

    @Test("Date parsing with time and timezone (ISO 8601)")
    func testDateWithTimeAndTimezone() {
        // UTC (Z)
        let utcDate = MarkdownDataParser.parsePayload("2026-09-18T14:30:00Z")
        guard case .date(let d1) = utcDate else {
            Issue.record("Expected .date for UTC, got \(utcDate)")
            return
        }
        #expect(d1.timeIntervalSince1970 > 0)

        // With negative timezone offset (-05:00)
        let edtDate = MarkdownDataParser.parsePayload("2026-09-18T09:30:00-05:00")
        guard case .date(let d2) = edtDate else {
            Issue.record("Expected .date for EDT, got \(edtDate)")
            return
        }
        #expect(d1 == d2) // 14:30 UTC is equal to 09:30 -05:00!

        // Date-only format (YYYY-MM-DD)
        let dateOnly = MarkdownDataParser.parsePayload("1979-06-21")
        guard case .date = dateOnly else {
            Issue.record("Expected .date for date-only, got \(dateOnly)")
            return
        }

        // Milliseconds / Fractional seconds
        let fractionalDate = MarkdownDataParser.parsePayload("2026-09-18T14:30:00.500Z")
        guard case .date = fractionalDate else {
            Issue.record("Expected .date for fractional seconds, got \(fractionalDate)")
            return
        }
    }
}
