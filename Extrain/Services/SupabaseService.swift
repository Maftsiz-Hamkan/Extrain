//
//  SupabaseService.swift
//  Extrain
//
//  Owns the Supabase client + all reads and auth. Workout *mutations* live in
//  WorkoutRepository (TanStack-style read/write separation).
//
//  The whole app must run gracefully when Supabase is NOT configured: in that
//  case `client` is nil, reads return empty arrays / nil, and auth calls throw a
//  friendly error instead of crashing.
//

import Foundation
import Supabase
import os

enum ExtrainError: LocalizedError {
    case notConfigured
    case noSession
    case message(String)

    var errorDescription: String? {
        switch self {
        case .notConfigured: return "Supabase isn't configured yet."
        case .noSession: return "You're not signed in."
        case .message(let m): return m
        }
    }
}

final class SupabaseService {

    let client: SupabaseClient?
    private let cache: LocalDataCache
    private let syncEngine: OfflineSyncEngine

    init(cache: LocalDataCache, syncEngine: OfflineSyncEngine) {
        self.cache = cache
        self.syncEngine = syncEngine
        if let url = SupabaseConfig.url, let key = SupabaseConfig.anonKey {
            self.client = SupabaseClient(supabaseURL: url, supabaseKey: key)
        } else {
            self.client = nil
        }
    }

    var isConfigured: Bool { client != nil }

    /// Shared ISO-8601 formatter for PostgREST date filters. `ISO8601DateFormatter`
    /// is thread-safe for formatting and expensive to allocate, so it is created
    /// once rather than per query.
    private static let iso8601 = ISO8601DateFormatter()

    private func isOnline() async -> Bool {
        await MainActor.run { NetworkMonitor.shared.isConnected }
    }

    /// Flush queued workout mutations, then refresh the on-device workout snapshot.
    func syncOfflineChanges() async {
        guard let client, await isOnline() else { return }
        let synced = await syncEngine.flush(client: client)
        guard synced > 0 else { return }
        async let workouts = fetchWorkouts()
        async let workoutExercises = fetchAllWorkoutExercises()
        async let sets = fetchAllSets()
        _ = await (workouts, workoutExercises, sets)
    }

    var pendingOfflineMutations: Int {
        get async { await syncEngine.pendingCount }
    }

    func setCacheUserId(_ id: UUID?) async {
        await cache.setUserId(id)
        await syncEngine.setUserId(id)
    }

    func clearOfflineData() async {
        await cache.clear()
        await syncEngine.clear()
    }

    /// Force any pending coalesced cache write to disk. Called at safety points
    /// (scene-background, sign-out) so debounced live-workout edits are durable.
    func flushCache() async {
        await cache.flush()
    }

    private func requireClient() throws -> SupabaseClient {
        guard let client else { throw ExtrainError.notConfigured }
        return client
    }

    // MARK: - Auth

    var currentUserId: UUID? {
        client?.auth.currentUser?.id
    }

    var currentEmail: String? {
        client?.auth.currentUser?.email
    }

    var hasSession: Bool {
        client?.auth.currentSession != nil
    }

    /// Sign in with email/password. Uses the returned Session directly.
    @discardableResult
    func signIn(email: String, password: String) async throws -> Session {
        let client = try requireClient()
        return try await client.auth.signIn(email: email, password: password)
    }

    /// Sign up. Returns whether a session was created immediately.
    /// `false` means email confirmation is required (don't crash — show a message).
    func signUp(email: String, password: String) async throws -> Bool {
        let client = try requireClient()
        let response = try await client.auth.signUp(email: email, password: password)
        return response.session != nil
    }

    /// Builds the provider OAuth URL to open in a browser. The callback returns
    /// to the app via `wass.extrain://auth-callback`, handled in `onOpenURL`.
    func oAuthURL(provider: Provider) throws -> URL {
        let client = try requireClient()
        return try client.auth.getOAuthSignInURL(
            provider: provider,
            redirectTo: SupabaseConfig.redirectURL
        )
    }

    /// Convenience so callers don't need to reference the Supabase `Provider` type.
    func googleOAuthURL() throws -> URL {
        try oAuthURL(provider: .google)
    }

    /// Complete an OAuth flow from the redirect deep link.
    func handleOAuthCallback(url: URL) async throws {
        let client = try requireClient()
        try await client.auth.session(from: url)
    }

