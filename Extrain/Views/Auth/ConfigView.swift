//
//  ConfigView.swift
//  Extrain
//
//  Shown when Supabase isn't configured. Explains how to wire it up and offers
//  a "Continue without Supabase" demo entry.
//

import SwiftUI

struct ConfigView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        VStack(spacing: 0) {
            Spacer()

            VStack(spacing: 18) {
                Image(systemName: "bolt.heart.fill")
                    .font(.system(size: 56))
                    .foregroundStyle(ExTrainTheme.accentGradient)

                VStack(spacing: 8) {
                    Text("ExTrain")
                        .font(.largeTitle.weight(.bold))
                        .foregroundStyle(ExTrainTheme.textPrimary)
                    Text("Train. Track. Transform.")
                        .font(.subheadline)
                        .foregroundStyle(ExTrainTheme.textSecondary)
                }
            }

            Spacer()

            VStack(alignment: .leading, spacing: 14) {
                Label("Supabase isn't configured", systemImage: "exclamationmark.triangle.fill")
                    .font(.headline)
                    .foregroundStyle(ExTrainTheme.warning)

                Text("Add your project URL and anon key to **Secrets.xcconfig**, then rebuild. You can also explore the app right now with demo data.")
                    .font(.subheadline)
                    .foregroundStyle(ExTrainTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .exTrainCard()

            VStack(spacing: 12) {
                PrimaryButton(title: "Continue without Supabase", systemImage: "play.fill") {
                    appState.enterDemoMode()
                }
            }
            .padding(.top, 18)

            Spacer()
        }
        .padding(.horizontal, ExTrainTheme.screenPadding)
    }
}
