//
//  MarkdownVariable+Bindings.swift
//  MarkdownUI
//
import SwiftUI

extension Binding where Value == MarkdownVariable {

    func stringBinding(defaultValue: String = "") -> Binding<String> {
        Binding<String>(
            get: {
                switch self.wrappedValue {
                case .string(let s): return s
                case .number(let n):
                    return n.truncatingRemainder(dividingBy: 1) == 0 ? String(Int(n)) : String(n)
                default: return defaultValue
                }
            },
            set: { self.wrappedValue = .string($0) }
        )
    }

    func doubleBinding(defaultValue: Double = 0.0) -> Binding<Double> {
        Binding<Double>(
            get: { self.wrappedValue.doubleValue ?? defaultValue },
            set: { self.wrappedValue = .number($0) }
        )
    }

    func boolBinding(defaultValue: Bool = false) -> Binding<Bool> {
        Binding<Bool>(
            get: { self.wrappedValue.boolValue },
            set: { self.wrappedValue = .bool($0) }
        )
    }

    func dateBinding(defaultValue: Date = Date()) -> Binding<Date> {
        Binding<Date>(
            get: {
                if case .date(let d) = self.wrappedValue { return d }
                return defaultValue
            },
            set: { self.wrappedValue = .date($0) }
        )
    }
}