    func signOut() async {
        guard let client else { return }
        try? await client.auth.signOut()
    }

    /// Detects a stale session pointing at a deleted user (FK violation).
    func isStaleUserError(_ error: Error) -> Bool {
        let text = "\(error)".lowercased()
        return text.contains("profiles_id_fkey")
            || text.contains("foreign key")
            && text.contains("profiles")
    }

    // MARK: - Profile

    func fetchProfile() async -> Profile? {
        guard let client, let uid = currentUserId else { return nil }
        do {
            return try await client
                .from("profiles")
                .select()
                .eq("id", value: uid.uuidString)
                .single()
                .execute()
                .value
        } catch {
            AppLog.data.error("fetchProfile failed: \(String(describing: error), privacy: .public)")
            return nil
        }
    }

    /// Upsert so it works even if the trigger-created row is missing.
    func upsertProfile(_ payload: ProfileUpsert) async throws {
        let client = try requireClient()
        try await client.from("profiles").upsert(payload).execute()
    }

    func updateProfileFields(_ payload: ProfilePatch) async throws {
        let client = try requireClient()
        guard let uid = currentUserId else { throw ExtrainError.noSession }
        try await client
            .from("profiles")
            .update(payload)
            .eq("id", value: uid.uuidString)
            .execute()
    }

    // MARK: - Exercises

    /// System exercises + the user's own (RLS enforces the scoping).
    /// Falls back to a built-in demo catalog when Supabase isn't configured.
    func fetchExercises() async -> [Exercise] {
        guard let client else { return DemoData.exercises }
        guard await isOnline() else { return await cache.exercises() }
        do {
            let result: [Exercise] = try await client
                .from("exercises")
                .select()
                .order("name", ascending: true)
                .execute()
                .value
            await cache.replaceExercises(result)
            return result
        } catch {
            AppLog.data.error("fetchExercises failed: \(String(describing: error), privacy: .public)")
            let cached = await cache.exercises()
            return cached.isEmpty ? [] : cached
        }
    }

    func cachedExercises() async -> [Exercise] {
        await cache.exercises()
    }

    func createExercise(name: String, muscleGroup: MuscleGroup, equipment: String?, instructions: String?) async throws -> Exercise {
        let client = try requireClient()
        guard let uid = currentUserId else { throw ExtrainError.noSession }
        let payload = ExerciseInsert(
            name: name,
            muscleGroup: muscleGroup,
            equipment: equipment,
            instructions: instructions,
            isSystem: false,
            ownerId: uid
        )
        return try await client
            .from("exercises")
            .insert(payload)
            .select()
            .single()
            .execute()
            .value
    }

    func updateExerciseName(id: UUID, name: String) async throws {
        let client = try requireClient()
        let payload = ExerciseNamePatch(name: name)
        try await client
            .from("exercises")
            .update(payload)
            .eq("id", value: id.uuidString)
            .execute()
        if var existing = await cache.exercises().first(where: { $0.id == id }) {
            existing.name = name
            await cache.upsertExercise(existing)
        }
    }

    // Editing the row affects all history/routines automatically — they reference the exercise by id.
    func updateExercise(id: UUID, name: String, muscleGroup: MuscleGroup, equipment: String?, instructions: String?) async throws {
        let client = try requireClient()
        let payload = ExercisePatch(name: name, muscleGroup: muscleGroup, equipment: equipment, instructions: instructions)
        try await client
            .from("exercises")
            .update(payload)
            .eq("id", value: id.uuidString)
            .execute()
        if var existing = await cache.exercises().first(where: { $0.id == id }) {
            existing.name = name
            existing.muscleGroup = muscleGroup
            existing.equipment = equipment
            existing.instructions = instructions
            await cache.upsertExercise(existing)
        }
    }

    // MARK: - Routines

    func fetchRoutines() async -> [Routine] {
        guard let client else { return [] }
        do {
            return try await client
                .from("routines")
                .select()
                .order("created_at", ascending: false)
                .execute()
                .value
        } catch {
            AppLog.data.error("fetchRoutines failed: \(String(describing: error), privacy: .public)")
            return []
        }
    }

