//
//  ProfileEditSheets.swift
//  Extrain
//

import SwiftUI

// MARK: - Display name

struct EditDisplayNameSheet: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    @State private var name: String
    @State private var isSaving = false

    init(initialName: String) {
        _name = State(initialValue: initialName)
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                Text("This name appears on your home screen greeting.")
                    .font(.subheadline)
                    .foregroundStyle(ExTrainTheme.textSecondary)
                NumericField(placeholder: "Your name", text: $name, keyboard: .default)
            }
            .padding(ExTrainTheme.screenPadding)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(ExTrainTheme.background)
            .navigationTitle("Edit Name")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { Task { await save() } }
                        .disabled(isSaving || name.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
        }
    }

    private func save() async {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        isSaving = true
        defer { isSaving = false }
        await ProfileFieldSaver.save(appState: appState, patch: ProfilePatch(displayName: trimmed))
        Haptics.success()
        dismiss()
    }
}

// MARK: - Daily calories

struct EditDailyCalorieGoalSheet: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    @State private var caloriesText: String
    @State private var isSaving = false

    init(initialGoal: Int) {
        _caloriesText = State(initialValue: "\(initialGoal)")
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                Text("Your weekly target is daily goal × 7 and resets on your chosen week-start day.")
                    .font(.subheadline)
                    .foregroundStyle(ExTrainTheme.textSecondary)
                NumericField(placeholder: "e.g. 2000", text: $caloriesText, keyboard: .numberPad)
                if let daily = Int(caloriesText), daily > 0 {
                    Text("Weekly target: \((daily * 7).formatted()) kcal")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(ExTrainTheme.accent)
                }
            }
            .padding(ExTrainTheme.screenPadding)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(ExTrainTheme.background)
            .navigationTitle("Daily Calories")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { Task { await save() } }
                        .disabled(isSaving)
                }
            }
        }
    }

    private func save() async {
        guard let value = Int(caloriesText), value > 0 else {
            appState.presentError("Enter a valid calorie goal.")
            return
        }
        isSaving = true
        defer { isSaving = false }
        await ProfileFieldSaver.save(appState: appState, patch: ProfilePatch(dailyCalorieGoal: value))
        Haptics.success()
        dismiss()
    }
}

// MARK: - Week start day

struct EditWeekStartSheet: View {
    @Environment(\.dismiss) private var dismiss

    @State private var selection: WeekStartDay
    var onSave: (WeekStartDay) -> Void

    init(initialDay: WeekStartDay, onSave: @escaping (WeekStartDay) -> Void) {
        _selection = State(initialValue: initialDay)
        self.onSave = onSave
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 10) {
                Text("Weekly calorie totals on the Home screen reset on this day.")
                    .font(.subheadline)
                    .foregroundStyle(ExTrainTheme.textSecondary)
                    .padding(.bottom, 4)

                ForEach(WeekStartDay.allCases) { day in
                    Button {
                        selection = day
                        onSave(day)
                        Haptics.selection()
                        dismiss()
                    } label: {
                        HStack(spacing: 12) {
                            Text(day.label)
                                .font(.subheadline)
                                .foregroundStyle(selection == day ? ExTrainTheme.accent : ExTrainTheme.textPrimary)
                            Spacer()
                            Image(systemName: selection == day ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(selection == day ? ExTrainTheme.accent : ExTrainTheme.textTertiary)
                        }
                        .padding(.vertical, 4)
                    }
                    .buttonStyle(.plain)

                    if day != WeekStartDay.allCases.last {
                        Divider().overlay(ExTrainTheme.separator)
                    }
                }

                Spacer()
            }
            .padding(ExTrainTheme.screenPadding)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(ExTrainTheme.background)
            .navigationTitle("Week Starts On")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                        .tint(ExTrainTheme.accent)
                }
            }
        }
    }
}

// MARK: - Training goal

struct EditTrainingGoalSheet: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    @State private var goal: Goal
    @State private var isSaving = false

    init(initialGoal: Goal?) {
        _goal = State(initialValue: initialGoal ?? .maintain)
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                Text("What's your primary training focus?")
                    .font(.subheadline)
                    .foregroundStyle(ExTrainTheme.textSecondary)
                Picker("Goal", selection: $goal) {
                    ForEach(Goal.allCases) { g in
                        Text(g.label).tag(g)
                    }
                }
                .pickerStyle(.inline)
                .labelsHidden()
            }
            .padding(ExTrainTheme.screenPadding)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(ExTrainTheme.background)
            .navigationTitle("Training Goal")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { Task { await save() } }
                        .disabled(isSaving)
                }
            }
        }
    }

    private func save() async {
        isSaving = true
        defer { isSaving = false }
        await ProfileFieldSaver.save(appState: appState, patch: ProfilePatch(goal: goal))
        Haptics.success()
        dismiss()
    }
}

// MARK: - Nutrition calorie goal (with TDEE link)

struct NutritionGoalEditSheet: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    @State private var goalText: String
    @State private var isSaving = false
    @State private var showTDEE = false

    init(currentGoal: Int) {
        _goalText = State(initialValue: "\(currentGoal)")
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                NumericField(placeholder: "e.g. 2000", text: $goalText, keyboard: .numberPad)

                if let daily = Int(goalText), daily > 0 {
                    Text("Weekly target: \((daily * 7).formatted()) kcal")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(ExTrainTheme.accent)
                }

                Spacer()

                Divider().overlay(ExTrainTheme.separator)

                Button { showTDEE = true } label: {
                    HStack {
                        Image(systemName: "flame.fill")
                            .foregroundStyle(ExTrainTheme.accent)
                        Text("Calculate with TDEE Calculator")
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
            .padding(ExTrainTheme.screenPadding)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(ExTrainTheme.background)
            .navigationTitle("Daily Calories")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { Task { await save() } }
                        .disabled(isSaving || (Int(goalText) ?? 0) <= 0)
                        .tint(ExTrainTheme.accent)
                }
            }
            .sheet(isPresented: $showTDEE) {
                TDEECalculatorSheet()
                    .environment(appState)
            }
        }
    }

    private func save() async {
        guard let value = Int(goalText), value > 0 else { return }
        isSaving = true
        defer { isSaving = false }
        await ProfileFieldSaver.save(appState: appState, patch: ProfilePatch(dailyCalorieGoal: value))
        Haptics.success()
        dismiss()
    }
}

// MARK: - Shared save helper

enum ProfileFieldSaver {
    @MainActor
    static func save(appState: AppState, patch: ProfilePatch) async {
        if appState.isDemoMode || !appState.supabase.isConfigured {
            applyLocally(patch, to: appState)
            return
        }
        do {
            try await appState.supabase.updateProfileFields(patch)
            await appState.reloadProfile()
        } catch {
            appState.handle(error)
        }
    }

    @MainActor
    private static func applyLocally(_ patch: ProfilePatch, to appState: AppState) {
        guard var profile = appState.profile else { return }
        if let name = patch.displayName { profile.displayName = name }
        if let units = patch.units { profile.units = units }
        if let goal = patch.goal { profile.goal = goal }
        if let calories = patch.dailyCalorieGoal { profile.dailyCalorieGoal = calories }
        if let weekStart = patch.weekStartDay { profile.weekStartDay = weekStart }
        if let weight = patch.bodyWeight { profile.bodyWeight = weight }
        appState.profile = profile
    }
}
