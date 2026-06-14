//
//  HomeView.swift
//  Extrain
//

import SwiftUI

struct HomeView: View {
    @Environment(AppState.self) private var appState

    @State private var workouts: [Workout] = []
    @State private var stats = WorkoutStats()
    @State private var showLogWeight = false
    @State private var isStarting = false
    @State private var showActivitiesSheet = false
    @State private var showProfile = false
    @State private var showWeeklyCalories = false
    @State private var todayActivities: [HealthActivity] = []
    @State private var weeklyCaloriesConsumed = 0

    private let columns = [GridItem(.flexible(), spacing: 14), GridItem(.flexible(), spacing: 14)]

    private var weekStart: WeekStartDay { WeekCalendar.weekStart(for: appState.profile) }
    private var weekBounds: (start: Date, end: Date) {
        WeekCalendar.weekBounds(weekStartsOn: weekStart)
    }
    private var weeklyCalorieGoal: Int {
        WeekCalendar.weeklyCalorieGoal(dailyGoal: appState.profile?.dailyCalorieGoal)
    }

    var body: some View {
        NavigationStack {
            content
                .toolbar(.hidden, for: .navigationBar)
        }
    }

    private var content: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                ScreenHeaderView(
                    title: "Hi, \(appState.profile?.firstName ?? "there")",
                    subtitle: greeting,
                    trailing: { profileHeaderButton }
                )

                LazyVGrid(columns: columns, spacing: 14) {
                    StatCardView(title: "Streak", value: "\(stats.currentStreakDays)d", subtitle: "current", systemImage: "flame.fill", accent: true)
                    StatCardView(title: "This Week", value: "\(stats.thisWeekCount)", subtitle: VolumeFormatter.display(stats.thisWeekVolumeKg, units: appState.units), systemImage: "calendar")
                    StatCardView(title: "This Month", value: "\(stats.thisMonthCount)", subtitle: "workouts", systemImage: "chart.bar.fill")
                    Button {
                        Haptics.tap()
                        showActivitiesSheet = true
                    } label: {
                        StatCardView(
                            title: "Activity",
                            value: activityCardValue,
                            subtitle: activityCardSubtitle,
                            systemImage: "heart.text.square.fill"
                        )
                    }
                    .buttonStyle(.plain)
                }

                WeeklyCalorieCard(
                    consumed: weeklyCaloriesConsumed,
                    weeklyGoal: weeklyCalorieGoal,
                    weekRangeLabel: WeekCalendar.weekRangeLabel(
                        start: weekBounds.start,
                        end: weekBounds.end,
                        weekStartsOn: weekStart
                    ),
                    daysElapsed: WeekCalendar.daysElapsedInWeek(start: weekBounds.start)
                ) {
                    Haptics.tap()
                    showWeeklyCalories = true
                }