    func createRoutine(name: String, notes: String?, splitType: SplitType?) async throws -> Routine {
        let client = try requireClient()
        guard let uid = currentUserId else { throw ExtrainError.noSession }
        let payload = RoutineInsert(ownerId: uid, name: name, notes: notes, splitType: splitType)
        return try await client
            .from("routines")
            .insert(payload)
            .select()
            .single()
            .execute()
            .value
    }

    func deleteRoutine(id: UUID) async throws {
        let client = try requireClient()
        try await client.from("routines").delete().eq("id", value: id.uuidString).execute()
    }

    func fetchRoutineExercises(routineId: UUID) async -> [RoutineExercise] {
        guard let client else { return [] }
        do {
            return try await client
                .from("routine_exercises")
                .select()
                .eq("routine_id", value: routineId.uuidString)
                .order("position", ascending: true)
                .execute()
                .value
        } catch {
            AppLog.data.error("fetchRoutineExercises failed: \(String(describing: error), privacy: .public)")
            return []
        }
    }

    func addRoutineExercise(routineId: UUID, exerciseId: UUID, position: Int) async throws {
        let client = try requireClient()
        let payload = RoutineExerciseInsert(
            routineId: routineId,
            exerciseId: exerciseId,
            position: position
        )
        try await client.from("routine_exercises").insert(payload).execute()
    }

    func deleteRoutineExercise(id: UUID) async throws {
        let client = try requireClient()
        try await client.from("routine_exercises").delete().eq("id", value: id.uuidString).execute()
    }

    // MARK: - Workouts (reads)

    /// All workouts for the user, newest first. Caller splits active/completed.
    func fetchWorkouts() async -> [Workout] {
        guard let client else { return await cache.workouts() }
        guard await isOnline() else { return await cache.workouts() }
        do {
            let result: [Workout] = try await client
                .from("workouts")
                .select()
                .order("started_at", ascending: false)
                .execute()
                .value
            await cache.replaceWorkouts(result)
            return result
        } catch {
            AppLog.data.error("fetchWorkouts failed: \(String(describing: error), privacy: .public)")
            let cached = await cache.workouts()
            return cached
        }
    }

    func fetchWorkoutExercises(workoutId: UUID) async -> [WorkoutExercise] {
        let cached = await cache.workoutExercises(workoutId: workoutId)
        guard let client else { return cached }
        guard await isOnline() else { return cached }
        do {
            let remote: [WorkoutExercise] = try await client
                .from("workout_exercises")
                .select()
                .eq("workout_id", value: workoutId.uuidString)
                .order("position", ascending: true)
                .execute()
                .value
            let merged = Self.mergeWorkoutExercises(remote: remote, cached: cached)
            var all = await cache.allWorkoutExercises()
            all.removeAll { $0.workoutId == workoutId }
            all.append(contentsOf: merged)
            await cache.replaceWorkoutExercises(all)
            return merged
        } catch {
            AppLog.data.error("fetchWorkoutExercises(workoutId:) failed: \(String(describing: error), privacy: .public)")
            return cached
        }
    }

    func fetchWorkoutExercises(exerciseId: UUID) async -> [WorkoutExercise] {
        guard let client else { return await cache.workoutExercises(exerciseId: exerciseId) }
        guard await isOnline() else { return await cache.workoutExercises(exerciseId: exerciseId) }
        do {
            let result: [WorkoutExercise] = try await client
                .from("workout_exercises")
                .select()
                .eq("exercise_id", value: exerciseId.uuidString)
                .execute()
                .value
            for item in result {
                await cache.upsertWorkoutExercise(item)
            }
            return result
        } catch {
            AppLog.data.error("fetchWorkoutExercises(exerciseId:) failed: \(String(describing: error), privacy: .public)")
            return await cache.workoutExercises(exerciseId: exerciseId)
        }
    }

    func fetchSets(workoutExerciseIds: [UUID]) async -> [WorkoutSet] {
        let cached = await cache.sets(workoutExerciseIds: workoutExerciseIds)
        guard let client, !workoutExerciseIds.isEmpty else { return cached }
        guard await isOnline() else { return cached }
        do {
            let remote: [WorkoutSet] = try await client
                .from("workout_sets")
                .select()
                .in("workout_exercise_id", values: workoutExerciseIds.map(\.uuidString))
                .order("set_index", ascending: true)
                .execute()
                .value
            let merged = Self.mergeWorkoutSets(remote: remote, cached: cached)
            for set in merged {
                await cache.upsertSet(set)
            }
            return merged
        } catch {
            AppLog.data.error("fetchSets failed: \(String(describing: error), privacy: .public)")
            return cached
        }
    }

