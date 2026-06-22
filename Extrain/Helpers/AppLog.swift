//
//  AppLog.swift
//  Extrain
//
//  Centralized os.Logger categories. Replaces scattered print() calls so
//  failures are filterable in Console.app and never block the user.
//

import Foundation
import os

enum AppLog {
    private static let subsystem = Bundle.main.bundleIdentifier ?? "com.extrain"

    /// On-device cache reads/writes.
    nonisolated static let cache = Logger(subsystem: subsystem, category: "cache")
    /// Offline mutation queue persistence and replay.
    nonisolated static let sync = Logger(subsystem: subsystem, category: "sync")
    /// Supabase reads/auth.
    nonisolated static let data = Logger(subsystem: subsystem, category: "data")
    /// ActivityKit / rest-timer Live Activity.
    nonisolated static let activity = Logger(subsystem: subsystem, category: "liveActivity")
}
