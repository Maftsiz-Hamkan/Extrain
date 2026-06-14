//
//  HealthKitManager.swift
//  Extrain
//
//  Thin, defensive wrapper around HealthKit. Everything degrades gracefully if
//  HealthKit is unavailable or permission is denied.
//

import Foundation
import Observation
import HealthKit

@Observable
final class HealthKitManager {

    private let store = HKHealthStore()
    private static let connectedKey = "healthKitConnected"

    var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }
    /// True after the user completes the Health connect flow. Apple does not
    /// expose read-authorization status for most types, so we persist this flag
    /// instead of inferring it from body-mass *write* permission.
    var isAuthorized: Bool = false

    private var bodyMass: HKQuantityType { HKQuantityType(.bodyMass) }
    private var steps: HKQuantityType { HKQuantityType(.stepCount) }
    private var activeEnergy: HKQuantityType { HKQuantityType(.activeEnergyBurned) }

    private var readTypes: Set<HKObjectType> {
        [bodyMass, steps, activeEnergy, HKObjectType.workoutType()]
    }

    private var writeTypes: Set<HKSampleType> {
        [bodyMass, HKObjectType.workoutType()]
    }

    func requestAuthorization() async {
        guard isAvailable else { return }
        do {
            try await store.requestAuthorization(toShare: writeTypes, read: readTypes)
            UserDefaults.standard.set(true, forKey: Self.connectedKey)
            isAuthorized = true
        } catch {
            isAuthorized = false
        }
    }

    func refreshAuthorizationStatus() {
        guard isAvailable else { isAuthorized = false; return }
        isAuthorized = UserDefaults.standard.bool(forKey: Self.connectedKey)
    }

    /// Persist connect state once we successfully read activity data (covers
    /// users who authorized before we stored the flag).
    func markConnectedIfNeeded() {
        guard !isAuthorized else { return }
        UserDefaults.standard.set(true, forKey: Self.connectedKey)
        isAuthorized = true
    }

    // MARK: - Writes

    func saveBodyWeight(kg: Double, date: Date = Date()) async {
        guard isAvailable, kg > 0 else { return }
        let quantity = HKQuantity(unit: .gramUnit(with: .kilo), doubleValue: kg)
        let sample = HKQuantitySample(type: bodyMass, quantity: quantity, start: date, end: date)
        try? await store.save(sample)
    }

    // MARK: - Reads

    func latestBodyWeightKg() async -> Double? {
        await quantity(for: bodyMass, unit: .gramUnit(with: .kilo), mostRecent: true)
    }

    func stepsToday() async -> Double? {
        await sumToday(for: steps, unit: .count())
    }

    func activeEnergyTodayKcal() async -> Double? {
        await sumToday(for: activeEnergy, unit: .kilocalorie())
    }

    /// Total active energy burned (kcal) on a specific calendar day.
    func activeEnergyKcal(on day: Date) async -> Double? {
        await sum(for: activeEnergy, unit: .kilocalorie(), on: day)
    }

    /// Workouts logged in Apple Health on a given day (Watch, Fitness, other apps).
    func workouts(on day: Date = Date()) async -> [HealthActivity] {
        guard isAvailable else { return [] }
        let cal = Calendar.current
        let start = cal.startOfDay(for: day)
        guard let dayEnd = cal.date(byAdding: .day, value: 1, to: start) else { return [] }
        let end = min(dayEnd, Date())
        guard end > start else { return [] }

        let predicate = HKQuery.predicateForSamples(withStart: start, end: end, options: .strictStartDate)
        let sort = [NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)]

        return await withCheckedContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: HKObjectType.workoutType(),
                predicate: predicate,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: sort
            ) { _, samples, _ in
                let mapped = (samples as? [HKWorkout] ?? []).map { Self.mapWorkout($0) }
                continuation.resume(returning: mapped)
            }
            store.execute(query)
        }
    }

    func workoutsToday() async -> [HealthActivity] {
        await workouts(on: Date())
    }

    // MARK: - Workout mapping

    private static func mapWorkout(_ workout: HKWorkout) -> HealthActivity {
        let meta = activityMeta(for: workout.workoutActivityType)
        let duration = max(0, Int(workout.duration.rounded()))
        return HealthActivity(
            id: workout.uuid,
            title: meta.title,
            systemImage: meta.systemImage,
            startDate: workout.startDate,
            endDate: workout.endDate,
            durationSeconds: duration,
            caloriesKcal: caloriesKcal(for: workout),
            distanceMeters: distanceMeters(for: workout),
            sourceName: workout.sourceRevision.source.name
        )
    }

    private static func caloriesKcal(for workout: HKWorkout) -> Double? {
        let energyType = HKQuantityType(.activeEnergyBurned)
        guard let stats = workout.statistics(for: energyType),
              let sum = stats.sumQuantity() else {
            return nil
        }
        let kcal = sum.doubleValue(for: .kilocalorie())
        return kcal > 0 ? kcal : nil
    }

    private static func distanceMeters(for workout: HKWorkout) -> Double? {
        let identifiers: [HKQuantityTypeIdentifier] = [
            .distanceWalkingRunning,
            .distanceCycling,
            .distanceSwimming,
            .distanceWheelchair,
        ]
        for id in identifiers {
            let type = HKQuantityType(id)
            if let stats = workout.statistics(for: type),
               let sum = stats.sumQuantity() {
                let meters = sum.doubleValue(for: .meter())
                if meters > 0 { return meters }
            }
        }
        return nil
    }

    private static func activityMeta(for type: HKWorkoutActivityType) -> (title: String, systemImage: String) {
        switch type {
        case .running: return ("Run", "figure.run")
        case .walking: return ("Walk", "figure.walk")
        case .hiking: return ("Hike", "figure.hiking")
        case .cycling: return ("Cycle", "bicycle")
        case .swimBikeRun: return ("Triathlon", "figure.run")
        case .swimming: return ("Swim", "figure.pool.swim")
        case .traditionalStrengthTraining: return ("Strength", "dumbbell.fill")
        case .functionalStrengthTraining: return ("Strength", "dumbbell.fill")
        case .highIntensityIntervalTraining: return ("HIIT", "bolt.heart.fill")
        case .yoga: return ("Yoga", "figure.yoga")
        case .elliptical: return ("Elliptical", "figure.elliptical")
        case .stairClimbing: return ("Stairs", "figure.stairs")
        case .rowing: return ("Row", "figure.rower")
        case .coreTraining: return ("Core", "figure.core.training")
        case .crossTraining: return ("Cross Training", "figure.cross.training")
        case .mixedCardio: return ("Cardio", "heart.fill")
        case .pilates: return ("Pilates", "figure.pilates")
        case .cooldown: return ("Cooldown", "wind")
        case .preparationAndRecovery: return ("Recovery", "leaf.fill")
        default: return ("Workout", "heart.text.square.fill")
        }
    }

    // MARK: - Query helpers

    private func sumToday(for type: HKQuantityType, unit: HKUnit) async -> Double? {
        await sum(for: type, unit: unit, on: Date())
    }

    private func sum(for type: HKQuantityType, unit: HKUnit, on day: Date) async -> Double? {
        guard isAvailable else { return nil }
        let cal = Calendar.current
        let start = cal.startOfDay(for: day)
        guard let dayEnd = cal.date(byAdding: .day, value: 1, to: start) else { return nil }
        let end = min(dayEnd, Date())   // never query into the future
        guard end > start else { return nil }
        let predicate = HKQuery.predicateForSamples(withStart: start, end: end)
        return await withCheckedContinuation { continuation in
            let query = HKStatisticsQuery(quantityType: type, quantitySamplePredicate: predicate, options: .cumulativeSum) { _, stats, _ in
                continuation.resume(returning: stats?.sumQuantity()?.doubleValue(for: unit))
            }
            store.execute(query)
        }
    }

    private func quantity(for type: HKQuantityType, unit: HKUnit, mostRecent: Bool) async -> Double? {
        guard isAvailable else { return nil }
        let sort = [NSSortDescriptor(key: HKSampleSortIdentifierEndDate, ascending: false)]
        return await withCheckedContinuation { continuation in
            let query = HKSampleQuery(sampleType: type, predicate: nil, limit: 1, sortDescriptors: sort) { _, samples, _ in
                guard let sample = samples?.first as? HKQuantitySample else {
                    continuation.resume(returning: nil)
                    return
                }
                continuation.resume(returning: sample.quantity.doubleValue(for: unit))
            }
            store.execute(query)
        }
    }
}
