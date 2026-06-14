//
//  OnboardingView.swift
//  Extrain
//
//  Intentionally minimal: pick units + enter body weight → Finish.
//

import SwiftUI

struct OnboardingView: View {
    @Environment(AppState.self) private var appState

    @State private var displayName = ""
    @State private var units: Units = .kg
    @State private var weightText = ""
    @State private var isWorking = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Let's set you up")
                        .font(.largeTitle.weight(.bold))
                        .foregroundStyle(ExTrainTheme.textPrimary)
                    Text("Just two things — you can change them later.")
                        .font(.subheadline)
                        .foregroundStyle(ExTrainTheme.textSecondary)
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text("Your name").font(.headline).foregroundStyle(ExTrainTheme.textPrimary)
                    NumericField(placeholder: "Optional", text: $displayName, keyboard: .default)
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text("Units").font(.headline).foregroundStyle(ExTrainTheme.textPrimary)
                    Picker("Units", selection: $units) {
                        ForEach(Units.allCases) { unit in
                            Text(unit.label).tag(unit)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                VStack(alignment: .leading, spacing: 10) {
                    Text("Body weight").font(.headline).foregroundStyle(ExTrainTheme.textPrimary)
                    HStack {
                        NumericField(placeholder: "e.g. 75", text: $weightText)
                        Text(units.label)
                            .font(.headline)
                            .foregroundStyle(ExTrainTheme.textSecondary)
                    }
                }

                PrimaryButton(title: "Finish", isLoading: isWorking, isEnabled: true) {
                    Task { await finish() }
                }

                Button("Sign out") {
                    Task { await appState.signOut() }
                }
                .font(.subheadline)
                .foregroundStyle(ExTrainTheme.textTertiary)
                .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, ExTrainTheme.screenPadding)
            .padding(.vertical, 50)
        }
        .scrollDismissesKeyboard(.interactively)
        .task {
            await appState.health.requestAuthorization()
        }
    }

    private func finish() async {
        guard let uid = appState.supabase.currentUserId else {
            appState.presentError("You're not signed in.")
            return
        }
        isWorking = true
        defer { isWorking = false }

        let weightInput = UnitsFormatter.parseDecimal(weightText)
        let weightKg = weightInput.map { UnitsFormatter.toKg($0, units: units) }
        let name = displayName.trimmingCharacters(in: .whitespaces)

        let payload = ProfileUpsert(
            id: uid,
            displayName: name.isEmpty ? nil : name,
            units: units,
            bodyWeight: weightKg,
            dailyCalorieGoal: appState.profile?.dailyCalorieGoal ?? 2200,
            onboarded: true
        )

        do {
            try await appState.supabase.upsertProfile(payload)
            if let weightKg {
                await appState.health.saveBodyWeight(kg: weightKg)
            }
            Haptics.success()
            await appState.reloadProfile()
            appState.didFinishOnboarding()
        } catch {
            appState.handle(error)
        }
    }
}
