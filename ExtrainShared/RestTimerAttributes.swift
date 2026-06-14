//
//  RestTimerAttributes.swift
//  Extrain
//
//  Shared between the app (starts/updates) and the widget extension (renders UI).
//

import ActivityKit
import Foundation

struct RestTimerAttributes: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        var startedAt: Date
        var endDate: Date
        /// Updated ~every second from the app so lock-screen colors can react in the last 5s.
        var remainingSeconds: Int
    }

    var exerciseName: String
}
