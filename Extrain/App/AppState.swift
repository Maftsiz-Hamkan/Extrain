//
//  AppState.swift
//  Extrain
//
//  Root @Observable state: routing phase, selected tab, live workout id, and a
//  global error alert. Owns the service singletons.
//

import SwiftUI
import Observation
import Supabase

/// Identifiable wrapper so a workout UUID can drive `.fullScreenCover(item:)`
/// without a global `@retroactive Identifiable` conformance on `UUID`.
struct LiveWorkoutRoute: Identifiable, Hashable {
    let id: UUID
}

enum AppTab: Int, Hashable, CaseIterable {
    case home, nutrition, workout, exercises, progress

    var title: String {
        switch self {
        case .home: return "Home"
        case .nutrition: return "Nutrition"
        case .workout: return "Workout"
        case .exercises: return "Exercises"
        case .progress: return "Progress"
        }
    }

    var systemImage: String {
        switch self {
        case .home: return "house.fill"
        case .nutrition: return "fork.knife"
        case .workout: return "dumbbell.fill"
        case .exercises: return "list.bullet.rectangle.fill"
        case .progress: return "chart.line.uptrend.xyaxis"
        }
    }
}

struct ErrorAlert: Identifiable {
    let id = UUID()
    var title: String = "Something went wrong"
    var message: String
}

@MainActor
@Observable
final class AppState {

    enum Phase: Equatable {
        case loading
        case notConfigured
        case signedOut
        case onboarding
        case ready
    }

    var phase: Phase = .loading
    var selectedTab: AppTab = .home
    var liveWorkoutId: UUID?
    /// An in-progress workout that the user minimized. Drives the floating
    /// resume bar so a workout can never be "lost" by closing the live cover.
    var minimizedWorkout: Workout?
    var errorAlert: ErrorAlert?

    var profile: Profile?
    var isDemoMode = false
    /// Per-exercise default rest seconds (exercise id → seconds).
    var exerciseRestByExerciseId: [UUID: Int] = [:]
    /// Personal display names for system exercises (exercise id → alias).
    var exerciseDisplayNameByExerciseId: [UUID: String] = [:]
    /// Queued workout writes waiting for connectivity.
    var pendingOfflineMutations = 0
    /// Blocks duplicate routine-start taps while exercises are being created.
    var isStartingWorkout = false
    /// Cached exercise catalog for instant list rendering across tabs.
    var exerciseCatalog: [Exercise] = []
    /// Cached routines for instant list rendering across tabs.
    var routines: [Routine] = []
    /// Bumped whenever completed-workout data changes (finish/discard/sync).
    /// Views memoize expensive all-history reads (PRs, stats) against this so
    /// revisiting a tab without changes skips the full-table fetches.
    var workoutDataVersion = 0

    /// How exercise progress and PRs are displayed across the app.
    var progressMetric: ProgressMetric = {
        let raw = UserDefaults.standard.string(forKey: "progressMetric") ?? ProgressMetric.estimated1RM.rawValue
        return ProgressMetric(rawValue: raw) ?? .estimated1RM
    }()

    var isOffline: Bool { !NetworkMonitor.shared.isConnected }

    private static let themePreferenceKey = "themePreference"
    private static let progressMetricKey = "progressMetric"

    var themePreference: ThemePreference = {
        let raw = UserDefaults.standard.string(forKey: "themePreference") ?? ThemePreference.dark.rawValue
        return ThemePreference(rawValue: raw) ?? .dark
    }()

    let supabase: SupabaseService
    let workouts: WorkoutRepository
    let health: HealthKitManager

    init() {
        let cache = LocalDataCache()
        let syncEngine = OfflineSyncEngine()
        let service = SupabaseService(cache: cache, syncEngine: syncEngine)
        self.supabase = service
        self.workouts = WorkoutRepository(service: service, cache: cache, syncEngine: syncEngine)
        self.health = HealthKitManager()
        ExTrainTheme.preference = themePreference
        configureOfflineSync()
    }

    func setThemePreference(_ preference: ThemePreference) {
        guard preference != themePreference else { return }
        themePreference = preference
        UserDefaults.standard.set(preference.rawValue, forKey: Self.themePreferenceKey)
        ExTrainTheme.preference = preference
        Haptics.selection()
    }

    func setProgressMetric(_ metric: ProgressMetric) {
        guard metric != progressMetric else { return }
        progressMetric = metric
        UserDefaults.standard.set(metric.rawValue, forKey: Self.progressMetricKey)
        Haptics.selection()
    }

    var units: Units { profile?.units ?? .kg }

    // MARK: - Bootstrap / routing

    func bootstrap() async {
        health.refreshAuthorizationStatus()

        guard supabase.isConfigured else {
            phase = .notConfigured
            return
        }

        if supabase.hasSession {
            await loadProfileAndRoute()
        } else {
            phase = .signedOut
        }
    }

    func loadProfileAndRoute() async {
        let fetched = await supabase.fetchProfile()
        profile = fetched
        await bindCacheToCurrentUser()
        if let fetched, fetched.onboarded {
            phase = .ready
            await syncOfflineData()
            await loadExercisePreferences()
            await prefetchWorkoutCache()
            await refreshPendingOfflineCount()
        } else {
            phase = .onboarding
        }
    }

    func enterDemoMode() {
        isDemoMode = true
        profile = Profile(
            id: UUID(),
            displayName: "Guest",
            units: .kg,
            goal: nil,
            experience: nil,
            daysPerWeek: nil,
            equipment: nil,
            bodyWeight: nil,
            height: nil,
            age: nil,
            dailyCalorieGoal: 2200,
            onboarded: true
        )
        Task { await loadExercisePreferences(); await refreshExerciseCatalog(); await refreshRoutines() }
        phase = .ready
    }

    func didSignIn() async {
        await loadProfileAndRoute()
    }

    func didFinishOnboarding() {
        Task { await loadExercisePreferences(); await refreshExerciseCatalog(); await refreshRoutines() }
        phase = .ready
    }

    func reloadProfile() async {
        guard !isDemoMode else { return }
        profile = await supabase.fetchProfile()
    }

    func signOut() async {
        await supabase.signOut()
        isDemoMode = false
        profile = nil
        exerciseRestByExerciseId = [:]
        exerciseDisplayNameByExerciseId = [:]
        clearCatalog()
        isStartingWorkout = false
        pendingOfflineMutations = 0
        await supabase.clearOfflineData()
        liveWorkoutId = nil
        minimizedWorkout = nil
        selectedTab = .home
        phase = supabase.isConfigured ? .signedOut : .notConfigured
    }

    // MARK: - Deep links

    func handleOpenURL(_ url: URL) {
        guard url.scheme == SupabaseConfig.redirectURL.scheme else { return }
        Task {
            do {
                try await supabase.handleOAuthCallback(url: url)
                await didSignIn()
            } catch {
                presentError("Sign-in could not be completed.")
            }
        }
    }

    // MARK: - Errors

    /// Surface an error to the user. If it looks like a stale/deleted-user
    /// session, sign out automatically and return to login.
    func handle(_ error: Error) {
        if supabase.isStaleUserError(error) {
            Task { await signOut() }
            presentError("Your session expired. Please sign in again.")
            return
        }
        presentError(error.localizedDescription)
    }

    func presentError(_ message: String) {
        Haptics.error()
        errorAlert = ErrorAlert(message: message)
    }
}
