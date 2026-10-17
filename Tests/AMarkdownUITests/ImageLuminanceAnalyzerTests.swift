//
//  ImageLuminanceAnalyzerTests.swift
//  MarkdownUITests
//
//  Created by Anand Sankaran on 9/9/26.
//

import Testing
import SwiftUI
import CoreImage
@testable import AMarkdownUI

@Suite("Image Luminance Analyzer & Contrast Tests")
struct ImageLuminanceAnalyzerTests {

    @Test func testRelativeLuminanceFormulas() {
        let analyzer = ImageLuminanceAnalyzer.shared

        // Pure black
        let blackLum = analyzer.relativeLuminance(r: 0, g: 0, b: 0)
        #expect(abs(blackLum - 0.0) < 0.001)

        // Pure white
        let whiteLum = analyzer.relativeLuminance(r: 1, g: 1, b: 1)
        #expect(abs(whiteLum - 1.0) < 0.001)

        // Primary color weights (WCAG BT.709)
        let redLum = analyzer.relativeLuminance(r: 1, g: 0, b: 0)
        #expect(abs(redLum - 0.2126) < 0.001)

        let greenLum = analyzer.relativeLuminance(r: 0, g: 1, b: 0)
        #expect(abs(greenLum - 0.7152) < 0.001)

        let blueLum = analyzer.relativeLuminance(r: 0, g: 0, b: 1)
        #expect(abs(blueLum - 0.0722) < 0.001)
    }

    @Test func testDarkDetectionThreshold() {
        let analyzer = ImageLuminanceAnalyzer.shared

        #expect(analyzer.isDark(effectiveLuminance: 0.0) == true)
        #expect(analyzer.isDark(effectiveLuminance: 0.25) == true)
        #expect(analyzer.isDark(effectiveLuminance: 0.49) == true)
        #expect(analyzer.isDark(effectiveLuminance: 0.50) == false)
        #expect(analyzer.isDark(effectiveLuminance: 0.75) == false)
        #expect(analyzer.isDark(effectiveLuminance: 1.0) == false)
    }

    @Test func testEffectiveLuminanceWithOverlay() {
        let analyzer = ImageLuminanceAnalyzer.shared

        // 1. Dark scrim overlay (.dark = 45% black)
        // A white image (1.0) becomes 1.0 * 0.55 = 0.55
        let whiteWithDarkScrim = analyzer.effectiveLuminance(imageLuminance: 1.0, overlay: .dark)
        #expect(abs(whiteWithDarkScrim - 0.55) < 0.001)

        // A mid-gray image (0.4) becomes 0.4 * 0.55 = 0.22 -> dark
        let midWithDarkScrim = analyzer.effectiveLuminance(imageLuminance: 0.4, overlay: .dark)
        #expect(analyzer.isDark(effectiveLuminance: midWithDarkScrim) == true)

        // 2. Light scrim overlay (.light = 55% white)
        // A pitch black image (0.0) becomes 0.0 * 0.45 + 0.55 = 0.55 -> light
        let blackWithLightScrim = analyzer.effectiveLuminance(imageLuminance: 0.0, overlay: .light)
        #expect(analyzer.isDark(effectiveLuminance: blackWithLightScrim) == false)

        // 3. No scrim overlay (.none)
        let noneOverlay = analyzer.effectiveLuminance(imageLuminance: 0.2, overlay: .none)
        #expect(abs(noneOverlay - 0.2) < 0.001)
    }

    @Test func testCIImageLuminanceCalculation() async {
        let analyzer = ImageLuminanceAnalyzer.shared

        // Create a 10x10 pure black CIImage
        let blackCI = CIImage(color: CIColor(red: 0, green: 0, blue: 0, alpha: 1.0))
            .cropped(to: CGRect(x: 0, y: 0, width: 10, height: 10))
        let blackLum = await analyzer.luminance(for: blackCI)
        #expect(blackLum != nil)
        if let blackLum {
            #expect(blackLum < 0.05)
            #expect(analyzer.isDark(effectiveLuminance: blackLum) == true)
        }

        // Create a 10x10 pure white CIImage
        let whiteCI = CIImage(color: CIColor(red: 1, green: 1, blue: 1, alpha: 1.0))
            .cropped(to: CGRect(x: 0, y: 0, width: 10, height: 10))
        let whiteLum = await analyzer.luminance(for: whiteCI)
        #expect(whiteLum != nil)
        if let whiteLum {
            #expect(whiteLum > 0.95)
            #expect(analyzer.isDark(effectiveLuminance: whiteLum) == false)
        }
    }

