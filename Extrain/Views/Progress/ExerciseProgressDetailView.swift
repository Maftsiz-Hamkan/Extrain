//
//  ExerciseProgressDetailView.swift
//  Extrain
//

import SwiftUI

struct ExerciseProgressDetailView: View {
    @Environment(AppState.self) private var appState

    let exerciseId: UUID
    var exerciseName: String

    @State private var points: [ExerciseProgressCalculator.SessionPoint] = []
    @State private var isLoading = true

    private var metric: ProgressMetric { appState.progressMetric }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if isLoading {
                    ProgressView().tint(ExTrainTheme.accent).frame(maxWidth: .infinity).padding(.top, 40)
                } else if points.isEmpty {
                    EmptyStateView(
                        systemImage: "chart.line.uptrend.xyaxis",
                        title: "No progress yet",
                        message: "Complete weighted sets for this exercise to track progress over time."
                    )
                } else {
                    summaryCard
                    VStack(alignment: .leading, spacing: 10) {
                        Text(metric.chartTitle).font(.headline).foregroundStyle(ExTrainTheme.textPrimary)
                        ExerciseProgressChart(points: points, metric: metric, units: appState.units, height: 220)
                    }
                    .exTrainCard()

                    sessionList
                }
            }
            .padding(.horizontal, ExTrainTheme.screenPadding)
            .padding(.vertical, 16)
        }
        .background(ExTrainTheme.background)
        .navigationTitle(exerciseName)
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
    }

    private var summaryCard: some View {
        HStack(spacing: 12) {
            statTile(
                "Current",
                metric.displayValue(points.last?.chartValue(for: metric), units: appState.units)
            )
            statTile(
                "Best",
                metric.displayValue(points.map { $0.chartValue(for: metric) }.max(), units: appState.units)
            )
            if let delta = ExerciseProgressCalculator.latestDelta(from: points, metric: metric) {
                deltaStatTile(delta)
            }
        }
    }

    private func statTile(_ title: String, _ value: String) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(ExTrainTheme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(title.uppercased())
                .font(.caption2.weight(.semibold))
                .foregroundStyle(ExTrainTheme.textTertiary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(ExTrainTheme.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func deltaStatTile(_ delta: Double) -> some View {
        let isPositive = delta >= 0
        let color: Color = isPositive ? .green : .red
        let sign = isPositive ? "+" : "-"
        let absStr = metric == .volume
            ? UnitsFormatter.displayVolume(abs(delta), units: appState.units, includeUnit: false)
            : UnitsFormatter.displayWeight(abs(delta), units: appState.units, includeUnit: false)
        let valueText = "\(sign)\(absStr) \(appState.units.label)"

        return VStack(spacing: 4) {
            Text(valueText)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(color)
                .shadow(color: color.opacity(0.7), radius: 6, x: 0, y: 0)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text("LAST CHANGE")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(ExTrainTheme.textTertiary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .background(ExTrainTheme.surface, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private var sessionList: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Sessions").font(.headline).foregroundStyle(ExTrainTheme.textPrimary)
            ForEach(points.reversed()) { point in
                HStack {
                    Text(point.date.formatted(date: .abbreviated, time: .omitted))
                        .font(.subheadline)
                        .foregroundStyle(ExTrainTheme.textSecondary)
                    Spacer()
                    sessionValue(point)
                }
                .exTrainCard(padding: 12)
            }
        }
    }

    @ViewBuilder
    private func sessionValue(_ point: ExerciseProgressCalculator.SessionPoint) -> some View {
        let weight = point.setWeight(for: metric)
        let reps = point.setReps(for: metric)

        if metric == .volume {
            Text(UnitsFormatter.displayVolume(point.totalVolume, units: appState.units))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(ExTrainTheme.accent)
        } else if metric == .estimated1RM {
            VStack(alignment: .trailing, spacing: 2) {
                Text(UnitsFormatter.displayWeight(point.estimated1RM, units: appState.units))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(ExTrainTheme.accent)
                if weight > 0, reps > 0 {
                    weightTimesReps(weight: weight, reps: reps, font: .caption)
                }
            }
        } else {
            weightTimesReps(weight: weight, reps: reps, font: .subheadline)
        }
    }

    private func weightTimesReps(weight: Double, reps: Int, font: Font) -> some View {
        HStack(spacing: 0) {
            Text(UnitsFormatter.displayWeight(weight, units: appState.units))
                .font(font.weight(.semibold))
                .foregroundStyle(ExTrainTheme.accent)
            Text(" × \(reps)")
                .font(font)
                .foregroundStyle(ExTrainTheme.textSecondary)
        }
    }

    private func load() async {
        isLoading = true
        defer { isLoading = false }

        let wes = await appState.supabase.fetchWorkoutExercises(exerciseId: exerciseId)
        guard !wes.isEmpty else { points = []; return }
        async let sets = appState.supabase.fetchSets(workoutExerciseIds: wes.map(\.id))
        async let workouts = appState.supabase.fetchWorkouts()
        points = ExerciseProgressCalculator.sessionPoints(
            exerciseId: exerciseId,
            workoutExercises: wes,
            sets: await sets,
            workouts: await workouts
        )
    }
}
