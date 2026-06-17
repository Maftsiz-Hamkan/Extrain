//
//  WorkoutHubView.swift
//  Extrain
//

import SwiftUI

struct WorkoutHubView: View {
    @Environment(AppState.self) private var appState

    @State private var workouts: [Workout] = []
    @State private var stats = WorkoutStats()
    @State private var isStarting = false
    @State private var showDiscardConfirm = false
    @State private var showRoutines = false
    @State private var showExercises = false
    @State private var showAllRecent = false
    @State private var workoutToDelete: Workout?
    @State private var selectedWorkout: Workout?

    private var activeWorkout: Workout? { workouts.first(where: { $0.isActive }) }
    private var completed: [Workout] { workouts.filter { !$0.isActive } }
    private var recentWorkouts: [Workout] { completed.sorted { $0.startedAt > $1.startedAt } }
    private var visibleRecentWorkouts: [Workout] { showAllRecent ? recentWorkouts : Array(recentWorkouts.prefix(1)) }
    private var routinePreview: [Routine] { Array(appState.routines.prefix(6)) }
    private let routineGridSpacing: CGFloat = 14

    var body: some View {
        NavigationStack {
            ZStack {
                ExTrainTheme.background.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        headerSection

                        if let active = activeWorkout {
                            activeCard(active)
                        }

                        startCard

                        routinesSection

                        recentSection

                        weeklyProgressSection
                    }
                    .padding(.horizontal, ExTrainTheme.screenPadding)
                    .padding(.top, 12)
                    .padding(.bottom, 96)
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(isPresented: $showRoutines) {
                RoutinesView().environment(appState)
            }
            .navigationDestination(isPresented: $showExercises) {
                ExercisesView().environment(appState)
            }
            .navigationDestination(item: $selectedWorkout) { workout in
                WorkoutHistoryView(workout: workout).environment(appState)
            }
            .refreshable { await load() }
            .task { await load() }
            .onChange(of: appState.liveWorkoutId) { _, newValue in
                if newValue == nil { Task { await load() } }
            }
            .confirmationDialog("Discard active workout?", isPresented: $showDiscardConfirm) {
                Button("Discard", role: .destructive) { Task { await discardActive() } }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This will permanently delete the in-progress workout.")
            }
            .confirmationDialog("Delete this workout?", isPresented: deleteBinding, presenting: workoutToDelete) { workout in
                Button("Delete", role: .destructive) { Task { await deleteWorkout(workout) } }
                Button("Cancel", role: .cancel) {}
            } message: { _ in
                Text("This permanently removes the workout and its logged sets.")
            }
        }
    }

    // MARK: - Sections

    private var headerSection: some View {
        HStack(alignment: .center, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                Text(greeting)
                    .font(.headline.weight(.medium))
                    .foregroundStyle(ExTrainTheme.accent)
                Text("Let's train!")
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .foregroundStyle(ExTrainTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Text("Build strength. Build confidence.")
                    .font(.subheadline)
                    .foregroundStyle(ExTrainTheme.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }

            Spacer(minLength: 12)

            Button {
                Haptics.tap()
                showExercises = true
            } label: {
                ZStack {
                    Circle()
                        .fill(ExTrainTheme.surface)
                        .frame(width: 56, height: 56)
                        .overlay(Circle().stroke(ExTrainTheme.accent, lineWidth: 2.5))
                        .shadow(color: ExTrainTheme.accent.opacity(0.3), radius: 10)
                    Image(systemName: "list.bullet.rectangle.fill")
                        .font(.title3)
                        .foregroundStyle(ExTrainTheme.accent)
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Exercises")
        }
    }

    private func activeCard(_ workout: Workout) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("In Progress", systemImage: "circle.fill")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(ExTrainTheme.accent)
                Spacer()
                Text(workout.startedAt.formatted(date: .omitted, time: .shortened))
                    .font(.caption)
                    .foregroundStyle(ExTrainTheme.textTertiary)
            }

            Text(workout.displayName)
                .font(.title3.weight(.bold))
                .foregroundStyle(ExTrainTheme.textPrimary)

            HStack(spacing: 12) {
                PrimaryButton(title: "Resume", systemImage: "play.fill") {
                    Task { await appState.continueWorkout(workout) }
                }
                PrimaryButton(title: "Discard", role: .destructive) {
                    showDiscardConfirm = true
                }
            }
        }
        .exTrainCard()
        .overlay(
            RoundedRectangle(cornerRadius: ExTrainTheme.cornerRadius, style: .continuous)
                .stroke(ExTrainTheme.accent.opacity(0.4), lineWidth: 1.5)
        )
    }

