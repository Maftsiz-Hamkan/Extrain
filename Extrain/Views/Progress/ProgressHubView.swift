//
//  ProgressHubView.swift
//  Extrain
//

import SwiftUI

struct ProgressHubView: View {
    @Environment(AppState.self) private var appState

    private enum Segment: String, CaseIterable, Identifiable {
        case overview = "Overview"
        case prs = "PRs"
        case body = "Body"
        case calendar = "Calendar"
        var id: String { rawValue }
    }

    @State private var segment: Segment = .overview
    @State private var workouts: [Workout] = []
    @State private var stats = WorkoutStats()
    @State private var prs: [PRItem] = []
    @State private var muscleGroupById: [UUID: MuscleGroup] = [:]
    @State private var measurements: [BodyMeasurement] = []
    @State private var showLogWeight = false
    @State private var isLoading = true
    /// The `appState.workoutDataVersion` the current data was loaded at, so an
    /// automatic re-appearance can skip the full-history reads when unchanged.
    @State private var loadedVersion: Int?

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    ScreenHeaderView(title: "Progress", subtitle: "Track")

                    ProgressMetricToggle()

                    Picker("", selection: $segment) {
                        ForEach(Segment.allCases) { s in Text(s.rawValue).tag(s) }
                    }
                    .pickerStyle(.segmented)

                    switch segment {
                    case .overview: overviewSection
                    case .prs: prsSection
                    case .body: bodySection
                    case .calendar: calendarSection
                    }
                }
                .padding(.horizontal, ExTrainTheme.screenPadding)
                .padding(.vertical, 16)
            }
            .toolbar(.hidden, for: .navigationBar)
            .refreshable { await load(force: true) }
            .task { await load(force: false) }
            .sheet(isPresented: $showLogWeight) {
                LogWeightSheet { await load(force: true) }
                    .environment(appState)
                    .presentationDetents([.height(320)])
            }
        }
    }

    private let columns = [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)]

    // MARK: - Overview

    private var overviewSection: some View {
        LazyVGrid(columns: columns, spacing: 14) {
            StatCardView(title: "Workouts", value: "\(stats.totalWorkouts)", subtitle: "all time", systemImage: "dumbbell.fill", accent: true)
            StatCardView(title: "Volume", value: VolumeFormatter.display(stats.totalVolumeKg, units: appState.units), subtitle: "lifted", systemImage: "scalemass.fill")
            StatCardView(title: "Avg Duration", value: UnitsFormatter.compactDuration(stats.avgDurationSeconds), subtitle: "per session", systemImage: "clock.fill")
            StatCardView(title: "Streak", value: "\(stats.currentStreakDays)d", subtitle: "current", systemImage: "flame.fill")
        }
    }

    // MARK: - PRs

    private var prsSection: some View {
        PRListSection(prs: prs, muscleGroupById: muscleGroupById)
            .environment(appState)
    }

    // MARK: - Body

    private var bodySection: some View {
        VStack(spacing: 14) {
            PrimaryButton(title: "Log Body Weight", systemImage: "plus") { showLogWeight = true }
            if measurements.isEmpty {
                EmptyStateView(systemImage: "scalemass", title: "No measurements", message: "Log your body weight to track changes over time.")
            } else {
                ForEach(measurements) { m in
                    HStack {
                        Text(m.measuredAt.formatted(date: .abbreviated, time: .shortened))
                            .font(.subheadline).foregroundStyle(ExTrainTheme.textSecondary)
                        Spacer()
                        Text(UnitsFormatter.displayWeight(m.weight, units: appState.units))
                            .font(.headline).foregroundStyle(ExTrainTheme.textPrimary)
                    }
                    .exTrainCard()
                }
            }
        }
    }

    // MARK: - Calendar

    private var calendarSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Training Heatmap").font(.headline).foregroundStyle(ExTrainTheme.textPrimary)
            TrainingHeatmap(dates: workouts.filter { !$0.isActive }.map(\.startedAt))
                .exTrainCard()
            Text("\(workouts.filter { !$0.isActive }.count) workouts in the last 17 weeks")
                .font(.caption).foregroundStyle(ExTrainTheme.textTertiary)
        }
    }

    // MARK: - Load

    private func load(force: Bool) async {
        // Skip the full-history reads (fetchWorkouts + fetchAllWorkoutExercises +
        // fetchAllSets) when nothing relevant changed since the last load. Pull-
        // to-refresh and explicit saves pass force: true to bypass the gate.
        if !force, let loadedVersion, loadedVersion == appState.workoutDataVersion, !workouts.isEmpty {
            return
        }
        async let w = appState.supabase.fetchWorkouts()
        async let m = appState.supabase.fetchBodyMeasurements()
        workouts = await w
        stats = WorkoutStats.make(from: workouts)
        measurements = await m
        prs = await computePRs()
        loadedVersion = appState.workoutDataVersion
        isLoading = false
    }

    private func computePRs() async -> [PRItem] {
        guard appState.supabase.isConfigured else { return [] }
        let wes = await appState.supabase.fetchAllWorkoutExercises()
        guard !wes.isEmpty else { return [] }
        let sets = await appState.supabase.fetchAllSets()
        if appState.exerciseCatalog.isEmpty {
            await appState.refreshExerciseCatalog()
        }
        let catalog = appState.exerciseCatalog
        let nameById = Dictionary(uniqueKeysWithValues: catalog.map { ($0.id, appState.displayName(for: $0)) })
        muscleGroupById = Dictionary(uniqueKeysWithValues: catalog.map { ($0.id, $0.muscleGroup) })
        return ExerciseProgressCalculator.computePRs(
            workoutExercises: wes,
            sets: sets,
            nameById: nameById
        )
    }
}