    func fetchAllWorkoutExercises() async -> [WorkoutExercise] {
        let cached = await cache.allWorkoutExercises()
        guard let client else { return cached }
        guard await isOnline() else { return cached }
        do {
            let remote: [WorkoutExercise] = try await client
                .from("workout_exercises")
                .select()
                .execute()
                .value
            let merged = Self.mergeWorkoutExercises(remote: remote, cached: cached)
            await cache.replaceWorkoutExercises(merged)
            return merged
        } catch {
            AppLog.data.error("fetchAllWorkoutExercises failed: \(String(describing: error), privacy: .public)")
            return cached
        }
    }

    func fetchAllSets() async -> [WorkoutSet] {
        guard let client else { return await cache.allCompletedSets() }
        guard await isOnline() else { return await cache.allCompletedSets() }
        do {
            let result: [WorkoutSet] = try await client
                .from("workout_sets")
                .select()
                .eq("completed", value: true)
                .execute()
                .value
            for set in result {
                await cache.upsertSet(set)
            }
            return result
        } catch {
            AppLog.data.error("fetchAllSets failed: \(String(describing: error), privacy: .public)")
            return await cache.allCompletedSets()
        }
    }

    // MARK: - Body measurements

    func fetchBodyMeasurements() async -> [BodyMeasurement] {
        guard let client else { return [] }
        do {
            return try await client
                .from("body_measurements")
                .select()
                .order("measured_at", ascending: false)
                .execute()
                .value
        } catch {
            AppLog.data.error("fetchBodyMeasurements failed: \(String(describing: error), privacy: .public)")
            return []
        }
    }

    func addBodyMeasurement(weightKg: Double?, bodyFat: Double?, notes: String?) async throws -> BodyMeasurement {
        let client = try requireClient()
        guard let uid = currentUserId else { throw ExtrainError.noSession }
        let payload = BodyMeasurementInsert(
            ownerId: uid,
            weight: weightKg,
            bodyFat: bodyFat,
            notes: notes,
            measuredAt: Date()
        )
        return try await client
            .from("body_measurements")
            .insert(payload)
            .select()
            .single()
            .execute()
            .value
    }

    // MARK: - Food entries

    func fetchFoodEntries(on day: Date) async -> [FoodEntry] {
        let cal = Calendar.current
        let start = cal.startOfDay(for: day)
        guard let end = cal.date(byAdding: .day, value: 1, to: start) else { return [] }
        return await fetchFoodEntries(from: start, to: end)
    }

    /// Food logged in `[from, to)` (half-open interval).
    func fetchFoodEntries(from start: Date, to end: Date) async -> [FoodEntry] {
        guard let client else { return [] }
        let iso = Self.iso8601
        do {
            return try await client
                .from("food_entries")
                .select()
                .gte("consumed_at", value: iso.string(from: start))
                .lt("consumed_at", value: iso.string(from: end))
                .order("consumed_at", ascending: true)
                .execute()
                .value
        } catch {
            AppLog.data.error("fetchFoodEntries failed: \(String(describing: error), privacy: .public)")
            return []
        }
    }

    func fetchTotalCalories(from start: Date, to end: Date) async -> Int {
        let entries = await fetchFoodEntries(from: start, to: end)
        return entries.reduce(0) { $0 + $1.calories }
    }

    /// Every calendar day in `[from, to)`, including days with no logged food.
    func fetchFoodDiaryDays(from start: Date, to end: Date) async -> [FoodDiaryDay] {
        let entries = await fetchFoodEntries(from: start, to: end)
        let cal = Calendar.current
        var buckets: [Date: (calories: Int, count: Int)] = [:]
        for row in entries {
            let day = cal.startOfDay(for: row.consumedAt)
            var bucket = buckets[day] ?? (0, 0)
            bucket.calories += row.calories
            bucket.count += 1
            buckets[day] = bucket
        }

        var result: [FoodDiaryDay] = []
        var day = cal.startOfDay(for: start)
        let endDay = cal.startOfDay(for: end)
        while day < endDay {
            let bucket = buckets[day] ?? (0, 0)
            result.append(FoodDiaryDay(date: day, totalCalories: bucket.calories, entryCount: bucket.count))
            guard let next = cal.date(byAdding: .day, value: 1, to: day) else { break }
            day = next
        }
        return result.sorted { $0.date > $1.date }
    }

