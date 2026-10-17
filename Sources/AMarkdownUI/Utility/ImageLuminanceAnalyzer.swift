//
//  ImageLuminanceAnalyzer.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 9/9/26.
//

import Foundation
import CoreImage
import SwiftUI
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

#if canImport(UIKit)
public typealias MarkdownPlatformImage = UIImage
#elseif canImport(AppKit)
public typealias MarkdownPlatformImage = NSImage
#endif

/// Analyzes image brightness / relative luminance and determines whether background
/// content requires light or dark UI element styling.
public actor ImageLuminanceAnalyzer {
    public static let shared = ImageLuminanceAnalyzer()

    private let cache = NSCache<NSURL, NSNumber>()
    private let imageCache = NSCache<NSURL, MarkdownPlatformImage>()
    private let ciContext = CIContext(options: [.workingColorSpace: NSNull()])

    public init() {}

    /// Analyzes the relative luminance (0.0...1.0) of an image at a given URL asynchronously.
    public func luminance(for url: URL) async -> Double? {
        if let cached = cache.object(forKey: url as NSURL) {
            return cached.doubleValue
        }

        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            guard let lum = luminance(for: data) else { return nil }
            cache.setObject(NSNumber(value: lum), forKey: url as NSURL)
            return lum
        } catch {
            return nil
        }
    }

    /// Fetches the image at `url` once and returns both a displayable platform image and its
    /// relative luminance, backed by a shared cache keyed on `url`. Used by background-image
    /// group decoration so the same network fetch serves both display and brightness detection,
    /// instead of `AsyncImage` and a separate luminance request independently downloading the
    /// same bytes.
    public func loadImageAndLuminance(for url: URL) async -> (image: MarkdownPlatformImage, luminance: Double)? {
        // Both caches are always populated together on first load (see below), so a cache hit
        // here means both are present; the luminance default only guards a theoretical race.
        if let cachedImage = imageCache.object(forKey: url as NSURL) {
            let lum = cache.object(forKey: url as NSURL)?.doubleValue ?? 0.5
            return (cachedImage, lum)
        }

        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            guard let image = MarkdownPlatformImage(data: data) else { return nil }
            let lum = luminance(for: data) ?? 0.5
            imageCache.setObject(image, forKey: url as NSURL)
            cache.setObject(NSNumber(value: lum), forKey: url as NSURL)
            return (image, lum)
        } catch {
            return nil
        }
    }

    /// Computes relative luminance from image Data using CoreImage CIAreaAverage.
    public func luminance(for data: Data) -> Double? {
        guard let ciImage = CIImage(data: data) else { return nil }
        return luminance(for: ciImage)
    }

    /// Computes relative luminance from a CIImage using CIAreaAverage.
    public func luminance(for ciImage: CIImage) -> Double? {
        let extent = ciImage.extent
        guard !extent.isEmpty, !extent.isInfinite else { return nil }

        guard let filter = CIFilter(name: "CIAreaAverage", parameters: [
            kCIInputImageKey: ciImage,
            kCIInputExtentKey: CIVector(cgRect: extent)
        ]), let outputImage = filter.outputImage else {
            return nil
        }

        var bitmap = [UInt8](repeating: 0, count: 4)
        ciContext.render(
            outputImage,
            toBitmap: &bitmap,
            rowBytes: 4,
            bounds: CGRect(x: 0, y: 0, width: 1, height: 1),
            format: .RGBA8,
            colorSpace: nil
        )

        let r = Double(bitmap[0]) / 255.0
        let g = Double(bitmap[1]) / 255.0
        let b = Double(bitmap[2]) / 255.0
        return relativeLuminance(r: r, g: g, b: b)
    }

    /// Calculates WCAG standard relative luminance: 0.2126*R + 0.7152*G + 0.0722*B.
    nonisolated public func relativeLuminance(r: Double, g: Double, b: Double) -> Double {
        return 0.2126 * r + 0.7152 * g + 0.0722 * b
    }

    /// Adjusts base image luminance considering MarkdownGroup.BgOverlay.
    nonisolated public func effectiveLuminance(imageLuminance: Double, overlay: MarkdownGroup.BgOverlay) -> Double {
        switch overlay {
        case .dark:
            // 45% black scrim reduces luminance
            return imageLuminance * (1.0 - 0.45)
        case .light:
            // 55% white scrim increases luminance
            return imageLuminance * (1.0 - 0.55) + (1.0 * 0.55)
        case .none:
            return imageLuminance
        }
    }

    /// Determines if an effective luminance value represents a dark background (< 0.5).
    nonisolated public func isDark(effectiveLuminance: Double) -> Bool {
        return effectiveLuminance < 0.5
    }

    /// Computes the relative luminance (0.0...1.0) of a SwiftUI `Color` in the given `ColorScheme`,
    /// properly compositing translucent colors over the active appearance base background.
    nonisolated public func luminance(for color: Color, colorScheme: ColorScheme) -> Double? {
        #if canImport(UIKit)
        let traits = UITraitCollection(userInterfaceStyle: colorScheme == .dark ? .dark : .light)
        let resolved = UIColor(color).resolvedColor(with: traits)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        if resolved.getRed(&r, green: &g, blue: &b, alpha: &a) {
            let base: Double = colorScheme == .dark ? 0.0 : 1.0
            let rEff = Double(r) * Double(a) + base * (1.0 - Double(a))
            let gEff = Double(g) * Double(a) + base * (1.0 - Double(a))
            let bEff = Double(b) * Double(a) + base * (1.0 - Double(a))
            return relativeLuminance(r: rEff, g: gEff, b: bEff)
        }
        var white: CGFloat = 0
        if resolved.getWhite(&white, alpha: &a) {
            let base: Double = colorScheme == .dark ? 0.0 : 1.0
            let eff = Double(white) * Double(a) + base * (1.0 - Double(a))
            return relativeLuminance(r: eff, g: eff, b: eff)
        }
        return nil
        #elseif canImport(AppKit)
        let nsColor = NSColor(color)
        let appearance = NSAppearance(named: colorScheme == .dark ? .darkAqua : .aqua)
        var result: Double? = nil
        appearance?.performAsCurrentDrawingAppearance {
            if let converted = nsColor.usingColorSpace(.sRGB) {
                let a = Double(converted.alphaComponent)
                let base: Double = colorScheme == .dark ? 0.0 : 1.0
                let r = Double(converted.redComponent) * a + base * (1.0 - a)
                let g = Double(converted.greenComponent) * a + base * (1.0 - a)
                let b = Double(converted.blueComponent) * a + base * (1.0 - a)
                result = relativeLuminance(r: r, g: g, b: b)
            }
        }
        return result
        #else
        return nil
        #endif
    }

    /// Determines whether a SwiftUI `Color` has a dark luminance (< 0.5) given the active `ColorScheme`.
    nonisolated public func isDark(color: Color, colorScheme: ColorScheme) -> Bool {
        if let lum = luminance(for: color, colorScheme: colorScheme) {
            return isDark(effectiveLuminance: lum)
        }
        return colorScheme == .dark
    }
}

