//
//  AppState+ExercisePreferences.swift
//  Extrain
//
//  Per-exercise user preferences — rest timer and display-name aliases.
//

import Foundation

extension AppState {

    private static let demoRestKey = "demoExerciseRestPreferences"
    private static let demoDisplayNameKey = "demoExerciseDisplayNames"

    func loadExercisePreferences() async {
        if isDemoMode {
            exerciseRestByExerciseId = loadDemoRestPreferences()
            exerciseDisplayNameByExerciseId = loadDemoDisplayNames()
            return
        }
        let rows = await supabase.fetchExercisePreferences()
        exerciseRestByExerciseId = Dictionary(uniqueKeysWithValues: rows.map { ($0.exerciseId, $0.restSeconds) })
        exerciseDisplayNameByExerciseId = Dictionary(uniqueKeysWithValues: rows.compactMap { row in
            guard let name = row.displayName?.trimmingCharacters(in: .whitespacesAndNewlines), !name.isEmpty else {
                return nil
            }
            return (row.exerciseId, name)
        })
    }

    /// User-facing name: personal alias for system exercises, or the exercise record name.
    func displayName(for exercise: Exercise) -> String {
        if let alias = exerciseDisplayNameByExerciseId[exercise.id], !alias.isEmpty {
            return alias
        }
        return exercise.name
    }

    func hasDisplayAlias(for exercise: Exercise) -> Bool {
        exerciseDisplayNameByExerciseId[exercise.id] != nil
    }

    func restSeconds(for exerciseId: UUID, routineDefault: Int? = nil) -> Int {
        exerciseRestByExerciseId[exerciseId] ?? routineDefault ?? ExerciseRestDefaults.fallback
    }

    func setExerciseRestSeconds(_ seconds: Int, for exerciseId: UUID) async {
        let clamped = max(1, seconds)
        exerciseRestByExerciseId[exerciseId] = clamped

        if isDemoMode {
            saveDemoRestPreferences()
            return
        }

        do {
            try await persistExercisePreference(exerciseId: exerciseId)
        } catch {
            handle(error)
        }
    }

    /// System exercises store a personal alias; custom exercises update the owned exercise row.
    @discardableResult
    func setExerciseDisplayName(_ name: String, for exercise: Exercise) async throws -> Exercise {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw ExtrainError.message("Name cannot be empty.") }

        if exercise.isSystem {
            if trimmed == exercise.name {
                exerciseDisplayNameByExerciseId.removeValue(forKey: exercise.id)
            } else {
                exerciseDisplayNameByExerciseId[exercise.id] = trimmed
            }

            if isDemoMode {
                saveDemoDisplayNames()
                return exercise
            }

            try await persistExercisePreference(exerciseId: exercise.id)
            return exercise
        }

        guard !isDemoMode else {
            var updated = exercise
            updated.name = trimmed
            return updated
        }

        try await supabase.updateExerciseName(id: exercise.id, name: trimmed)
        var updated = exercise
        updated.name = trimmed
        return updated
    }

    func clearExerciseDisplayAlias(for exercise: Exercise) async {
        guard exercise.isSystem else { return }
        exerciseDisplayNameByExerciseId.removeValue(forKey: exercise.id)

        if isDemoMode {
            saveDemoDisplayNames()
            return
        }

        do {
            try await persistExercisePreference(exerciseId: exercise.id)
        } catch {
            handle(error)
        }
    }

    private func persistExercisePreference(exerciseId: UUID) async throws {
        let rest = exerciseRestByExerciseId[exerciseId] ?? ExerciseRestDefaults.fallback
        let displayName = exerciseDisplayNameByExerciseId[exerciseId]
        try await supabase.upsertExercisePreference(
            exerciseId: exerciseId,
            restSeconds: rest,
            displayName: displayName
        )
    }

    // MARK: - Demo storage

    private func loadDemoRestPreferences() -> [UUID: Int] {
        decodeUUIDIntMap(from: UserDefaults.standard.data(forKey: Self.demoRestKey))
    }

    private func saveDemoRestPreferences() {
        if let data = encodeUUIDIntMap(exerciseRestByExerciseId) {
            UserDefaults.standard.set(data, forKey: Self.demoRestKey)
        }
    }

    private func loadDemoDisplayNames() -> [UUID: String] {
        guard let data = UserDefaults.standard.data(forKey: Self.demoDisplayNameKey),
              let raw = try? JSONDecoder().decode([String: String].self, from: data) else {
            return [:]
        }
        return Dictionary(uniqueKeysWithValues: raw.compactMap { key, value in
            guard let id = UUID(uuidString: key) else { return nil }
            return (id, value)
        })
    }

    private func saveDemoDisplayNames() {
        let raw = Dictionary(uniqueKeysWithValues: exerciseDisplayNameByExerciseId.map { ($0.key.uuidString, $0.value) })
        if let data = try? JSONEncoder().encode(raw) {
            UserDefaults.standard.set(data, forKey: Self.demoDisplayNameKey)
        }
    }

    private func decodeUUIDIntMap(from data: Data?) -> [UUID: Int] {
        guard let data,
              let raw = try? JSONDecoder().decode([String: Int].self, from: data) else {
            return [:]
        }
        return Dictionary(uniqueKeysWithValues: raw.compactMap { key, value in
            guard let id = UUID(uuidString: key) else { return nil }
            return (id, value)
        })
    }

    private func encodeUUIDIntMap(_ map: [UUID: Int]) -> Data? {
        let raw = Dictionary(uniqueKeysWithValues: map.map { ($0.key.uuidString, $0.value) })
        return try? JSONEncoder().encode(raw)
    }
}
