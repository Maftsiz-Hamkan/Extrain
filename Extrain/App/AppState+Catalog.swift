//
//  AppState+Catalog.swift
//  Extrain
//
//  In-memory exercise catalog and routines for instant list rendering.
//  Views show what is already loaded, then refresh from Supabase in the background.
//

import Foundation

extension AppState {

    /// Hydrate from disk cache when empty, then sync with Supabase.
    func refreshExerciseCatalog() async {
        if exerciseCatalog.isEmpty {
            let cached = await supabase.cachedExercises()
            if !cached.isEmpty {
                exerciseCatalog = cached
            }
        }
        exerciseCatalog = await supabase.fetchExercises()
    }

    /// Sync routines from Supabase into memory.
    func refreshRoutines() async {
        routines = await supabase.fetchRoutines()
    }

    func clearCatalog() {
        exerciseCatalog = []
        routines = []
    }
}