    private var startCard: some View {
        Button {
            Task { await startEmpty() }
        } label: {
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(ExTrainTheme.surface)
                    .overlay(startCardBackground)
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(ExTrainTheme.accent.opacity(0.35), lineWidth: 1)
                    )

                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: 9) {
                        Text("Start Empty\nWorkout")
                            .font(.system(size: 25, weight: .bold, design: .rounded))
                            .foregroundStyle(ExTrainTheme.textPrimary)
                            .lineSpacing(2)

                        Text("Build it as you go")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(ExTrainTheme.textSecondary)

                        ZStack {
                            Circle()
                                .fill(ExTrainTheme.accentGradient)
                                .frame(width: 48, height: 48)
                                .shadow(color: ExTrainTheme.accent.opacity(0.4), radius: 12, y: 5)
                            if isStarting {
                                ProgressView().tint(.white)
                            } else {
                                Image(systemName: "arrow.right")
                                    .font(.headline.weight(.bold))
                                    .foregroundStyle(.white)
                            }
                        }
                        .padding(.top, 8)
                    }

                    Spacer()

                    Image(systemName: "figure.strengthtraining.traditional")
                        .font(.system(size: 72, weight: .regular))
                        .foregroundStyle(.white.opacity(0.2))
                        .padding(.trailing, 6)
                }
                .padding(20)
            }
            .frame(height: 172)
        }
        .buttonStyle(.plain)
        .disabled(activeWorkout != nil || isStarting)
        .opacity(activeWorkout != nil ? 0.55 : 1)
    }

    private var startCardBackground: some View {
        ZStack(alignment: .trailing) {
            LinearGradient(
                colors: [
                    ExTrainTheme.accent.opacity(0.32),
                    ExTrainTheme.surface.opacity(0.95),
                    Color.black.opacity(0.35)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            RadialGradient(
                colors: [ExTrainTheme.accent.opacity(0.42), .clear],
                center: .trailing,
                startRadius: 20,
                endRadius: 190
            )
        }
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private var routinesSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeader(title: "Your Routines", actionTitle: "Manage") {
                showRoutines = true
            }

            if appState.routines.isEmpty {
                EmptyStateView(
                    systemImage: "square.stack.3d.up",
                    title: "No routines",
                    message: "Create reusable routines to start workouts faster.",
                    actionTitle: "New routine",
                    action: { showRoutines = true }
                )
            } else {
                GeometryReader { proxy in
                    let cardSide = (proxy.size.width - routineGridSpacing) / 2
                    LazyVGrid(columns: routineGridColumns(cardSide: cardSide), spacing: routineGridSpacing) {
                        ForEach(Array(routinePreview.enumerated()), id: \.element.id) { index, routine in
                            RoutineStartCard(
                                routine: routine,
                                isWide: isWideRoutineCard(at: index),
                                cardSide: cardSide,
                                isDisabled: activeWorkout != nil || appState.isStartingWorkout,
                                isLoading: appState.isStartingWorkout
                            ) {
                                Task { await startRoutine(routine) }
                            }
                            .environment(appState)
                            .gridCellColumns(isWideRoutineCard(at: index) ? 2 : 1)
                        }
                    }
                }
                .frame(height: routineGridHeight(cardSide: routineCardSideEstimate))
            }
        }
    }

    private var recentSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeader(title: "Recent Activity", actionTitle: completed.count > 1 ? (showAllRecent ? "Show less" : "See all") : nil) {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.85)) {
                    showAllRecent.toggle()
                }
            }

            if completed.isEmpty {
                EmptyStateView(systemImage: "clock", title: "No history", message: "Finished workouts will appear here.")
            } else {
                ForEach(visibleRecentWorkouts) { workout in
                    SwipeToDelete(onDelete: { workoutToDelete = workout }, onTap: { selectedWorkout = workout }) {
                        RecentWorkoutCard(workout: workout, units: appState.units)
                    }
                }
            }
        }
    }

    private var weeklyProgressSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center) {
                Text("Weekly Progress")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(ExTrainTheme.textPrimary)

                Spacer()

                Text("This Week")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(ExTrainTheme.textSecondary)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(ExTrainTheme.surface, in: Capsule())
                    .overlay(Capsule().stroke(ExTrainTheme.cardStroke, lineWidth: 1))
            }

            HStack(spacing: 0) {
                ProgressMetricItem(systemImage: "flame.fill", value: "\(stats.thisWeekCount)", label: "Workouts")
                ProgressMetricItem(systemImage: "clock.fill", value: UnitsFormatter.compactDuration(stats.avgDurationSeconds), label: "Avg Time")
                ProgressMetricItem(systemImage: "bag.fill", value: UnitsFormatter.displayVolume(stats.thisWeekVolumeKg, units: appState.units, includeUnit: false), label: "Volume")
            }
            .padding(.vertical, 18)
            .background(ExTrainTheme.surface, in: RoundedRectangle(cornerRadius: ExTrainTheme.cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: ExTrainTheme.cornerRadius, style: .continuous)
                    .stroke(ExTrainTheme.cardStroke, lineWidth: 1)
            )
        }
    }

    // MARK: - Actions

    private func load() async {
        async let w = appState.supabase.fetchWorkouts()
        async let r = appState.refreshRoutines()
        var fetched = await w
        _ = await r
        if let active = await appState.workouts.activeWorkout(), !fetched.contains(where: { $0.id == active.id }) {
            fetched.insert(active, at: 0)
        }
        workouts = fetched
        stats = WorkoutStats.make(from: fetched)
    }

    private func startEmpty() async {
        guard !isStarting, activeWorkout == nil else { return }
        isStarting = true
        await appState.startEmptyWorkout()
        isStarting = false
    }

    private func startRoutine(_ routine: Routine) async {
        guard activeWorkout == nil, !appState.isStartingWorkout else { return }
        await appState.startWorkout(from: routine)
    }

    private func isWideRoutineCard(at index: Int) -> Bool {
        !routinePreview.count.isMultiple(of: 2) && index == routinePreview.count - 1
    }

    private var routineCardSideEstimate: CGFloat {
        (UIScreen.main.bounds.width - (ExTrainTheme.screenPadding * 2) - routineGridSpacing) / 2
    }

    private func routineGridColumns(cardSide: CGFloat) -> [GridItem] {
        [
            GridItem(.fixed(cardSide), spacing: routineGridSpacing),
            GridItem(.fixed(cardSide), spacing: routineGridSpacing)
        ]
    }

    private func routineGridHeight(cardSide: CGFloat) -> CGFloat {
        let count = routinePreview.count
        guard count > 0 else { return 0 }

        let fullSquareRows = count / 2
        let hasWideFinalCard = !count.isMultiple(of: 2)
        let rowCount = fullSquareRows + (hasWideFinalCard ? 1 : 0)
        let squareHeight = CGFloat(fullSquareRows) * cardSide
        let wideHeight = hasWideFinalCard ? cardSide / 2 : 0
        let spacingHeight = CGFloat(max(0, rowCount - 1)) * routineGridSpacing

        return squareHeight + wideHeight + spacingHeight
    }

    private var deleteBinding: Binding<Bool> {
        Binding(get: { workoutToDelete != nil }, set: { if !$0 { workoutToDelete = nil } })
    }

    private func deleteWorkout(_ workout: Workout) async {
        do {
            try await appState.workouts.discardWorkout(id: workout.id)
            if appState.minimizedWorkout?.id == workout.id || appState.liveWorkoutId == workout.id {
                appState.clearActiveWorkout()
            }
            await load()
        } catch {
            appState.handle(error)
        }
        workoutToDelete = nil
    }

    private func discardActive() async {
        guard let active = activeWorkout else { return }
        do {
            try await appState.workouts.discardWorkout(id: active.id)
            appState.clearActiveWorkout()
            await load()
        } catch {
            appState.handle(error)
        }
    }

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: Date())
        switch hour {
        case 5..<12: return "Good morning"
        case 12..<17: return "Good afternoon"
        case 17..<22: return "Good evening"
        default: return "Ready for late training"
        }
    }
}

