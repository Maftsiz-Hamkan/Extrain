//
//  ProfileView.swift
//  Extrain
//

import SwiftUI

struct ProfileView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    @State private var stats = WorkoutStats()
    @State private var units: Units = .kg
    @State private var weekStart: WeekStartDay = .deviceDefault
    @State private var showSignOutConfirm = false
    @State private var showEditName = false
    @State private var showEditCalories = false
    @State private var showEditGoal = false
    @State private var showTDEECalculator = false
    @State private var showEditWeekStart = false

    private var profile: Profile? { appState.profile }

    var body: some View {
        @Bindable var appState = appState

        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    headerCard

                    HStack(spacing: 14) {
                        StatCardView(title: "Workouts", value: "\(stats.totalWorkouts)", subtitle: "lifetime", systemImage: "dumbbell.fill", accent: true)
                        StatCardView(title: "Volume", value: VolumeFormatter.display(stats.totalVolumeKg, units: appState.units), subtitle: "lifted", systemImage: "scalemass.fill")
                    }

                    goalsCard
                    weekCard
                    appearanceCard
                    unitsCard
                    detailsCard
                    healthCard

                    Button(role: .destructive) { showSignOutConfirm = true } label: {
                        Text("Sign Out")
                            .font(.headline)
                            .foregroundStyle(ExTrainTheme.danger)
                            .frame(maxWidth: .infinity)
                            .frame(height: 54)
                            .background(ExTrainTheme.danger.opacity(0.12), in: RoundedRectangle(cornerRadius: ExTrainTheme.smallCornerRadius, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, ExTrainTheme.screenPadding)
                .padding(.vertical, 16)
            }
            .background(ExTrainTheme.background)
            .navigationTitle("Profile")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .tint(ExTrainTheme.accent)
                }
            }
            .task { await load() }
            .refreshable { await load() }
            .confirmationDialog("Sign out?", isPresented: $showSignOutConfirm) {
                Button("Sign Out", role: .destructive) { Task { await appState.signOut() } }
                Button("Cancel", role: .cancel) {}
            }
            .sheet(isPresented: $showEditName) {
                EditDisplayNameSheet(initialName: profile?.displayName ?? "")
                    .environment(appState)
                    .presentationDetents([.medium])
            }
            .sheet(isPresented: $showEditCalories) {
                EditDailyCalorieGoalSheet(initialGoal: profile?.dailyCalorieGoal ?? 2200)
                    .environment(appState)
                    .presentationDetents([.medium])
            }
            .sheet(isPresented: $showEditGoal) {
                EditTrainingGoalSheet(initialGoal: profile?.goal)
                    .environment(appState)
                    .presentationDetents([.medium])
            }
            .sheet(isPresented: $showTDEECalculator) {
                TDEECalculatorSheet()
                    .environment(appState)
            }
            .sheet(isPresented: $showEditWeekStart) {
                EditWeekStartSheet(initialDay: weekStart) { saved in
                    weekStart = saved
                    Task { await saveWeekStart(saved) }
                }
                .presentationDetents([.height(530)])
                .presentationCornerRadius(24)
            }
        }
    }

    private var headerCard: some View {
        Button {
            showEditName = true
        } label: {
            HStack(spacing: 16) {
                ZStack {
                    Circle().fill(ExTrainTheme.accentGradient).frame(width: 64, height: 64)
                    Text(profile?.initial ?? "E")
                        .font(.title.weight(.bold))
                        .foregroundStyle(.black)
                }
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(profile?.displayName ?? "Athlete")
                            .font(.title2.weight(.bold))
                            .foregroundStyle(ExTrainTheme.textPrimary)
                        Image(systemName: "pencil")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(ExTrainTheme.textTertiary)
                    }
                    Text(appState.supabase.currentEmail ?? (appState.isDemoMode ? "Demo mode" : "—"))
                        .font(.subheadline)
                        .foregroundStyle(ExTrainTheme.textSecondary)
                }
                Spacer()
            }
            .exTrainCard()
        }
        .buttonStyle(.plain)
    }

    private var goalsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Goals").font(.headline).foregroundStyle(ExTrainTheme.textPrimary)

            editableRow(label: "Training goal", value: profile?.goal?.label ?? "Not set") {
                showEditGoal = true
            }

            Divider().overlay(ExTrainTheme.separator)

            let daily = profile?.dailyCalorieGoal ?? 2200
            editableRow(label: "Daily calories", value: "\(daily) kcal") {
                showEditCalories = true
            }

            Divider().overlay(ExTrainTheme.separator)

            InfoRow(
                label: "Weekly target",
                value: "\(WeekCalendar.weeklyCalorieGoal(dailyGoal: daily).formatted()) kcal"
            )

            Divider().overlay(ExTrainTheme.separator)

            Button {
                showTDEECalculator = true
            } label: {
                HStack {
                    Image(systemName: "flame.fill")
                        .foregroundStyle(ExTrainTheme.accent)
                    Text("Calculate TDEE")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(ExTrainTheme.accent)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(ExTrainTheme.textTertiary)
                }
            }
            .buttonStyle(.plain)
        }
        .exTrainCard()
    }

    private var weekCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Week").font(.headline).foregroundStyle(ExTrainTheme.textPrimary)
            Text("Weekly calorie totals on Home reset on this day.")
                .font(.caption)
                .foregroundStyle(ExTrainTheme.textSecondary)
            editableRow(label: "Week starts on", value: weekStart.label) {
                showEditWeekStart = true
            }
        }
        .exTrainCard()
    }

    private var appearanceCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Appearance").font(.headline).foregroundStyle(ExTrainTheme.textPrimary)
            Picker("Appearance", selection: Binding(
                get: { appState.themePreference },
                set: { appState.setThemePreference($0) }
            )) {
                ForEach(ThemePreference.allCases) { theme in
                    Text(theme.label).tag(theme)
                }
            }
            .pickerStyle(.segmented)
        }
        .exTrainCard()
    }

    private var unitsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Units").font(.headline).foregroundStyle(ExTrainTheme.textPrimary)
            Picker("Units", selection: $units) {
                ForEach(Units.allCases) { u in Text(u.label).tag(u) }
            }
            .pickerStyle(.segmented)
            .onChange(of: units) { _, newValue in Task { await saveUnits(newValue) } }
        }
        .exTrainCard()
    }

    private var detailsCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Details").font(.headline).foregroundStyle(ExTrainTheme.textPrimary)
            InfoRow(label: "Body weight", value: UnitsFormatter.displayWeight(profile?.bodyWeight, units: appState.units))
            Divider().overlay(ExTrainTheme.separator)
            InfoRow(label: "Experience", value: profile?.experience?.label ?? "—")
        }
        .exTrainCard()
    }

    private var healthCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Apple Health").font(.headline).foregroundStyle(ExTrainTheme.textPrimary)
            HStack {
                Image(systemName: appState.health.isAuthorized ? "checkmark.circle.fill" : "heart.text.square")
                    .foregroundStyle(appState.health.isAuthorized ? ExTrainTheme.accent : ExTrainTheme.textTertiary)
                Text(appState.health.isAuthorized ? "Connected" : (appState.health.isAvailable ? "Not connected" : "Unavailable"))
                    .foregroundStyle(ExTrainTheme.textSecondary)
                Spacer()
                if !appState.health.isAuthorized && appState.health.isAvailable {
                    Button("Connect") { Task { await appState.health.requestAuthorization() } }
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(ExTrainTheme.accent)
                }
            }
            .font(.subheadline)
        }
        .exTrainCard()
    }

    private func editableRow(
        label: String,
        value: String,
        showsChevron: Bool = true,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack {
                Text(label)
                    .foregroundStyle(ExTrainTheme.textSecondary)
                Spacer()
                Text(value)
                    .foregroundStyle(ExTrainTheme.textPrimary)
                    .fontWeight(.medium)
                if showsChevron {
                    Image(systemName: "chevron.right")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(ExTrainTheme.textTertiary)
                }
            }
            .font(.subheadline)
        }
        .buttonStyle(.plain)
        .disabled(!showsChevron)
    }

    private func load() async {
        units = appState.units
        weekStart = WeekCalendar.weekStart(for: appState.profile)
        appState.health.refreshAuthorizationStatus()
        let workouts = await appState.supabase.fetchWorkouts()
        stats = WorkoutStats.make(from: workouts)
    }

    private func saveUnits(_ newValue: Units) async {
        guard newValue != appState.profile?.units else { return }
        await ProfileFieldSaver.save(appState: appState, patch: ProfilePatch(units: newValue))
    }

    private func saveWeekStart(_ newValue: WeekStartDay) async {
        guard newValue != appState.profile?.weekStartDay else { return }
        await ProfileFieldSaver.save(appState: appState, patch: ProfilePatch(weekStartDay: newValue))
        Haptics.selection()
    }
}
