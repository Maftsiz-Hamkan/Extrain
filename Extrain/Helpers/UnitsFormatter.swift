//
//  UnitsFormatter.swift
//  Extrain
//
//  All weights are stored in KILOGRAMS. Convert to the user's display unit
//  only at the UI boundary using these helpers.
//

import Foundation

enum UnitsFormatter {

    static let lbsPerKg = 2.2046226218

    // MARK: - Conversion

    /// Convert a value entered in the user's units into kilograms (for storage).
    /// Rounded to 4 decimal kg (~0.1 g) so float noise does not accumulate in volume totals.
    static func toKg(_ value: Double, units: Units) -> Double {
        let kg: Double
        switch units {
        case .kg: kg = value
        case .lbs: kg = value / lbsPerKg
        }
        return roundStoredKg(kg)
    }

    /// Convert a stored kilogram value into the user's units (for display).
    static func fromKg(_ kg: Double, units: Units) -> Double {
        switch units {
        case .kg: return kg
        case .lbs: return kg * lbsPerKg
        }
    }

    /// Normalize stored kg values after arithmetic (e.g. volume sums).
    static func roundStoredKg(_ kg: Double) -> Double {
        guard kg.isFinite else { return 0 }
        return (kg * 10_000).rounded(.toNearestOrAwayFromZero) / 10_000
    }

    // MARK: - Display

    /// A trimmed numeric string (e.g. "60", "62.5") in the user's units.
    static func displayWeight(_ kg: Double?, units: Units, includeUnit: Bool = true) -> String {
        guard let kg else { return includeUnit ? "—" : "—" }
        let value = fromKg(kg, units: units)
        let number = trimmedNumber(value)
        return includeUnit ? "\(number) \(units.label)" : number
    }

    static func trimmedNumber(_ value: Double, maxFractionDigits: Int = 2) -> String {
        guard value.isFinite, !value.isNaN else { return "0" }
        let digits = min(max(maxFractionDigits, 0), 4)
        let scale = pow(10.0, Double(digits))
        let rounded = (value * scale).rounded(.toNearestOrAwayFromZero) / scale

        if digits == 0 || abs(rounded - rounded.rounded(.towardZero)) < 1e-9 {
            return String(Int(rounded))
        }

        var text = String(format: "%.\(digits)f", rounded)
        while text.contains("."), text.hasSuffix("0") { text.removeLast() }
        if text.hasSuffix(".") { text.removeLast() }
        return text
    }

    /// Volume in the user's units — always shows decimals when needed (e.g. "32.5 kg").
    static func displayVolume(_ kg: Double, units: Units, includeUnit: Bool = true) -> String {
        let value = fromKg(kg, units: units)
        let number: String
        if abs(value) >= 1000 {
            number = "\(trimmedNumber(value / 1000, maxFractionDigits: 2))k"
        } else {
            number = trimmedNumber(value, maxFractionDigits: 2)
        }
        return includeUnit ? "\(number) \(units.label)" : number
    }

    /// Parse user input allowing comma decimals (e.g. "62,5").
    static func parseDecimal(_ text: String) -> Double? {
        let normalized = text
            .trimmingCharacters(in: .whitespaces)
            .replacingOccurrences(of: ",", with: ".")
        return Double(normalized)
    }

    // MARK: - Plate ladder (barbell increments)

    /// Smallest plate step in the user's display units (2.5 kg / 5 lb).
    static func plateStep(for units: Units) -> Double {
        units == .kg ? 2.5 : 5
    }

    /// Whether a display-unit value sits on the barbell plate ladder (…32.5, 35, 37.5…).
    static func isOnPlateGrid(displayValue: Double, units: Units) -> Bool {
        let step = plateStep(for: units)
        guard displayValue.isFinite, step > 0 else { return true }
        let slots = displayValue / step
        return abs(slots - slots.rounded()) < 1e-6
    }

    /// Next weight up the plate ladder. Off-grid values snap up (37 → 37.5); on-grid values add one step (37.5 → 40).
    static func nextPlateWeight(displayValue: Double, units: Units) -> Double {
        let step = plateStep(for: units)
        if displayValue <= 0 { return step }
        if isOnPlateGrid(displayValue: displayValue, units: units) {
            return displayValue + step
        }
        return ceil(displayValue / step - 1e-9) * step
    }

    /// Previous weight down the plate ladder. Off-grid values snap down (37 → 35); on-grid values subtract one step (37.5 → 35).
    static func previousPlateWeight(displayValue: Double, units: Units) -> Double {
        let step = plateStep(for: units)
        if displayValue <= 0 { return 0 }
        if isOnPlateGrid(displayValue: displayValue, units: units) {
            return max(0, displayValue - step)
        }
        return max(0, floor(displayValue / step + 1e-9) * step)
    }

    // MARK: - Duration

    /// Format seconds as H:MM:SS or M:SS.
    static func formatDuration(_ seconds: Int) -> String {
        let s = max(0, seconds)
        let hours = s / 3600
        let minutes = (s % 3600) / 60
        let secs = s % 60
        if hours > 0 {
            return String(format: "%d:%02d:%02d", hours, minutes, secs)
        }
        return String(format: "%d:%02d", minutes, secs)
    }

    /// Compact duration label like "1h 12m" or "45m".
    static func compactDuration(_ seconds: Int) -> String {
        let s = max(0, seconds)
        let hours = s / 3600
        let minutes = (s % 3600) / 60
        if hours > 0 { return "\(hours)h \(minutes)m" }
        if minutes > 0 { return "\(minutes)m" }
        return "\(s)s"
    }

    // MARK: - Workout math

    /// Estimated 1RM via Epley: w * (1 + reps/30).
    static func estimate1RM(weight: Double, reps: Int) -> Double {
        guard reps > 0 else { return weight }
        if reps == 1 { return weight }
        return weight * (1.0 + Double(reps) / 30.0)
    }

    /// Volume for a single set = weight * reps (kg).
    static func setVolume(weight: Double?, reps: Int?) -> Double {
        roundStoredKg((weight ?? 0) * Double(reps ?? 0))
    }

    /// Elapsed seconds for a workout, accounting for paused time.
    /// If the workout is currently paused, freezes at the moment it was paused.
    static func workoutElapsedSeconds(
        startedAt: Date,
        pausedSeconds: Int,
        pausedAt: Date?,
        now: Date = Date()
    ) -> Int {
        let reference = pausedAt ?? now
        let raw = reference.timeIntervalSince(startedAt) - Double(pausedSeconds)
        return max(0, Int(raw))
    }
}
