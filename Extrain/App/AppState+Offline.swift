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
        await refreshPendingOfflineCount()
    }

    func refreshPendingOfflineCount() async {
        pendingOfflineMutations = await supabase.pendingOfflineMutations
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
