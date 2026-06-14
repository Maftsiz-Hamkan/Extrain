//
//  RootView.swift
//  Extrain
//
//  Auth gate. Switches the whole app between config, login, onboarding and the
//  main tab experience based on AppState.phase.
//

import SwiftUI

struct RootView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        @Bindable var appState = appState

        Group {
            switch appState.phase {
            case .loading:
                LoadingView()
            case .notConfigured:
                ConfigView()
            case .signedOut:
                LoginView()
            case .onboarding:
                OnboardingView()
            case .ready:
                MainTabView()
            }
        }
        .animation(.smooth, value: appState.phase)
        .preferredColorScheme(appState.themePreference.colorScheme)
        .id(appState.themePreference)
        .exTrainScreen()
        .task {
            await appState.bootstrap()
        }
        .alert(item: $appState.errorAlert) { alert in
            Alert(
                title: Text(alert.title),
                message: Text(alert.message),
                dismissButton: .default(Text("OK"))
            )
        }
    }
}

private struct LoadingView: View {
    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "bolt.heart.fill")
                .font(.system(size: 48))
                .foregroundStyle(ExTrainTheme.accent)
            ProgressView()
                .tint(ExTrainTheme.accent)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