    @Test func testEnvironmentDefaultValues() {
        let values = EnvironmentValues()
        #expect(values.markdownIsDarkBackground == false)
        #expect(values.markdownBackgroundLuminance == nil)
    }

    @Test func testColorLuminanceResolution() {
        let analyzer = ImageLuminanceAnalyzer.shared

        // Pure white
        let whiteLumLight = analyzer.luminance(for: .white, colorScheme: .light)
        #expect(whiteLumLight != nil)
        if let whiteLum = whiteLumLight {
            #expect(abs(whiteLum - 1.0) < 0.05)
            #expect(analyzer.isDark(color: .white, colorScheme: .light) == false)
            #expect(analyzer.isDark(color: .white, colorScheme: .dark) == false)
        }

        // Pure black
        let blackLumLight = analyzer.luminance(for: .black, colorScheme: .light)
        #expect(blackLumLight != nil)
        if let blackLum = blackLumLight {
            #expect(abs(blackLum - 0.0) < 0.05)
            #expect(analyzer.isDark(color: .black, colorScheme: .light) == true)
            #expect(analyzer.isDark(color: .black, colorScheme: .dark) == true)
        }
    }

    @Test func testDynamicPaletteColorLuminanceByColorScheme() {
        let analyzer = ImageLuminanceAnalyzer.shared
        let palette = MarkdownColorPalette()

        let cardBg = palette.color(for: .cardBackground)
        let defaultBg = palette.color(for: .defaultBackground)

        // In light appearance, card background and default background are light
        #expect(analyzer.isDark(color: cardBg, colorScheme: .light) == false)
        #expect(analyzer.isDark(color: defaultBg, colorScheme: .light) == false)

        // In dark appearance, card background and default background adapt to dark
        #expect(analyzer.isDark(color: cardBg, colorScheme: .dark) == true)
        #expect(analyzer.isDark(color: defaultBg, colorScheme: .dark) == true)

        let cardLumLight = analyzer.luminance(for: cardBg, colorScheme: .light)
        let cardLumDark = analyzer.luminance(for: cardBg, colorScheme: .dark)
        #expect(cardLumLight != nil)
        #expect(cardLumDark != nil)
        if let cardLumLight, let cardLumDark {
            #expect(cardLumLight > 0.5)
            #expect(cardLumDark < 0.5)
        }
    }

    @Test func testTranslucentColorAlphaCompositing() {
        let analyzer = ImageLuminanceAnalyzer.shared
        let palette = MarkdownColorPalette()

        // 1. neutralBackground (.gray.opacity(0.1))
        let neutralBg = palette.color(for: .neutralBackground)
        let neutralLight = analyzer.luminance(for: neutralBg, colorScheme: .light)
        let neutralDark = analyzer.luminance(for: neutralBg, colorScheme: .dark)
        #expect(neutralLight != nil && neutralDark != nil)
        if let neutralLight, let neutralDark {
            #expect(neutralLight > 0.5)
            #expect(neutralDark < 0.5)
            #expect(analyzer.isDark(color: neutralBg, colorScheme: .light) == false)
            #expect(analyzer.isDark(color: neutralBg, colorScheme: .dark) == true)
        }

        // 2. Custom translucent tint (Color.teal.opacity(0.12) as in statCard)
        let tealTint = Color.teal.opacity(0.12)
        let tealLight = analyzer.luminance(for: tealTint, colorScheme: .light)
        let tealDark = analyzer.luminance(for: tealTint, colorScheme: .dark)
        #expect(tealLight != nil && tealDark != nil)
        if let tealLight, let tealDark {
            #expect(tealLight > 0.5)
            #expect(tealDark < 0.5)
            #expect(analyzer.isDark(color: tealTint, colorScheme: .light) == false)
            #expect(analyzer.isDark(color: tealTint, colorScheme: .dark) == true)
        }
    }

    @Test func testCodeSemanticTokens() {
        let palette = MarkdownColorPalette()
        let codeBg = palette.color(for: .codeBackground)
        let codeText = palette.color(for: .codeText)
        #expect(codeBg != .clear)
        #expect(codeText == .primary)
    }
}