    /// Days with at least one logged food entry, newest first.
    func fetchFoodDiaryDays(entryLimit: Int = 2_000) async -> [FoodDiaryDay] {
        guard let client else { return [] }
        do {
            let rows: [FoodEntry] = try await client
                .from("food_entries")
                .select()
                .order("consumed_at", ascending: false)
                .limit(entryLimit)
                .execute()
                .value

            let cal = Calendar.current
            var buckets: [Date: (calories: Int, count: Int)] = [:]
            for row in rows {
                let day = cal.startOfDay(for: row.consumedAt)
                var bucket = buckets[day] ?? (0, 0)
                bucket.calories += row.calories
                bucket.count += 1
                buckets[day] = bucket
            }

            return buckets
                .map { FoodDiaryDay(date: $0.key, totalCalories: $0.value.calories, entryCount: $0.value.count) }
                .sorted { $0.date > $1.date }
        } catch {
            AppLog.data.error("fetchFoodDiaryDays failed: \(String(describing: error), privacy: .public)")
            return []
        }
    }

    /// Distinct foods the user has logged before, most recent first. RLS scopes
    /// this to the current user, so nothing leaks between accounts.
    func fetchRecentFoods(limit: Int = 200) async -> [FoodEntry] {
        guard let client else { return [] }
        do {
            let rows: [FoodEntry] = try await client
                .from("food_entries")
                .select()
                .order("consumed_at", ascending: false)
                .limit(limit)
                .execute()
                .value
            var seen = Set<String>()
            var unique: [FoodEntry] = []
            for row in rows {
                let key = row.name.lowercased().trimmingCharacters(in: .whitespaces)
                guard !key.isEmpty, seen.insert(key).inserted else { continue }
                unique.append(row)
            }
            return unique
        } catch {
            AppLog.data.error("fetchRecentFoods failed: \(String(describing: error), privacy: .public)")
            return []
        }
    }

    func addFoodEntry(meal: Meal, name: String, quantity: String?, calories: Int, protein: Double? = nil, carbs: Double? = nil, fat: Double? = nil, consumedAt: Date = Date()) async throws -> FoodEntry {
        let client = try requireClient()
        guard let uid = currentUserId else { throw ExtrainError.noSession }
        let payload = FoodEntryInsert(
            ownerId: uid,
            meal: meal,
            name: name,
            quantity: quantity,
            calories: calories,
            protein: protein,
            carbs: carbs,
            fat: fat,
            consumedAt: consumedAt
        )
        return try await client
            .from("food_entries")
            .insert(payload)
            .select()
            .single()
            .execute()
            .value
    }

    func updateFoodEntry(id: UUID, meal: Meal, name: String, quantity: String?, calories: Int, protein: Double? = nil, carbs: Double? = nil, fat: Double? = nil) async throws {
        let client = try requireClient()
        let payload = FoodEntryPatch(meal: meal, name: name, quantity: quantity, calories: calories, protein: protein, carbs: carbs, fat: fat)
        try await client.from("food_entries").update(payload).eq("id", value: id.uuidString).execute()
    }

    func deleteFoodEntry(id: UUID) async throws {
        let client = try requireClient()
        try await client.from("food_entries").delete().eq("id", value: id.uuidString).execute()
    }

    // MARK: - Favorite meals

    func fetchFavoriteMeals() async -> [FavoriteMeal] {
        guard let client else { return [] }
        do {
            return try await client
                .from("favorite_meals")
                .select()
                .order("sort_order", ascending: true)
                .order("name", ascending: true)
                .execute()
                .value
        } catch {
            AppLog.data.error("fetchFavoriteMeals failed: \(String(describing: error), privacy: .public)")
            return []
        }
    }

