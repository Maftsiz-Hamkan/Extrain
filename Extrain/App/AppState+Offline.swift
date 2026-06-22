//
//  AppState+Offline.swift
//  Extrain
//

import Foundation

extension AppState {

    func configureOfflineSync() {
        NetworkMonitor.shared.setOnReconnect { [weak self] in
            Task { @MainActor in
                await self?.syncOfflineData()
            }
        }
    }

    func syncOfflineData() async {
        guard !isDemoMode, supabase.isConfigured else { return }
        await supabase.syncOfflineChanges()
        // Remote may now hold newly-synced workouts — invalidate memoized reads.
        workoutDataVersion += 1
        await refreshPendingOfflineCount()
    }

    func refreshPendingOfflineCount() async {
        pendingOfflineMutations = await supabase.pendingOfflineMutations
    }

    /// Flush debounced cache writes immediately. Wired to scene-background so a
    /// suspend/terminate can't drop the most recent live-workout edits.
    func flushPendingData() async {
        await supabase.flushCache()
    }

    func prefetchWorkoutCache() async {
        guard !isDemoMode, supabase.isConfigured else { return }
        async let workouts = supabase.fetchWorkouts()
        async let catalog = refreshExerciseCatalog()
        async let routinesList = refreshRoutines()
        async let workoutExercises = supabase.fetchAllWorkoutExercises()
        async let sets = supabase.fetchAllSets()
        _ = await (workouts, catalog, routinesList, workoutExercises, sets)
    }

    func bindCacheToCurrentUser() async {
        guard !isDemoMode, let id = profile?.id else {
            await supabase.setCacheUserId(nil)
            return
        }
        await supabase.setCacheUserId(id)
    }
}
