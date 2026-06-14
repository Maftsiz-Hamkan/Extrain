//
//  ProgressMetricToggle.swift
//  Extrain
//

import SwiftUI

struct ProgressMetricToggle: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        Picker("Progress metric", selection: Binding(
            get: { appState.progressMetric },
            set: { appState.setProgressMetric($0) }
        )) {
            ForEach(ProgressMetric.allCases) { metric in
                Text(metric.label).tag(metric)
            }
        }
        .pickerStyle(.segmented)
    }
}