private struct SectionHeader: View {
    var title: String
    var actionTitle: String?
    var action: () -> Void

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(.title3.weight(.bold))
                .foregroundStyle(ExTrainTheme.textPrimary)

            Spacer()

            if let actionTitle {
                Button(actionTitle) {
                    Haptics.tap()
                    action()
                }
                .font(.headline.weight(.medium))
                .foregroundStyle(ExTrainTheme.accent)
            }
        }
    }
}

private struct RoutineStartCard: View {
    @Environment(AppState.self) private var appState
    var routine: Routine
    var isWide: Bool
    var cardSide: CGFloat
    var isDisabled: Bool
    var isLoading: Bool = false
    var onStart: () -> Void

    var body: some View {
        ZStack(alignment: .topTrailing) {
            NavigationLink {
                RoutineDetailView(routine: routine).environment(appState)
            } label: {
                Group {
                    if isWide {
                        HStack(spacing: 14) {
                            routineIconBadge

                            VStack(alignment: .leading, spacing: 8) {
                                routineTitleBlock(lineLimit: 1)
                                routineMetaRow
                            }

                            Spacer(minLength: 48)
                        }
                    } else {
                        VStack(alignment: .leading, spacing: 10) {
                            routineIconBadge

                            Spacer(minLength: 14)

                            routineTitleBlock(lineLimit: 2)

                            routineMetaRow
                        }
                    }
                }
                .padding(14)
                .frame(maxWidth: .infinity, minHeight: cardHeight, maxHeight: cardHeight, alignment: .topLeading)
                .background(ExTrainTheme.surface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .stroke(ExTrainTheme.cardStroke, lineWidth: 1)
                )
            }
            .buttonStyle(.plain)

            Group {
                if isWide {
                    HStack(spacing: 8) {
                        menuButton
                        playButton(size: 42)
                    }
                } else {
                    VStack(spacing: 12) {
                        menuButton
                        Spacer()
                        playButton(size: 48)
                    }
                }
            }
            .padding(10)
        }
    }

