//
//  RestTimerAttributes.swift
//  Extrain
//
//  Live Activity attributes for the rest timer
//

import ActivityKit
import Foundation

struct RestTimerAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        var startedAt: Date
        var endDate: Date
        var remainingSeconds: Int
    }
    
    var exerciseName: String
}
