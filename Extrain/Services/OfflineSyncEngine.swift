//
//  OfflineSyncEngine.swift
//  Extrain
//
//  Queues workout mutations while offline and replays them when connectivity returns.
//

import Foundation
import Supabase

actor OfflineSyncEngine {

    private var queue: [OfflineMutation] = []
    private var userId: UUID?

    var pendingCount: Int { queue.count }

    func setUserId(_ id: UUID?) {
        guard userId != id else { return }
        userId = id
        queue = loadFromDisk()
    }

    func clear() {
        queue = []
        userId = nil
        try? FileManager.default.removeItem(at: queueFileURL(for: nil))
    }

    func enqueue(_ mutation: OfflineMutation) {
        queue.append(mutation)
        persist()
    }

    /// Replays queued mutations in order. Stops on the first failure.
    @discardableResult
    func flush(client: SupabaseClient) async -> Int {
        var synced = 0
        while !queue.isEmpty {
            let mutation = queue[0]
            do {
                try await apply(mutation, client: client)
                queue.removeFirst()
                synced += 1
                persist()
            } catch {
                break
            }
        }
        return synced
    }

    // MARK: - Apply

    private func apply(_ mutation: OfflineMutation, client: SupabaseClient) async throws {
        switch mutation {
        case .insertWorkout(let payload):
            _ = try await client.from("workouts").insert(payload).execute()
        case .updateWorkoutPause(let id, let patch):
            try await client.from("workouts").update(patch).eq("id", value: id.uuidString).execute()
        case .updateWorkoutName(let id, let patch):
            try await client.from("workouts").update(patch).eq("id", value: id.uuidString).execute()
        case .finishWorkout(let id, let patch):
            try await client.from("workouts").update(patch).eq("id", value: id.uuidString).execute()
        case .deleteWorkout(let id):
            try await client.from("workouts").delete().eq("id", value: id.uuidString).execute()
        case .insertWorkoutExercise(let payload):
            _ = try await client.from("workout_exercises").insert(payload).execute()
        case .deleteWorkoutExercise(let id):
            try await client.from("workout_exercises").delete().eq("id", value: id.uuidString).execute()
        case .insertWorkoutSet(let payload):
            _ = try await client.from("workout_sets").insert(payload).execute()
        case .updateWorkoutSet(let id, let patch):
            try await client.from("workout_sets").update(patch).eq("id", value: id.uuidString).execute()
        case .deleteWorkoutSet(let id):
            try await client.from("workout_sets").delete().eq("id", value: id.uuidString).execute()
        }
    }

    // MARK: - Disk

    private func queueFileURL(for user: UUID?) -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = base.appendingPathComponent("ExtrainCache", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let name = user.map { $0.uuidString } ?? "guest"
        return dir.appendingPathComponent("\(name)-sync.json")
    }

    private func loadFromDisk() -> [OfflineMutation] {
        guard let userId else { return [] }
        let url = queueFileURL(for: userId)
        guard let raw = try? Data(contentsOf: url) else { return [] }
        return Self.decodeQueue(from: raw)
    }

    private func persist() {
        guard let userId else { return }
        let url = queueFileURL(for: userId)
        guard let raw = Self.encodeQueue(queue) else { return }
        try? raw.write(to: url, options: .atomic)
    }

    private nonisolated static func encodeQueue(_ queue: [OfflineMutation]) -> Data? {
        try? JSONEncoder().encode(queue)
    }

    private nonisolated static func decodeQueue(from data: Data) -> [OfflineMutation] {
        (try? JSONDecoder().decode([OfflineMutation].self, from: data)) ?? []
    }
}
