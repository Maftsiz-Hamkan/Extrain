//
//  ExerciseProgressCalculator.swift
//  Extrain
//

import Foundation

enum ExerciseProgressCalculator {

    struct SessionPoint: Identifiable, Hashable, Sendable {
        let id: UUID
        let date: Date
        /// Best estimated 1RM in this session (kg).
        let estimated1RM: Double
        /// Heaviest weight lifted in this session (kg).
        let sessionMaxWeight: Double
        let topWeight: Double
        let topReps: Int
        /// Reps from the heaviest set in this session (highest reps if tied at max weight).
        let repsAtMaxWeight: Int

        func chartValue(for metric: ProgressMetric) -> Double {
            switch metric {
            case .estimated1RM: return estimated1RM
            case .topWeight: return sessionMaxWeight
            }
        }

        func setWeight(for metric: ProgressMetric) -> Double {
            switch metric {
            case .estimated1RM: return topWeight
            case .topWeight: return sessionMaxWeight
            }
        }

        func setReps(for metric: ProgressMetric) -> Int {
            switch metric {
            case .estimated1RM: return topReps
            case .topWeight: return repsAtMaxWeight
            }
        }
    }

    /// Best per workout session for one exercise.
    static func sessionPoints(
        exerciseId: UUID,
        workoutExercises: [WorkoutExercise],
        sets: [WorkoutSet],
        workouts: [Workout]
    ) -> [SessionPoint] {
        let workoutDates = Dictionary(uniqueKeysWithValues: workouts.map { ($0.id, $0.startedAt) })
        let setsByWE = Dictionary(grouping: sets.filter(\.completed), by: \.workoutExerciseId)

        var points: [SessionPoint] = []
        for we in workoutExercises where we.exerciseId == exerciseId {
            guard let date = workoutDates[we.workoutId] else { continue }
            let sessionSets = (setsByWE[we.id] ?? []).filter { $0.setType != .warmup }
            guard !sessionSets.isEmpty else { continue }

            var best1RM = 0.0
            var bestWeight = 0.0
            var bestReps = 0
            var sessionMaxWeight = 0.0
            var repsAtMaxWeight = 0

            for set in sessionSets {
                guard let weight = set.weight, let reps = set.reps, reps > 0 else { continue }
                if weight > sessionMaxWeight {
                    sessionMaxWeight = weight
                    repsAtMaxWeight = reps
                } else if weight == sessionMaxWeight && reps > repsAtMaxWeight {
                    repsAtMaxWeight = reps
                }
                let oneRM = UnitsFormatter.estimate1RM(weight: weight, reps: reps)
                if oneRM > best1RM {
                    best1RM = oneRM
                    bestWeight = weight
                    bestReps = reps
                }
            }

            guard best1RM > 0 || sessionMaxWeight > 0 else { continue }
            points.append(SessionPoint(
                id: we.id,
                date: date,
                estimated1RM: best1RM,
                sessionMaxWeight: sessionMaxWeight,
                topWeight: bestWeight,
                topReps: bestReps,
                repsAtMaxWeight: repsAtMaxWeight
            ))
        }

        return points.sorted { $0.date < $1.date }
    }

    static func latestDelta(from points: [SessionPoint], metric: ProgressMetric) -> Double? {
        guard points.count >= 2 else { return nil }
        let previous = points[points.count - 2].chartValue(for: metric)
        let current = points[points.count - 1].chartValue(for: metric)
        return current - previous
    }

    static func computePRs(
        workoutExercises: [WorkoutExercise],
        sets: [WorkoutSet],
        nameById: [UUID: String]
    ) -> [PRItem] {
        let exerciseIdByWE = Dictionary(uniqueKeysWithValues: workoutExercises.map { ($0.id, $0.exerciseId) })
        var best: [UUID: PRItem] = [:]

        for set in sets where set.completed && set.setType != .warmup {
            guard let weight = set.weight, let reps = set.reps, reps > 0,
                  let exerciseId = exerciseIdByWE[set.workoutExerciseId] else { continue }

            let oneRM = UnitsFormatter.estimate1RM(weight: weight, reps: reps)
            var item = best[exerciseId] ?? PRItem(
                id: exerciseId,
                name: nameById[exerciseId] ?? "Exercise",
                maxWeight: 0,
                bestOneRM: 0,
                bestOneRMWeight: 0,
                bestOneRMReps: 0
            )

            if weight > item.maxWeight {
                item.maxWeight = weight
            }
            if oneRM > item.bestOneRM {
                item.bestOneRM = oneRM
                item.bestOneRMWeight = weight
                item.bestOneRMReps = reps
            }
            best[exerciseId] = item
        }

        return Array(best.values)
    }
}

struct PRItem: Identifiable, Sendable {
    let id: UUID
    let name: String
    var maxWeight: Double
    var bestOneRM: Double
    var bestOneRMWeight: Double
    var bestOneRMReps: Int

    func displayValue(for metric: ProgressMetric) -> Double {
        switch metric {
        case .estimated1RM: return bestOneRM
        case .topWeight: return maxWeight
        }
    }
}
