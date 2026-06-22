//
//  LiveExerciseAssembler.swift
//  Extrain
//
//  Pure assembly of `LiveExercise` composites from a workout's exercises + sets.
//  Extracted from LiveWorkoutView.rebuild() and WorkoutHistoryView.load(), which
//  previously duplicated this grouping/joining inline. No SwiftUI or async here
//  so it is trivially testable and behavior-preserving.
//

import Foundation

enum LiveExerciseAssembler {

    /// Join workout exercises to their sets (grouped + ordered by set index),
    /// resolving each exercise against the provided catalog. Exercises missing
    /// from the catalog are dropped, matching the previous `compactMap` behavior.
    static func assemble(
        exercises: [WorkoutExercise],
        sets: [WorkoutSet],
        catalog: [UUID: Exercise]
    ) -> [LiveExercise] {
        let grouped = Dictionary(grouping: sets, by: \.workoutExerciseId)
        return exercises.compactMap { we in
            guard let exercise = catalog[we.exerciseId] else { return nil }
            return LiveExercise(
                workoutExercise: we,
                exercise: exercise,
                sets: (grouped[we.id] ?? []).sorted { $0.setIndex < $1.setIndex }
            )
        }
    }
}