    func addFavoriteMeal(
        name: String,
        quantity: String?,
        calories: Int,
        protein: Double? = nil,
        carbs: Double? = nil,
        fat: Double? = nil
    ) async throws -> FavoriteMeal {
        let client = try requireClient()
        guard let uid = currentUserId else { throw ExtrainError.noSession }
        let payload = FavoriteMealInsert(
            ownerId: uid,
            name: name,
            quantity: quantity,
            calories: calories,
            protein: protein,
            carbs: carbs,
            fat: fat
        )
        return try await client
            .from("favorite_meals")
            .insert(payload)
            .select()
            .single()
            .execute()
            .value
    }

    func updateFavoriteMeal(
        id: UUID,
        name: String,
        quantity: String?,
        calories: Int,
        protein: Double? = nil,
        carbs: Double? = nil,
        fat: Double? = nil
    ) async throws {
        let client = try requireClient()
        let payload = FavoriteMealPatch(
            name: name,
            quantity: quantity,
            calories: calories,
            protein: protein,
            carbs: carbs,
            fat: fat
        )
        try await client.from("favorite_meals").update(payload).eq("id", value: id.uuidString).execute()
    }

    func deleteFavoriteMeal(id: UUID) async throws {
        let client = try requireClient()
        try await client.from("favorite_meals").delete().eq("id", value: id.uuidString).execute()
    }

    // MARK: - Exercise preferences

    func fetchExercisePreferences() async -> [ExercisePreference] {
        guard let client else { return [] }
        do {
            return try await client
                .from("exercise_preferences")
                .select()
                .execute()
                .value
        } catch {
            AppLog.data.error("fetchExercisePreferences failed: \(String(describing: error), privacy: .public)")
            return []
        }
    }

    func upsertExercisePreference(
        exerciseId: UUID,
        restSeconds: Int,
        displayName: String?
    ) async throws {
        let client = try requireClient()
        guard let uid = currentUserId else { throw ExtrainError.noSession }
        let payload = ExercisePreferenceUpsert(
            ownerId: uid,
            exerciseId: exerciseId,
            restSeconds: restSeconds,
            displayName: displayName
        )
        try await client
            .from("exercise_preferences")
            .upsert(payload, onConflict: "owner_id,exercise_id")
            .execute()
    }

    /// Keep optimistic local rows that haven't reached the server yet.
    private static func mergeWorkoutExercises(
        remote: [WorkoutExercise],
        cached: [WorkoutExercise]
    ) -> [WorkoutExercise] {
        let remoteIds = Set(remote.map(\.id))
        let pending = cached.filter { !remoteIds.contains($0.id) }
        return (remote + pending).sorted { $0.position < $1.position }
    }

    private static func mergeWorkoutSets(remote: [WorkoutSet], cached: [WorkoutSet]) -> [WorkoutSet] {
        let remoteIds = Set(remote.map(\.id))
        let pending = cached.filter { !remoteIds.contains($0.id) }
        return (remote + pending).sorted { $0.setIndex < $1.setIndex }
    }
}

// MARK: - Insert / Patch payloads

struct ProfileUpsert: Encodable, Sendable {
    var id: UUID
    var displayName: String?
    var units: Units
    var bodyWeight: Double?
    var dailyCalorieGoal: Int?
    var onboarded: Bool

    enum CodingKeys: String, CodingKey {
        case id
        case displayName = "display_name"
        case units
        case bodyWeight = "body_weight"
        case dailyCalorieGoal = "daily_calorie_goal"
        case onboarded
    }
}

struct ProfilePatch: Encodable, Sendable {
    var displayName: String? = nil
    var units: Units? = nil
    var goal: Goal? = nil
    var dailyCalorieGoal: Int? = nil
    var weekStartDay: WeekStartDay? = nil
    var bodyWeight: Double? = nil

    enum CodingKeys: String, CodingKey {
        case displayName = "display_name"
        case units
        case goal
        case dailyCalorieGoal = "daily_calorie_goal"
        case weekStartDay = "week_start_day"
        case bodyWeight = "body_weight"
    }
}

struct ExerciseInsert: Encodable, Sendable {
    var name: String
    var muscleGroup: MuscleGroup
    var equipment: String?
    var instructions: String?
    var isSystem: Bool
    var ownerId: UUID?

    enum CodingKeys: String, CodingKey {
        case name
        case muscleGroup = "muscle_group"
        case equipment
        case instructions
        case isSystem = "is_system"
        case ownerId = "owner_id"
    }
}

