//
//  MarkdownAccessibilityAnnouncer.swift
//  MarkdownUI
//
//  Created by Anand Sankaran on 9/15/26.
//
import SwiftUI
#if canImport(AppKit)
import AppKit
#endif

/// Cross-platform accessibility announcement dispatcher for VoiceOver and screen readers.
public enum MarkdownAccessibilityAnnouncer {
    @MainActor
    public static func announce(_ text: String) {
        guard !text.isEmpty else { return }

        #if os(iOS) || os(macOS) || os(tvOS) || os(watchOS) || os(visionOS)
        if #available(iOS 17.0, macOS 14.0, tvOS 17.0, watchOS 10.0, *) {
            AccessibilityNotification.Announcement(text).post()
            return
        }
        #endif

        #if os(iOS) || os(tvOS)
        UIAccessibility.post(notification: .announcement, argument: text)
        #elseif os(macOS)
        NSAccessibility.post(
            element: NSApp.mainWindow as Any,
            notification: .announcementRequested,
            userInfo: [
                .announcement: text,
                .priority: NSAccessibilityPriorityLevel.high
            ]
        )
        #endif
    }
}