                quickActions
            }
            .padding(.horizontal, ExTrainTheme.screenPadding)
            .padding(.vertical, 16)
        }
        .refreshable { await load() }
        .task { await load() }
        .sheet(isPresented: $showLogWeight) {
            LogWeightSheet { await load() }
                .environment(appState)
                .presentationDetents([.height(320)])
        }
        .sheet(isPresented: $showActivitiesSheet) {
            HealthActivitiesSheet()
                .environment(appState)
                .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $showProfile) {
            ProfileView()
                .environment(appState)
                .presentationDetents([.large])
        }
        .onChange(of: showActivitiesSheet) { _, isOpen in
            if !isOpen { Task { await loadTodayActivities() } }
        }
        .onChange(of: showProfile) { _, isOpen in
            if !isOpen { Task { await loadWeeklyCalories() } }
        }
        .navigationDestination(isPresented: $showWeeklyCalories) {
            WeeklyCalorieDetailView(
                weekStart: weekBounds.start,
                weekEnd: weekBounds.end,
                weekStartsOn: weekStart,
                weeklyGoal: weeklyCalorieGoal
            )
            .environment(appState)
        }
        .onChange(of: showWeeklyCalories) { _, isOpen in
            if !isOpen { Task { await loadWeeklyCalories() } }
        }
    }

    // MARK: - Sections

    private var profileHeaderButton: some View {
        Button {
            Haptics.tap()
            showProfile = true
        } label: {
            ZStack {
                Circle()
                    .fill(ExTrainTheme.surface)
                    .frame(width: 44, height: 44)
                Image(systemName: "person.crop.circle.fill")
                    .font(.system(size: 28))
                    .foregroundStyle(ExTrainTheme.accent)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Profile and settings")
    }

    private var quickActions: some View {
        HStack(spacing: 12) {
            QuickAction(title: "Start", systemImage: "play.circle.fill") {
                Task { await startEmpty() }
            }
            QuickAction(title: "Routines", systemImage: "square.stack.3d.up.fill") {
                appState.selectedTab = .workout
            }
            QuickAction(title: "Log Weight", systemImage: "scalemass.fill") {
                showLogWeight = true
            }
        }
    }

    private func load() async {
        let fetched = await appState.supabase.fetchWorkouts()
        workouts = fetched
        stats = WorkoutStats.make(from: fetched)
        await loadTodayActivities()
        await loadWeeklyCalories()
    }

    private func loadWeeklyCalories() async {
        let bounds = weekBounds
        weeklyCaloriesConsumed = await appState.supabase.fetchTotalCalories(
            from: bounds.start,
            to: bounds.end
        )
    }

    // MARK: - Helpers

    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: Date())
        switch hour {
        case 5..<12: return "Good morning"
        case 12..<17: return "Good afternoon"
        case 17..<22: return "Good evening"
        default: return "Burning the midnight oil"
        }
    }

    private var activityCardValue: String {
        guard appState.health.isAvailable else { return "—" }
        if todayActivities.isEmpty { return "0" }
        return "\(todayActivities.count)"
    }

    private var activityCardSubtitle: String {
        guard appState.health.isAvailable else { return "Health unavailable" }
        if !appState.health.isAuthorized { return "Tap to connect" }
        if todayActivities.isEmpty { return "None today · tap" }
        let kcal = todayActivities.compactMap(\.caloriesKcal).reduce(0, +)
        if kcal > 0 {
            return "\(UnitsFormatter.trimmedNumber(kcal, maxFractionDigits: 0)) kcal · tap"
        }
        return "From Apple Health"
    }

    private func loadTodayActivities() async {
        guard appState.health.isAvailable else {
            todayActivities = []
            return
        }
        appState.health.refreshAuthorizationStatus()
        todayActivities = await appState.health.workoutsToday()
        if !todayActivities.isEmpty {
            appState.health.markConnectedIfNeeded()
        }
    }

    private func startEmpty() async {
        guard !isStarting else { return }
        isStarting = true
        await appState.startEmptyWorkout()
        isStarting = false
    }
}

private struct QuickAction: View {
    var title: String
    var systemImage: String
    var action: () -> Void

    var body: some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            VStack(spacing: 8) {
                Image(systemName: systemImage)
                    .font(.title2)
                    .foregroundStyle(ExTrainTheme.accent)
                Text(title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(ExTrainTheme.textSecondary)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 16)
            .background(ExTrainTheme.surface, in: RoundedRectangle(cornerRadius: ExTrainTheme.smallCornerRadius, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}

/// Shared row for showing a completed workout summary.
struct WorkoutRowView: View {
    var workout: Workout
    var units: Units

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(ExTrainTheme.accent.opacity(0.15))
                    .frame(width: 46, height: 46)
                Image(systemName: "dumbbell.fill")
                    .foregroundStyle(ExTrainTheme.accent)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(workout.displayName)
                    .font(.headline)
                    .foregroundStyle(ExTrainTheme.textPrimary)
                Text(workout.startedAt.formatted(date: .abbreviated, time: .shortened))
                    .font(.caption)
                    .foregroundStyle(ExTrainTheme.textTertiary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 3) {
                if let d = workout.durationSeconds {
                    Text(UnitsFormatter.compactDuration(d))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(ExTrainTheme.textPrimary)
                }
                Text(VolumeFormatter.display(workout.totalVolume ?? 0, units: units))
                    .font(.caption)
                    .foregroundStyle(ExTrainTheme.textTertiary)
            }
        }
        .exTrainCard()
    }
}
