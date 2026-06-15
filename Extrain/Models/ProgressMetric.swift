//
//  ProgressMetric.swift
//  Extrain
//

import Foundation

enum ProgressMetric: String, CaseIterable, Identifiable, Sendable {
    case estimated1RM
    case topWeight
    case volume

    var id: String { rawValue }

    var label: String {
        switch self {
        case .estimated1RM: return "Est. 1RM"
        case .topWeight: return "Max Weight"
        case .volume: return "Volume"
        }
    }

    var chartTitle: String {
        switch self {
        case .estimated1RM: return "Estimated 1RM"
        case .topWeight: return "Max Weight"
        case .volume: return "Total Volume"
        }
    }

    var prSubtitle: String {
        switch self {
        case .estimated1RM: return "est. 1RM"
        case .topWeight: return "max weight"
        case .volume: return "best volume"
        }
    }

    /// Format a stored-kg value for display using the right formatter per metric.
    func displayValue(_ kg: Double?, units: Units) -> String {
        guard let kg else { return "—" }
        switch self {
        case .estimated1RM, .topWeight:
            return UnitsFormatter.displayWeight(kg, units: units)
        case .volume:
            return UnitsFormatter.displayVolume(kg, units: units)
        }
    }
}
