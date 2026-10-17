//
//  MarkdownMediaAndImageCoverageTests.swift
//  MarkdownUITests
//
//  Created by Anand Sankaran on 9/13/26.
//

import Testing
import Foundation
import SwiftUI
@testable import AMarkdownUI

@Suite("MarkdownUI Media & Image Coverage Tests")
@MainActor
struct MarkdownMediaAndImageCoverageTests {

    // MARK: - MarkdownImageAttributes Tests

    @Test func testImageDimensionParsing() {
        #expect(MarkdownImageDimension.parse("250") == .absolute(250))
        #expect(MarkdownImageDimension.parse("75%") == .percentage(75))
        #expect(MarkdownImageDimension.parse("abc") == nil)
        #expect(MarkdownImageDimension.parse("") == nil)
    }

    @Test func testImageAttributesParsingFromStrings() {
        // Square size
        let attr1 = MarkdownImageAttributes.parse(from: "style:circle size:90")
        #expect(attr1.shape == .circle)
        #expect(attr1.width == .absolute(90))
        #expect(attr1.height == .absolute(90))
        #expect(attr1.bleed == false)

        // WxH size
        let attr2 = MarkdownImageAttributes.parse(from: "style:rounded size:320x180 bleed:true")
        #expect(attr2.shape == .rounded)
        #expect(attr2.width == .absolute(320))
        #expect(attr2.height == .absolute(180))
        #expect(attr2.bleed == true)

        // Percentage width and absolute height
        let attr3 = MarkdownImageAttributes.parse(from: "style:square width:80% height:200")
        #expect(attr3.shape == .square)
        #expect(attr3.width == .percentage(80))
        #expect(attr3.height == .absolute(200))

        // Original style
        let attr4 = MarkdownImageAttributes.parse(from: "style:original")
        #expect(attr4.shape == .original)
        #expect(attr4.width == nil)
        #expect(attr4.height == nil)
    }

    // MARK: - MarkdownImageStyle Tests

    @Test func testImageStyleRenderingAcrossShapesAndSizes() {
        let dummyImage = Color.blue.frame(width: 100, height: 100)

        // 1. Circle with absolute dimensions
        let vCircle = dummyImage
            .markdownImage(alt: "Avatar", attributes: MarkdownImageAttributes(shape: .circle, width: .absolute(80)))
            .frame(width: 120, height: 120)
        let rCircle = ImageRenderer(content: vCircle)
        #if os(macOS)
        #expect(rCircle.nsImage != nil)
        #else
        #expect(rCircle.uiImage != nil)
        #endif

        // 2. Square with percentage width
        let vSquare = dummyImage
            .markdownImage(alt: "Thumbnail", attributes: MarkdownImageAttributes(shape: .square, width: .percentage(50)))
            .frame(width: 200, height: 150)
        let rSquare = ImageRenderer(content: vSquare)
        #if os(macOS)
        #expect(rSquare.nsImage != nil)
        #else
        #expect(rSquare.uiImage != nil)
        #endif

        // 3. Rounded with height only
        let vRounded = dummyImage
            .markdownImage(alt: "Banner", attributes: MarkdownImageAttributes(shape: .rounded, height: .absolute(120)))
            .frame(width: 300, height: 150)
        let rRounded = ImageRenderer(content: vRounded)
        #if os(macOS)
        #expect(rRounded.nsImage != nil)
        #else
        #expect(rRounded.uiImage != nil)
        #endif

        // 4. Original with bleed
        let vOriginal = dummyImage
            .markdownImage(alt: "Hero", attributes: MarkdownImageAttributes(shape: .original, bleed: true))
            .frame(width: 300, height: 200)
        let rOriginal = ImageRenderer(content: vOriginal)
        #if os(macOS)
        #expect(rOriginal.nsImage != nil)
        #else
        #expect(rOriginal.uiImage != nil)
        #endif
    }

    // MARK: - MarkdownImageView & MarkdownView Integration

    @Test func testMarkdownViewImageParsingAndRendering() {
        let md = """
        # Product Photo

        ![Headphones](https://example.com/headphones.jpg){style:rounded size:200x150}

        ![User](https://example.com/user.jpg){style:circle size:60}
        """

        let view = MarkdownView(markdown: md)
            .frame(width: 360)

        let renderer = ImageRenderer(content: view)
        #if os(macOS)
        #expect(renderer.nsImage != nil)
        #else
        #expect(renderer.uiImage != nil)
        #endif
    }
}
