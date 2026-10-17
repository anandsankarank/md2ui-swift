//
//  MarkdownProgressInputView.swift
//  MarkdownUI
//
import SwiftUI

/// Pure functional SwiftUI view for progress meter primitive.
/// Strictly contains NO decoration, labels, percentage readouts, borders, or container layout padding.
public struct MarkdownProgressInputView: View {
    public let config: ProgressConfig
    @Environment(\.markdownValueById) private var values

    public init(config: ProgressConfig) {
        self.config = config
    }

    private var resolvedValue: Double {
        if let expr = config.valueExpr, !expr.isEmpty {
            return resolveDouble(expr, fallback: config.value)
        }
        return config.value
    }

    private var resolvedTotal: Double {
        let totalVal: Double
        if let expr = config.totalExpr, !expr.isEmpty {
            totalVal = resolveDouble(expr, fallback: config.total)
        } else {
            totalVal = config.total
        }
        return totalVal > 0 ? totalVal : 100.0
    }

    private func resolveDouble(_ raw: String, fallback: Double) -> Double {
        let clean = raw.trimmingCharacters(in: .whitespaces)
            .replacingOccurrences(of: "{{", with: "")
            .replacingOccurrences(of: "}}", with: "")
            .trimmingCharacters(in: .whitespaces)
        if let d = MarkdownArithmeticEvaluator.evaluate(clean, state: values.wrappedValue) {
            return d
        }
        if let variable = values.wrappedValue[clean] ?? values.wrappedValue.first(where: { $0.key.caseInsensitiveCompare(clean) == .orderedSame })?.value,
           let d = variable.doubleValue {
            return d
        }
        return Double(clean) ?? fallback
    }

    public var body: some View {
        let total = resolvedTotal
        let fraction = total > 0 ? Swift.max(0.0, Swift.min(1.0, resolvedValue / total)) : 0.0
        ProgressView(value: fraction, total: 1.0)
            .labelsHidden()
    }
}
