//
//  ExerciseProgressChart.swift
//  Extrain
//

import Charts
import SwiftUI

struct ExerciseProgressChart: View {
    let points: [ExerciseProgressCalculator.SessionPoint]
    var metric: ProgressMetric
    var units: Units
    var height: CGFloat = 200

    private var displayPoints: [(date: Date, value: Double)] {
        points.map { ($0.date, UnitsFormatter.fromKg($0.chartValue(for: metric), units: units)) }
    }

    private var yAxisLabel: String {
        switch metric {
        case .estimated1RM: return "1RM"
        case .topWeight, .volume: return units.label.uppercased()
        }
    }

    var body: some View {
        Group {
            if points.count < 2 {
                VStack(spacing: 8) {
                    Image(systemName: "chart.line.uptrend.xyaxis")
                        .font(.title2)
                        .foregroundStyle(ExTrainTheme.textTertiary)
                    Text("Log this exercise in at least 2 workouts to see a trend.")
                        .font(.caption)
                        .foregroundStyle(ExTrainTheme.textSecondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .frame(height: height)
            } else {
                Chart(displayPoints, id: \.date) { item in
                    AreaMark(
                        x: .value("Date", item.date),
                        y: .value(yAxisLabel, item.value)
                    )
                    .foregroundStyle(
                        LinearGradient(
                            colors: [ExTrainTheme.accent.opacity(0.28), ExTrainTheme.accent.opacity(0.02)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    )
                    .interpolationMethod(.catmullRom)

                    LineMark(
                        x: .value("Date", item.date),
                        y: .value(yAxisLabel, item.value)
                    )
                    .foregroundStyle(ExTrainTheme.accent)
                    .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                    .interpolationMethod(.catmullRom)

                    PointMark(
                        x: .value("Date", item.date),
                        y: .value(yAxisLabel, item.value)
                    )
                    .foregroundStyle(ExTrainTheme.accent)
                    .symbolSize(36)
                }
                .chartXAxis {
                    AxisMarks(values: .automatic(desiredCount: 4)) { _ in
                        AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                            .foregroundStyle(ExTrainTheme.separator)
                        AxisValueLabel(format: .dateTime.month(.abbreviated).day())
                            .foregroundStyle(ExTrainTheme.textTertiary)
                    }
                }
                .chartYAxis {
                    AxisMarks(position: .leading) { value in
                        AxisGridLine(stroke: StrokeStyle(lineWidth: 0.5))
                            .foregroundStyle(ExTrainTheme.separator)
                        AxisValueLabel {
                            if let v = value.as(Double.self) {
                                Text(UnitsFormatter.trimmedNumber(v))
                                    .foregroundStyle(ExTrainTheme.textTertiary)
                            }
                        }
                    }
                }
                .frame(height: height)
            }
        }
    }
}
