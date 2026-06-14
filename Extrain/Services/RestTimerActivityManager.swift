//
//  RestTimerActivityManager.swift
//  Extrain
//

import ActivityKit
import Foundation

enum RestTimerActivityManager {

    private static var current: Activity<RestTimerAttributes>?

    static func start(exerciseName: String, startedAt: Date, endDate: Date) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            #if DEBUG
            print("RestTimerActivity: Live Activities disabled in Settings")
            #endif
            return
        }
        end()

        let remaining = max(0, Int(endDate.timeIntervalSinceNow.rounded(.up)))
        push(exerciseName: exerciseName, startedAt: startedAt, endDate: endDate, remainingSeconds: remaining, request: true)
    }

    static func update(exerciseName: String, startedAt: Date, endDate: Date, remainingSeconds: Int) {
        push(
            exerciseName: exerciseName,
            startedAt: startedAt,
            endDate: endDate,
            remainingSeconds: max(0, remainingSeconds),
            request: false
        )
    }

    static func end() {
        guard let activity = current else { return }
        current = nil
        Task {
            await activity.end(using: nil, dismissalPolicy: .immediate)
        }
    }

    private static func push(
        exerciseName: String,
        startedAt: Date,
        endDate: Date,
        remainingSeconds: Int,
        request: Bool
    ) {
        let attributes = RestTimerAttributes(exerciseName: exerciseName)
        let state = RestTimerAttributes.ContentState(
            startedAt: startedAt,
            endDate: endDate,
            remainingSeconds: remainingSeconds
        )
        let content = ActivityContent(state: state, staleDate: endDate.addingTimeInterval(30))

        if request {
            do {
                current = try Activity.request(
                    attributes: attributes,
                    content: content,
                    pushType: nil
                )
            } catch {
                #if DEBUG
                print("RestTimerActivity start failed: \(error)")
                #endif
            }
            return
        }

        guard let activity = current else {
            start(exerciseName: exerciseName, startedAt: startedAt, endDate: endDate)
            return
        }

        Task {
            await activity.update(content)
        }
    }
}