struct RoutineInsert: Encodable, Sendable {
    var ownerId: UUID
    var name: String
    var notes: String?
    var splitType: SplitType?

    enum CodingKeys: String, CodingKey {
        case ownerId = "owner_id"
        case name
        case notes
        case splitType = "split_type"
    }
}

struct RoutineExerciseInsert: Encodable, Sendable {
    var routineId: UUID
    var exerciseId: UUID
    var position: Int

    enum CodingKeys: String, CodingKey {
        case routineId = "routine_id"
        case exerciseId = "exercise_id"
        case position
    }
}

struct BodyMeasurementInsert: Encodable, Sendable {
    var ownerId: UUID
    var weight: Double?
    var bodyFat: Double?
    var notes: String?
    var measuredAt: Date

    enum CodingKeys: String, CodingKey {
        case ownerId = "owner_id"
        case weight
        case bodyFat = "body_fat"
        case notes
        case measuredAt = "measured_at"
    }
}

struct FoodEntryInsert: Encodable, Sendable {
    var ownerId: UUID
    var meal: Meal
    var name: String
    var quantity: String?
    var calories: Int
    var protein: Double?
    var carbs: Double?
    var fat: Double?
    var consumedAt: Date

    enum CodingKeys: String, CodingKey {
        case ownerId = "owner_id"
        case meal
        case name
        case quantity
        case calories
        case protein = "protein_g"
        case carbs = "carbs_g"
        case fat = "fat_g"
        case consumedAt = "consumed_at"
    }
}

struct FoodEntryPatch: Encodable, Sendable {
    var meal: Meal
    var name: String
    var quantity: String?
    var calories: Int
    var protein: Double?
    var carbs: Double?
    var fat: Double?

    enum CodingKeys: String, CodingKey {
        case meal
        case name
        case quantity
        case calories
        case protein = "protein_g"
        case carbs = "carbs_g"
        case fat = "fat_g"
    }

    // Use `encode` (not `encodeIfPresent`) for nullable fields so editing an
    // entry can clear a macro back to NULL rather than leaving the old value.
    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(meal, forKey: .meal)
        try c.encode(name, forKey: .name)
        try c.encode(quantity, forKey: .quantity)
        try c.encode(calories, forKey: .calories)
        try c.encode(protein, forKey: .protein)
        try c.encode(carbs, forKey: .carbs)
        try c.encode(fat, forKey: .fat)
    }
}

struct FavoriteMealInsert: Encodable, Sendable {
    var ownerId: UUID
    var name: String
    var quantity: String?
    var calories: Int
    var protein: Double?
    var carbs: Double?
    var fat: Double?

    enum CodingKeys: String, CodingKey {
        case ownerId = "owner_id"
        case name
        case quantity
        case calories
        case protein = "protein_g"
        case carbs = "carbs_g"
        case fat = "fat_g"
    }
}

struct FavoriteMealPatch: Encodable, Sendable {
    var name: String
    var quantity: String?
    var calories: Int
    var protein: Double?
    var carbs: Double?
    var fat: Double?

    enum CodingKeys: String, CodingKey {
        case name
        case quantity
        case calories
        case protein = "protein_g"
        case carbs = "carbs_g"
        case fat = "fat_g"
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(name, forKey: .name)
        try c.encode(quantity, forKey: .quantity)
        try c.encode(calories, forKey: .calories)
        try c.encode(protein, forKey: .protein)
        try c.encode(carbs, forKey: .carbs)
        try c.encode(fat, forKey: .fat)
    }
}

struct ExerciseNamePatch: Encodable, Sendable {
    var name: String
}

struct ExercisePatch: Encodable, Sendable {
    var name: String
    var muscleGroup: MuscleGroup
    var equipment: String?
    var instructions: String?

    enum CodingKeys: String, CodingKey {
        case name
        case muscleGroup = "muscle_group"
        case equipment
        case instructions
    }
}

struct ExercisePreferenceUpsert: Encodable, Sendable {
    var ownerId: UUID
    var exerciseId: UUID
    var restSeconds: Int
    var displayName: String?
    var updatedAt: Date = Date()

    enum CodingKeys: String, CodingKey {
        case ownerId = "owner_id"
        case exerciseId = "exercise_id"
        case restSeconds = "rest_seconds"
        case displayName = "display_name"
        case updatedAt = "updated_at"
    }
}
