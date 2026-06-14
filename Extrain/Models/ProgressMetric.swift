//
//  ProgressMetric.swift
//  Extrain
//

import Foundation

enum ProgressMetric: String, CaseIterable, Identifiable, Sendable {
    case estimated1RM
    case topWeight

    var id: String { rawValue }

    var label: String {
        switch self {
        case .estimated1RM: return "Est. 1RM"
        case .topWeight: return "Max Weight"
        }
    }

    var chartTitle: String {
        switch self {
        case .estimated1RM: return "Estimated 1RM"
        case .topWeight: return "Max Weight"
        }
    }

    var prSubtitle: String {
        switch self {
        case .estimated1RM: return "est. 1RM"
        case .topWeight: return "max weight"
        }
    }
}
