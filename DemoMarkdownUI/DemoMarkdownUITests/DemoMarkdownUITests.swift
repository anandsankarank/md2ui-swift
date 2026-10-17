//
//  DemoMarkdownUITests.swift
//  DemoMarkdownUITests
//
//  Created by Anand Sankaran on 9/5/26.
//

import Testing
import Foundation
@testable import DemoMarkdownUI
@testable import AMarkdownUI

@Suite("AlbumSample Integration Tests")
@MainActor
struct DemoMarkdownUITests {

    @Test func albumSampleLoadsAndParsesRecords() {
        let content = MarkdownDocumentLoader.load(named: "AlbumSample", ext: "mdui")
        #expect(!content.isEmpty)
        #expect(!content.contains("Document Not Found"))

        let parser = MarkdownSAXParser(markdown: content)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()

        // 1. Verify members record array from @members([ ... ])
        let members = parser.parsedRecords["members"]
        #expect(members != nil)
        #expect(members?.count == 4)

        let memberIds = members?.compactMap { $0["id"]?.displayValue }
        #expect(memberIds == ["filterJohn", "filterJane", "filterAlex", "filterSam"])

        let memberNames = members?.compactMap { $0["name"]?.displayValue }
        #expect(memberNames == ["John", "Jane", "Alex", "Sam"])

        // 2. Verify albums record array from @albums([ ... ])
        let albums = parser.parsedRecords["albums"]
        #expect(albums != nil)
        #expect(albums?.count == 20)

        // 3. Verify lovedBy is stored as a native array for every album
        for album in albums ?? [] {
            let title = album["title"]?.displayValue ?? "unknown"
            guard case .array(let lovers) = album["lovedBy"] else {
                Issue.record("Album \(title) lovedBy is not an array")
                continue
            }
            #expect(!lovers.isEmpty, "Album \(title) has empty lovedBy")
        }

        // 4. Verify Abbey Road
        let abbeyRoad = albums?.first { $0["title"]?.displayValue == "Abbey Road" }
        #expect(abbeyRoad?["lovedBy"] == .array(["filterJohn", "filterJane"]))
        #expect(abbeyRoad?["lock"] == .number(1))

        // 5. Verify Nevermind
        let nevermind = albums?.first { $0["title"]?.displayValue == "Nevermind" }
        #expect(nevermind?["lovedBy"] == .array(["filterJohn"]))
        #expect(nevermind?["lock"] == .number(6))
    }

    @Test func albumSampleFilterEvaluation() {
        let content = MarkdownDocumentLoader.load(named: "AlbumSample", ext: "mdui")
        let parser = MarkdownSAXParser(markdown: content)
        let accumulator = MarkdownUIAccumulator()
        parser.delegate = accumulator
        parser.parse()

        guard let albums = parser.parsedRecords["albums"] else {
            Issue.record("No albums found")
            return
        }

        // Simulate selection of John: only albums loved by John should match
        let johnState: [String: MarkdownVariable] = ["albumFilter": .array(["filterJohn"])]
        let johnAlbums = albums.filter { album in
            guard case .array(let lovers) = album["lovedBy"] else { return false }
            let expr = MarkdownRuleExpr.inSet(field: "albumFilter", values: lovers.map { $0.stringValue })
            return expr.evaluate(state: johnState)
        }
        #expect(johnAlbums.contains { $0["title"]?.displayValue == "Abbey Road" })
        #expect(johnAlbums.contains { $0["title"]?.displayValue == "Rumours" })
        #expect(!johnAlbums.contains { $0["title"]?.displayValue == "Dark Side of the Moon" })

        // Simulate selection of Jane:
        let janeState: [String: MarkdownVariable] = ["albumFilter": .array(["filterJane"])]
        let janeAlbums = albums.filter { album in
            guard case .array(let lovers) = album["lovedBy"] else { return false }
            let expr = MarkdownRuleExpr.inSet(field: "albumFilter", values: lovers.map { $0.stringValue })
            return expr.evaluate(state: janeState)
        }
        #expect(janeAlbums.contains { $0["title"]?.displayValue == "Abbey Road" })
        #expect(janeAlbums.contains { $0["title"]?.displayValue == "Thriller" })
        #expect(!janeAlbums.contains { $0["title"]?.displayValue == "Nevermind" })
    }
}
