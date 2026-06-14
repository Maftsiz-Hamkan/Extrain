//
//  HealthActivitiesSheet.swift
//  Extrain
//

import SwiftUI

struct HealthActivitiesSheet: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    @State private var selectedDate = Date()
    @State private var activities: [HealthActivity] = []
    @State private var isLoading = true

    private var totalKcal: Double {
        activities.compactMap(\.caloriesKcal).reduce(0, +)
    }

    private var isToday: Bool { Calendar.current.isDateInToday(selectedDate) }

    private var relativeDayLabel: String {
        let cal = Calendar.current
        if cal.isDateInToday(selectedDate) { return "Today" }
        if cal.isDateInYesterday(selectedDate) { return "Yesterday" }
        return selectedDate.formatted(.dateTime.weekday(.wide))
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                dateNavigator
                    .padding(.horizontal, ExTrainTheme.screenPadding)
                    .padding(.top, 8)
                    .padding(.bottom, 12)

                Group {
                    if !appState.health.isAvailable {
                        unavailableState
                    } else if isLoading {
                        ProgressView()
                            .tint(ExTrainTheme.accent)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else if activities.isEmpty {
                        emptyState
                    } else {
                        activitiesList
                    }
                }
            }
            .background(ExTrainTheme.background)
            .navigationTitle("Activity")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .task(id: selectedDate) { await load() }
    }

    private var dateNavigator: some View {
        HStack {
            Button { shiftDay(by: -1) } label: {
                Image(systemName: "chevron.left")
                    .font(.headline)
                    .foregroundStyle(ExTrainTheme.textPrimary)
                    .frame(width: 40, height: 40)
                    .background(ExTrainTheme.surface, in: Circle())
            }

            Spacer()

            VStack(spacing: 2) {
                Text(relativeDayLabel)
                    .font(.headline)
                    .foregroundStyle(ExTrainTheme.textPrimary)
                Text(selectedDate.formatted(.dateTime.weekday(.wide).month().day()))
                    .font(.caption)
                    .foregroundStyle(ExTrainTheme.textTertiary)
            }

            Spacer()

            Button { shiftDay(by: 1) } label: {
                Image(systemName: "chevron.right")
                    .font(.headline)
                    .foregroundStyle(isToday ? ExTrainTheme.textTertiary.opacity(0.35) : ExTrainTheme.textPrimary)
                    .frame(width: 40, height: 40)
                    .background(ExTrainTheme.surface, in: Circle())
            }
            .disabled(isToday)
        }
    }

    private var activitiesList: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                summaryCard

                SectionTitle("Workouts from Health")
                    .padding(.top, 4)

                ForEach(activities) { activity in
                    activityRow(activity)
                }
            }
            .padding(.horizontal, ExTrainTheme.screenPadding)
            .padding(.bottom, 16)
        }
    }

    private var summaryCard: some View {
        HStack(spacing: 20) {
            summaryItem(value: "\(activities.count)", label: "Workouts")
            if totalKcal > 0 {
                summaryItem(
                    value: UnitsFormatter.trimmedNumber(totalKcal, maxFractionDigits: 0),
                    label: "kcal burned"
                )
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .exTrainCard()
    }

    private func summaryItem(value: String, label: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value)
                .font(.title2.weight(.bold))
                .foregroundStyle(ExTrainTheme.textPrimary)
            Text(label.uppercased())
                .font(.caption2.weight(.semibold))
                .foregroundStyle(ExTrainTheme.textTertiary)
        }
    }

    private func activityRow(_ activity: HealthActivity) -> some View {
        HStack(alignment: .top, spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(ExTrainTheme.accent.opacity(0.15))
                    .frame(width: 46, height: 46)
                Image(systemName: activity.systemImage)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(ExTrainTheme.accent)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(activity.title)
                    .font(.headline)
                    .foregroundStyle(ExTrainTheme.textPrimary)

                HStack(spacing: 12) {
                    Label(activity.formattedDuration, systemImage: "clock")
                    if let kcal = activity.formattedCalories {
                        Label(kcal, systemImage: "flame.fill")
                    }
                    if let dist = activity.formattedDistance {
                        Label(dist, systemImage: "map")
                    }
                }
                .font(.caption.weight(.medium))
                .foregroundStyle(ExTrainTheme.textSecondary)

                Text(activity.startDate.formatted(date: .omitted, time: .shortened))
                    .font(.caption2)
                    .foregroundStyle(ExTrainTheme.textTertiary)

                if let source = activity.sourceName, !source.isEmpty {
                    Text(source)
                        .font(.caption2)
                        .foregroundStyle(ExTrainTheme.textTertiary)
                }
            }
            Spacer(minLength: 0)
        }
        .exTrainCard()
    }

    private var emptyState: some View {
        EmptyStateView(
            systemImage: "figure.run",
            title: emptyTitle,
            message: emptyMessage,
            actionTitle: emptyActionTitle,
            action: emptyAction
        )
        .padding(ExTrainTheme.screenPadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var unavailableState: some View {
        EmptyStateView(
            systemImage: "heart.text.square",
            title: "Health not available",
            message: "Apple Health is not available on this device."
        )
        .padding(ExTrainTheme.screenPadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var emptyTitle: String {
        isToday ? "No activity today" : "No activity"
    }

    private var emptyMessage: String {
        if appState.health.isAuthorized {
            if isToday {
                return "Workouts from Apple Watch, Fitness, or other apps will appear here once logged to Health."
            }
            return "No workouts were recorded in Health on this day."
        }
        return "Connect Apple Health to see runs, walks, strength sessions, and calories burned."
    }

    private var emptyActionTitle: String? {
        appState.health.isAuthorized ? nil : "Connect Health"
    }

    private var emptyAction: (() -> Void)? {
        guard !appState.health.isAuthorized else { return nil }
        return {
            Task {
                await appState.health.requestAuthorization()
                await load()
            }
        }
    }

    private func shiftDay(by days: Int) {
        let cal = Calendar.current
        guard let newDate = cal.date(byAdding: .day, value: days, to: selectedDate) else { return }
        if days > 0, cal.startOfDay(for: newDate) > cal.startOfDay(for: Date()) { return }
        Haptics.tap()
        selectedDate = newDate
    }

    private func load() async {
        isLoading = true
        appState.health.refreshAuthorizationStatus()
        activities = await appState.health.workouts(on: selectedDate)
        if !activities.isEmpty {
            appState.health.markConnectedIfNeeded()
        }
        isLoading = false
    }
}
