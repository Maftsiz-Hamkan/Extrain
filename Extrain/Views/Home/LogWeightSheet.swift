//
//  LogWeightSheet.swift
//  Extrain
//

import SwiftUI

struct LogWeightSheet: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    var onSaved: () async -> Void

    @State private var weightText = ""
    @State private var isWorking = false

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Log Body Weight")
                .font(.title2.weight(.bold))
                .foregroundStyle(ExTrainTheme.textPrimary)

            HStack {
                NumericField(placeholder: "e.g. 75", text: $weightText)
                Text(appState.units.label)
                    .font(.headline)
                    .foregroundStyle(ExTrainTheme.textSecondary)
            }

            PrimaryButton(title: "Save", isLoading: isWorking, isEnabled: UnitsFormatter.parseDecimal(weightText) != nil) {
                Task { await save() }
            }

            Spacer()
        }
        .padding(ExTrainTheme.screenPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ExTrainTheme.background)
    }

    private func save() async {
        guard let value = UnitsFormatter.parseDecimal(weightText) else { return }
        isWorking = true
        defer { isWorking = false }
        let kg = UnitsFormatter.toKg(value, units: appState.units)

        await appState.health.saveBodyWeight(kg: kg)

        if appState.supabase.isConfigured {
            do {
                _ = try await appState.supabase.addBodyMeasurement(weightKg: kg, bodyFat: nil, notes: nil)
                try await appState.supabase.updateProfileFields(ProfilePatch(bodyWeight: kg))
                await appState.reloadProfile()
            } catch {
                appState.handle(error)
            }
        }

        Haptics.success()
        await onSaved()
        dismiss()
    }
}
