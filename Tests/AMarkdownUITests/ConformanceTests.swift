import Testing
import Foundation
@testable import AMarkdownUICore
@testable import AMarkdownUI

public struct ConformanceFixture: Codable, Sendable {
    public let id: String
    public let description: String
    public let input: String
    public let expected: [Block]
}

@Suite("A-MDUI Specification Conformance Tests")
struct ConformanceTests {
    private func loadFixture(named name: String) throws -> [ConformanceFixture] {
        var data: Data? = nil

        // 1. Try Bundle.module resource locator
        if let url = Bundle.module.url(forResource: name, withExtension: "json", subdirectory: "fixtures") {
            data = try? Data(contentsOf: url)
        }
        if data == nil, let url = Bundle.module.url(forResource: name, withExtension: "json") {
            data = try? Data(contentsOf: url)
        }

        // 2. Fallback traversing filesystem upwards to spec/fixtures
        if data == nil {
            var searchDir = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            for _ in 0..<6 {
                let candidate = searchDir.appendingPathComponent("spec/fixtures/\(name).json")
                if FileManager.default.fileExists(atPath: candidate.path) {
                    data = try? Data(contentsOf: candidate)
                    break
                }
                searchDir = searchDir.deletingLastPathComponent()
            }
        }

        guard let rawData = data else {
            throw NSError(domain: "AMarkdownUITests", code: 404, userInfo: [
                NSLocalizedDescriptionKey: "Could not locate fixture '\(name).json' in bundle or filesystem."
            ])
        }

        return try JSONDecoder().decode([ConformanceFixture].self, from: rawData)
    }

    @Test("Blocks Spec Conformance (Containers, Headers, Inputs, Conditionals)")
    func testBlocksConformance() throws {
        let fixtures = try loadFixture(named: "blocks")
        let parser = AMarkdownParser()

        for fixture in fixtures {
            let parsed = parser.parse(fixture.input)
            #expect(parsed == fixture.expected, "Mismatch on fixture: \(fixture.id) - \(fixture.description)")
        }
    }

    @Test("Inputs Spec Conformance")
    func testInputsConformance() throws {
        let fixtures = try loadFixture(named: "inputs")
        let parser = AMarkdownParser()

        for fixture in fixtures {
            let parsed = parser.parse(fixture.input)
            #expect(parsed == fixture.expected, "Mismatch on fixture: \(fixture.id) - \(fixture.description)")
        }
    }

    @Test("Conditionals Spec Conformance")
    func testConditionalsConformance() throws {
        let fixtures = try loadFixture(named: "conditionals")
        let parser = AMarkdownParser()

        for fixture in fixtures {
            let parsed = parser.parse(fixture.input)
            #expect(parsed == fixture.expected, "Mismatch on fixture: \(fixture.id) - \(fixture.description)")
        }
    }

    @Test("Actions Spec Conformance")
    func testActionsConformance() throws {
        let fixtures = try loadFixture(named: "actions")
        let parser = AMarkdownParser()

        for fixture in fixtures {
            let parsed = parser.parse(fixture.input)
            #expect(parsed == fixture.expected, "Mismatch on fixture: \(fixture.id) - \(fixture.description)")
        }
    }
}