    private var cardHeight: CGFloat {
        isWide ? cardSide / 2 : cardSide
    }

    private var menuButton: some View {
        Menu {
            NavigationLink {
                RoutineDetailView(routine: routine).environment(appState)
            } label: {
                Label("Edit", systemImage: "pencil")
            }
        } label: {
            Image(systemName: "ellipsis")
                .font(.headline.weight(.bold))
                .foregroundStyle(ExTrainTheme.textTertiary)
                .frame(width: 30, height: 30)
                .background(ExTrainTheme.surfaceElevated.opacity(0.8), in: Circle())
        }
    }

    private func playButton(size: CGFloat) -> some View {
        Button {
            guard !isLoading else { return }
            Haptics.tap()
            onStart()
        } label: {
            Group {
                if isLoading {
                    ProgressView().tint(.white)
                } else {
                    Image(systemName: "play.fill")
                        .font(.headline.weight(.bold))
                        .foregroundStyle(.white)
                }
            }
            .frame(width: size, height: size)
            .background(ExTrainTheme.accentGradient, in: Circle())
            .shadow(color: ExTrainTheme.accent.opacity(0.35), radius: 12, y: 5)
        }
        .buttonStyle(.plain)
        .disabled(isDisabled || isLoading)
        .opacity(isDisabled ? 0.45 : 1)
    }

