//
//  MainTabView.swift
//  Extrain
//
//  Native 5-tab layout. The live workout is presented over everything via a
//  full-screen cover driven by appState.liveWorkoutId. Profile lives on Home.
//

import SwiftUI
import Combine

struct MainTabView: View {
    @Environment(AppState.self) private var appState
    private var networkMonitor = NetworkMonitor.shared

    var body: some View {
        @Bindable var appState = appState

        TabView(selection: $appState.selectedTab) {
            HomeView()
                .tag(AppTab.home)
                .tabItem { Label(AppTab.home.title, systemImage: AppTab.home.systemImage) }

            NutritionView()
                .tag(AppTab.nutrition)
                .tabItem { Label(AppTab.nutrition.title, systemImage: AppTab.nutrition.systemImage) }

            WorkoutHubView()
                .tag(AppTab.workout)
                .tabItem { Label(AppTab.workout.title, systemImage: AppTab.workout.systemImage) }

            ExercisesView()
                .tag(AppTab.exercises)
                .tabItem { Label(AppTab.exercises.title, systemImage: AppTab.exercises.systemImage) }

            ProgressHubView()
                .tag(AppTab.progress)
                .tabItem { Label(AppTab.progress.title, systemImage: AppTab.progress.systemImage) }
        }
        .tint(ExTrainTheme.accent)
        .overlay(alignment: .top) {
            if !networkMonitor.isConnected {
                offlineBanner
                    .padding(.top, 8)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .overlay(alignment: .bottom) {
            if appState.liveWorkoutId == nil, let workout = appState.minimizedWorkout {
                MinimizedWorkoutBar(workout: workout)
                    .environment(appState)
                    .padding(.horizontal, ExTrainTheme.screenPadding)
                    .padding(.bottom, 52)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.spring(response: 0.35, dampingFraction: 0.85), value: appState.minimizedWorkout?.id)
        .fullScreenCover(item: Binding(
            get: { appState.liveWorkoutId.map(LiveWorkoutRoute.init) },
            set: { appState.liveWorkoutId = $0?.id }
        )) { route in
            LiveWorkoutView(workoutId: route.id)
                .environment(appState)
        }
        .task { await appState.refreshPendingOfflineCount() }
    }

    private var offlineBanner: some View {
        HStack(spacing: 8) {
            Image(systemName: "wifi.slash")
            Text(
                appState.pendingOfflineMutations > 0
                    ? "Offline · \(appState.pendingOfflineMutations) changes will sync later"
                    : "Offline · workouts saved on this device"
            )
            .font(.caption.weight(.semibold))
        }
        .foregroundStyle(ExTrainTheme.textPrimary)
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(ExTrainTheme.surfaceElevated, in: Capsule())
        .overlay(Capsule().stroke(ExTrainTheme.cardStroke, lineWidth: 1))
    }
}

/// Floating "mini-player" style bar shown above the tab bar while a workout is
/// in progress but the live cover is closed. Tap to jump back in.
struct MinimizedWorkoutBar: View {
    @Environment(AppState.self) private var appState
    let workout: Workout

    @State private var now = Date()
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private var isPaused: Bool { workout.pausedAt != nil }

    private var elapsed: Int {
        UnitsFormatter.workoutElapsedSeconds(
            startedAt: workout.startedAt,
            pausedSeconds: workout.pausedSeconds,
            pausedAt: workout.pausedAt,
            now: now
        )
    }

    var body: some View {
        Button {
            Haptics.tap()
            Task { await appState.continueWorkout(workout) }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: isPaused ? "pause.circle.fill" : "circle.fill")
                    .font(isPaused ? .title3 : .caption)
                    .foregroundStyle(isPaused ? ExTrainTheme.warning : ExTrainTheme.accent)

                VStack(alignment: .leading, spacing: 1) {
                    Text(workout.displayName)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(ExTrainTheme.textPrimary)
                        .lineLimit(1)
                    Text("\(isPaused ? "Paused · " : "")\(UnitsFormatter.formatDuration(elapsed))")
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(ExTrainTheme.textTertiary)
                }

                Spacer(minLength: 8)

                Text("Resume")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.black)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(ExTrainTheme.accent, in: Capsule())
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(ExTrainTheme.surface, in: RoundedRectangle(cornerRadius: ExTrainTheme.cornerRadius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: ExTrainTheme.cornerRadius, style: .continuous)
                    .stroke(ExTrainTheme.accent.opacity(0.35), lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.3), radius: 12, y: 6)
        }
        .buttonStyle(.plain)
        .onReceive(timer) { now = $0 }
    }
}
