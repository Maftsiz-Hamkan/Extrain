//
//  OfflineSyncEngine.swift
//  Extrain
//
//  Queues workout mutations while offline and replays them when connectivity returns.
//

import Foundation
import Supabase
import os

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
        let url = queueFileURL(for: userId)
        queue = []
        userId = nil
        if let url { try? FileManager.default.removeItem(at: url) }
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

    /// Application Support is the canonical location; fall back to the temporary
    /// directory rather than force-unwrapping if it is unavailable.
    private func queueFileURL(for user: UUID?) -> URL? {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let dir = base.appendingPathComponent("ExtrainCache", isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        } catch {
            AppLog.sync.error("sync dir create failed: \(error.localizedDescription, privacy: .public)")
        }
        let name = user.map { $0.uuidString } ?? "guest"
        return dir.appendingPathComponent("\(name)-sync.json")
    }

    private func loadFromDisk() -> [OfflineMutation] {
        guard let userId, let url = queueFileURL(for: userId) else { return [] }
        guard let raw = try? Data(contentsOf: url) else { return [] }
        return Self.decodeQueue(from: raw)
    }

    /// Persisted on every enqueue/replay. This is correctness-critical for
    /// offline replay and intentionally NOT debounced (mutations are far less
    /// frequent than per-keystroke cache edits, and a lost queue entry would
    /// silently drop a write).
    private func persist() {
        guard let userId, let url = queueFileURL(for: userId) else { return }
        guard let raw = Self.encodeQueue(queue) else { return }
        do {
            try raw.write(to: url, options: .atomic)
        } catch {
            AppLog.sync.error("sync queue write failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    private nonisolated static func encodeQueue(_ queue: [OfflineMutation]) -> Data? {
        try? JSONEncoder().encode(queue)
    }

    private nonisolated static func decodeQueue(from data: Data) -> [OfflineMutation] {
        (try? JSONDecoder().decode([OfflineMutation].self, from: data)) ?? []
    }
}