    private var routineIconBadge: some View {
        ZStack {
            Circle()
                .fill(ExTrainTheme.accent.opacity(0.18))
                .frame(width: 48, height: 48)
            Image(systemName: routineIcon)
                .font(.title3.weight(.semibold))
                .foregroundStyle(ExTrainTheme.accent)
        }
    }

    private func routineTitleBlock(lineLimit: Int) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(routine.name)
                .font(.headline.weight(.bold))
                .foregroundStyle(ExTrainTheme.textPrimary)
                .lineLimit(lineLimit)
                .frame(maxWidth: .infinity, alignment: .leading)

            Text(routine.splitType?.label ?? "Custom")
                .font(.caption.weight(.semibold))
                .foregroundStyle(ExTrainTheme.accent)
                .lineLimit(1)
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(ExTrainTheme.accent.opacity(0.16), in: Capsule())
        }
    }

    private var routineMetaRow: some View {
        HStack(spacing: 8) {
            Image(systemName: "calendar")
                .font(.caption.weight(.semibold))
            Text("Ready")
                .lineLimit(1)
            Spacer(minLength: 8)
            Text("Start")
                .lineLimit(1)
        }
        .font(.caption.weight(.medium))
        .foregroundStyle(ExTrainTheme.textTertiary)
    }

    private var routineIcon: String {
        switch routine.splitType {
        case .legs, .lowerBody: return "figure.walk"
        case .push, .chest, .shoulders: return "figure.strengthtraining.traditional"
        case .pull, .back: return "figure.strengthtraining.functional"
        case .core: return "figure.core.training"
        default: return "dumbbell.fill"
        }
    }
}

private struct RecentWorkoutCard: View {
    var workout: Workout
    var units: Units

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(ExTrainTheme.accent.opacity(0.18))
                    .frame(width: 46, height: 46)
                Image(systemName: "dumbbell.fill")
                    .font(.headline.weight(.bold))
                    .foregroundStyle(ExTrainTheme.accent)
            }

            VStack(alignment: .leading, spacing: 5) {
                Text(workout.displayName)
                    .font(.headline.weight(.bold))
                    .foregroundStyle(ExTrainTheme.textPrimary)
                    .lineLimit(1)
                Text(workout.startedAt.formatted(date: .abbreviated, time: .shortened))
                    .font(.caption)
                    .foregroundStyle(ExTrainTheme.textTertiary)
                    .lineLimit(1)
            }

            Spacer(minLength: 10)

            VStack(alignment: .trailing, spacing: 5) {
                Text(durationText)
                    .font(.headline.weight(.bold))
                    .foregroundStyle(ExTrainTheme.textPrimary)
                Text(UnitsFormatter.displayVolume(workout.totalVolume ?? 0, units: units))
                    .font(.caption)
                    .foregroundStyle(ExTrainTheme.textTertiary)
            }

            Image(systemName: "chevron.right")
                .font(.headline.weight(.bold))
                .foregroundStyle(ExTrainTheme.textTertiary)
        }
        .padding(14)
        .background(ExTrainTheme.surface, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(ExTrainTheme.cardStroke, lineWidth: 1)
        )
    }

    private var durationText: String {
        guard let seconds = workout.durationSeconds, seconds > 0 else { return "--" }
        return UnitsFormatter.compactDuration(seconds)
    }
}

private struct ProgressMetricItem: View {
    var systemImage: String
    var value: String
    var label: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Image(systemName: systemImage)
                .font(.headline.weight(.bold))
                .foregroundStyle(ExTrainTheme.accent)
            Text(value)
                .font(.headline.weight(.bold))
                .foregroundStyle(ExTrainTheme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(label)
                .font(.caption)
                .foregroundStyle(ExTrainTheme.textTertiary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 14)
    }
}
