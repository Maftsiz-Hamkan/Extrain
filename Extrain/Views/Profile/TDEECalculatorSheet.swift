//
//  TDEECalculatorSheet.swift
//  Extrain
//

import SwiftUI

struct TDEECalculatorSheet: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    // MARK: - Local enums

    private enum Sex: String, CaseIterable, Identifiable {
        case male = "Male"
        case female = "Female"
        var id: String { rawValue }
    }

    private enum ActivityLevel: String, CaseIterable, Identifiable {
        case sedentary = "Sedentary"
        case light = "Light"
        case moderate = "Moderate"
        case active = "Active"
        case veryActive = "Very Active"
        var id: String { rawValue }
        var factor: Double {
            switch self {
            case .sedentary: return 1.2
            case .light: return 1.375
            case .moderate: return 1.55
            case .active: return 1.725
            case .veryActive: return 1.9
            }
        }
        var description: String {
            switch self {
            case .sedentary: return "Little or no exercise"
            case .light: return "1–3 days/week"
            case .moderate: return "3–5 days/week"
            case .active: return "6–7 days/week"
            case .veryActive: return "Intense daily exercise"
            }
        }
    }

    private enum CalorieGoalMode: String, CaseIterable, Identifiable {
        case lose = "Lose"
        case maintain = "Maintain"
        case gain = "Gain"
        var id: String { rawValue }
        var adjustment: Int {
            switch self {
            case .lose: return -500
            case .maintain: return 0
            case .gain: return 300
            }
        }
    }

    // MARK: - State

    @State private var ageText: String = ""
    @State private var sex: Sex = .male
    @State private var weightText: String = ""
    @State private var heightText: String = ""       // cm (metric)
    @State private var heightFeetText: String = ""   // ft (imperial)
    @State private var heightInchesText: String = "" // in (imperial)
    @State private var activityLevel: ActivityLevel = .moderate
    @State private var calorieGoal: CalorieGoalMode = .maintain
    @State private var isSaving = false

    private var units: Units { appState.units }
    private var isImperial: Bool { units == .lbs }

    // MARK: - TDEE Calculation (Mifflin-St Jeor)

    private var baseTDEE: Int? {
        guard let age = Int(ageText), age > 0, age < 120,
              let weightDisplay = UnitsFormatter.parseDecimal(weightText), weightDisplay > 0
        else { return nil }

        let weightKg = isImperial ? weightDisplay / UnitsFormatter.lbsPerKg : weightDisplay

        let heightCm: Double
        if isImperial {
            let feet = Double(Int(heightFeetText) ?? 0)
            let inches = UnitsFormatter.parseDecimal(heightInchesText) ?? 0
            let totalInches = feet * 12 + inches
            guard totalInches > 0 else { return nil }
            heightCm = totalInches * 2.54
        } else {
            guard let h = UnitsFormatter.parseDecimal(heightText), h > 0 else { return nil }
            heightCm = h
        }

        let bmr: Double = switch sex {
        case .male:   10 * weightKg + 6.25 * heightCm - 5 * Double(age) + 5
        case .female: 10 * weightKg + 6.25 * heightCm - 5 * Double(age) - 161
        }

        return max(1000, Int((bmr * activityLevel.factor).rounded()))
    }

    private var targetCalories: Int? {
        guard let base = baseTDEE else { return nil }
        return max(1200, base + calorieGoal.adjustment)
    }

    // MARK: - Body

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    detailsSection
                    activitySection
                    goalSection
                    if let result = targetCalories {
                        resultSection(calories: result)
                    }
                }
                .padding(.horizontal, ExTrainTheme.screenPadding)
                .padding(.vertical, 16)
            }
            .background(ExTrainTheme.background)
            .navigationTitle("TDEE Calculator")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                        .tint(ExTrainTheme.accent)
                }
            }
            .onAppear { prefill() }
        }
    }

    // MARK: - Sections

    private var detailsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Your Details")
                .font(.headline)
                .foregroundStyle(ExTrainTheme.textPrimary)

            HStack {
                Text("Sex")
                    .font(.subheadline)
                    .foregroundStyle(ExTrainTheme.textSecondary)
                Spacer()
                Picker("Sex", selection: $sex) {
                    ForEach(Sex.allCases) { s in Text(s.rawValue).tag(s) }
                }
                .pickerStyle(.segmented)
                .frame(width: 160)
            }

            Divider().overlay(ExTrainTheme.separator)

            HStack {
                Text("Age")
                    .font(.subheadline)
                    .foregroundStyle(ExTrainTheme.textSecondary)
                Spacer()
                NumericField(placeholder: "years", text: $ageText, keyboard: .numberPad)
                    .frame(width: 100)
            }

            Divider().overlay(ExTrainTheme.separator)

            HStack(spacing: 8) {
                Text("Weight")
                    .font(.subheadline)
                    .foregroundStyle(ExTrainTheme.textSecondary)
                Spacer()
                NumericField(placeholder: "0", text: $weightText, keyboard: .decimalPad)
                    .frame(width: 90)
                Text(units.label)
                    .font(.subheadline)
                    .foregroundStyle(ExTrainTheme.textTertiary)
                    .frame(width: 28, alignment: .leading)
            }

            Divider().overlay(ExTrainTheme.separator)

            HStack(spacing: 8) {
                Text("Height")
                    .font(.subheadline)
                    .foregroundStyle(ExTrainTheme.textSecondary)
                Spacer()
                if isImperial {
                    NumericField(placeholder: "0", text: $heightFeetText, keyboard: .numberPad)
                        .frame(width: 60)
                    Text("ft")
                        .font(.subheadline)
                        .foregroundStyle(ExTrainTheme.textTertiary)
                    NumericField(placeholder: "0", text: $heightInchesText, keyboard: .decimalPad)
                        .frame(width: 60)
                    Text("in")
                        .font(.subheadline)
                        .foregroundStyle(ExTrainTheme.textTertiary)
                } else {
                    NumericField(placeholder: "0", text: $heightText, keyboard: .decimalPad)
                        .frame(width: 90)
                    Text("cm")
                        .font(.subheadline)
                        .foregroundStyle(ExTrainTheme.textTertiary)
                        .frame(width: 28, alignment: .leading)
                }
            }
        }
        .exTrainCard()
    }

    private var activitySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Activity Level")
                .font(.headline)
                .foregroundStyle(ExTrainTheme.textPrimary)

            ForEach(ActivityLevel.allCases) { level in
                Button {
                    activityLevel = level
                    Haptics.selection()
                } label: {
                    HStack(spacing: 12) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(level.rawValue)
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(activityLevel == level ? ExTrainTheme.accent : ExTrainTheme.textPrimary)
                            Text(level.description)
                                .font(.caption)
                                .foregroundStyle(ExTrainTheme.textSecondary)
                        }
                        Spacer()
                        Image(systemName: activityLevel == level ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(activityLevel == level ? ExTrainTheme.accent : ExTrainTheme.textTertiary)
                    }
                    .padding(.vertical, 2)
                }
                .buttonStyle(.plain)

                if level != ActivityLevel.allCases.last {
                    Divider().overlay(ExTrainTheme.separator)
                }
            }
        }
        .exTrainCard()
    }

    private var goalSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Calorie Goal")
                .font(.headline)
                .foregroundStyle(ExTrainTheme.textPrimary)

            HStack(spacing: 10) {
                ForEach(CalorieGoalMode.allCases) { mode in
                    let isSelected = calorieGoal == mode
                    Button {
                        calorieGoal = mode
                        Haptics.selection()
                    } label: {
                        VStack(spacing: 4) {
                            Text(mode.rawValue)
                                .font(.subheadline.weight(.semibold))
                            let adj = mode.adjustment
                            Text(adj == 0 ? "TDEE" : (adj > 0 ? "+\(adj)" : "\(adj)") + " kcal")
                                .font(.caption2)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(
                            RoundedRectangle(cornerRadius: ExTrainTheme.smallCornerRadius, style: .continuous)
                                .fill(isSelected ? ExTrainTheme.accent.opacity(0.15) : ExTrainTheme.surfaceElevated)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: ExTrainTheme.smallCornerRadius, style: .continuous)
                                .strokeBorder(isSelected ? ExTrainTheme.accent : Color.clear, lineWidth: 1.5)
                        )
                        .foregroundStyle(isSelected ? ExTrainTheme.accent : ExTrainTheme.textSecondary)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .exTrainCard()
    }

    private func resultSection(calories: Int) -> some View {
        VStack(spacing: 16) {
            VStack(spacing: 8) {
                Text("Daily Calorie Target")
                    .font(.subheadline)
                    .foregroundStyle(ExTrainTheme.textSecondary)

                Text("\(calories)")
                    .font(.system(size: 60, weight: .bold, design: .rounded))
                    .foregroundStyle(ExTrainTheme.accent)

                Text("kcal / day")
                    .font(.subheadline)
                    .foregroundStyle(ExTrainTheme.textSecondary)

                if let base = baseTDEE, calorieGoal.adjustment != 0 {
                    Text("TDEE: \(base) kcal  ·  adjusted \(calorieGoal.adjustment > 0 ? "+" : "")\(calorieGoal.adjustment) kcal")
                        .font(.caption)
                        .foregroundStyle(ExTrainTheme.textTertiary)
                        .padding(.top, 2)
                }

                Text("People with **higher** body fat need **fewer** calories to maintain, while those with **lower** body fat need **more**.")
                    .font(.caption)
                    .foregroundStyle(ExTrainTheme.textTertiary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 8)
                    .padding(.top, 6)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 28)
            .exTrainCard()

            Button {
                Task { await setAsGoal(calories) }
            } label: {
                Group {
                    if isSaving {
                        ProgressView().tint(.black)
                    } else {
                        Text("Set as Daily Calorie Goal")
                            .font(.headline)
                    }
                }
                .frame(maxWidth: .infinity)
                .frame(height: 54)
                .background(ExTrainTheme.accentGradient, in: RoundedRectangle(cornerRadius: ExTrainTheme.smallCornerRadius, style: .continuous))
                .foregroundStyle(.black)
            }
            .buttonStyle(.plain)
            .disabled(isSaving)
        }
    }

    // MARK: - Helpers

    private func prefill() {
        guard let profile = appState.profile else { return }
        if let age = profile.age { ageText = "\(age)" }
        if let weight = profile.bodyWeight {
            let display = UnitsFormatter.fromKg(weight, units: units)
            weightText = UnitsFormatter.trimmedNumber(display)
        }
        if let height = profile.height {
            if isImperial {
                let totalInches = height / 2.54
                heightFeetText = "\(Int(totalInches / 12))"
                let remaining = totalInches.truncatingRemainder(dividingBy: 12)
                heightInchesText = UnitsFormatter.trimmedNumber(remaining, maxFractionDigits: 1)
            } else {
                heightText = UnitsFormatter.trimmedNumber(height)
            }
        }
        if let goal = profile.goal {
            switch goal {
            case .lose_fat:                    calorieGoal = .lose
            case .build_muscle, .get_stronger: calorieGoal = .gain
            case .maintain:                    calorieGoal = .maintain
            }
        }
    }

    private func setAsGoal(_ calories: Int) async {
        isSaving = true
        defer { isSaving = false }
        await ProfileFieldSaver.save(appState: appState, patch: ProfilePatch(dailyCalorieGoal: calories))
        Haptics.success()
        dismiss()
    }
}
