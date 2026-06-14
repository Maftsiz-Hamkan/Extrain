//
//  NutritionFoodEntriesSection.swift
//  Extrain
//
//  Meal-grouped food log list shared by Nutrition and the food diary.
//

import SwiftUI

struct NutritionFoodEntriesSection: View {
    var title: String
    var entries: [FoodEntry]
    var emptyTitle: String = "Nothing logged"
    var emptyMessage: String = "No meals were logged on this day."
    var onEdit: (FoodEntry) -> Void
    var onDelete: (FoodEntry) -> Void

    private let proteinColor = Color.cyan
    private let carbsColor = Color.orange
    private let fatColor = Color(red: 0.78, green: 0.45, blue: 0.95)

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionTitle(title)
            if entries.isEmpty {
                EmptyStateView(
                    systemImage: "fork.knife",
                    title: emptyTitle,
                    message: emptyMessage
                )
            } else {
                ForEach(Meal.allCases.sorted(by: { $0.sortOrder < $1.sortOrder })) { meal in
                    let mealEntries = entries.filter { $0.meal == meal }
                    if !mealEntries.isEmpty {
                        mealGroup(meal, mealEntries)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func mealGroup(_ meal: Meal, _ items: [FoodEntry]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label(meal.label, systemImage: meal.systemImage)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(ExTrainTheme.accent)
                Spacer()
                Text("\(items.reduce(0) { $0 + $1.calories }) kcal")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(ExTrainTheme.textTertiary)
            }
            ForEach(items) { entry in
                SwipeToDelete(
                    onDelete: { onDelete(entry) },
                    handle: .trailingHandle(width: 56)
                ) {
                    foodEntryRow(entry)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .exTrainCard()
    }

    private func foodEntryRow(_ entry: FoodEntry) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 3) {
                Text(entry.name)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(ExTrainTheme.textPrimary)
                    .lineLimit(2)
                    .truncationMode(.tail)
                if let q = entry.quantity, !q.isEmpty {
                    Text(q).font(.caption).foregroundStyle(ExTrainTheme.textTertiary)
                }
                if entry.hasMacros {
                    HStack(spacing: 10) {
                        if let p = entry.protein { macroTag("P", p, proteinColor) }
                        if let c = entry.carbs { macroTag("C", c, carbsColor) }
                        if let f = entry.fat { macroTag("F", f, fatColor) }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .onTapGesture { onEdit(entry) }

            Text("\(entry.calories)")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(ExTrainTheme.textSecondary)
                .frame(width: 56, alignment: .trailing)
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 4)
    }

    private func macroTag(_ letter: String, _ grams: Double, _ color: Color) -> some View {
        Text("\(letter) \(gramString(grams))")
            .font(.caption2.weight(.bold))
            .foregroundStyle(color)
    }

    private func gramString(_ g: Double) -> String {
        g == g.rounded() ? "\(Int(g))g" : String(format: "%.1fg", g)
    }
}

enum NutritionProteinGoal {
    static let gramsPerKgBodyWeight = 1.8

    static func dailyTargetGrams(bodyWeightKg: Double?) -> Double? {
        guard let bodyWeightKg, bodyWeightKg > 0 else { return nil }
        return bodyWeightKg * gramsPerKgBodyWeight
    }

    static func ringProgress(consumedGrams: Double, bodyWeightKg: Double?) -> Double {
        guard let target = dailyTargetGrams(bodyWeightKg: bodyWeightKg), target > 0 else { return 0 }
        return min(consumedGrams / target, 1)
    }

    static func percent(consumedGrams: Double, bodyWeightKg: Double?) -> Int? {
        guard let target = dailyTargetGrams(bodyWeightKg: bodyWeightKg), target > 0 else { return nil }
        return Int((consumedGrams / target * 100).rounded())
    }
}

struct ProteinProgressRing: View {
    var consumedGrams: Double
    var bodyWeightKg: Double?
    var color: Color = .cyan

    private var ringProgress: Double {
        NutritionProteinGoal.ringProgress(consumedGrams: consumedGrams, bodyWeightKg: bodyWeightKg)
    }

    private var percentLabel: String {
        if let percent = NutritionProteinGoal.percent(consumedGrams: consumedGrams, bodyWeightKg: bodyWeightKg) {
            return "\(percent)%"
        }
        return "—"
    }

    var body: some View {
        VStack(spacing: 6) {
            ZStack {
                Circle()
                    .stroke(color.opacity(0.18), lineWidth: 4)
                    .frame(width: 40, height: 40)
                Circle()
                    .trim(from: 0, to: ringProgress)
                    .stroke(color, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                    .frame(width: 40, height: 40)
                    .rotationEffect(.degrees(-90))
                Text(percentLabel)
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(color)
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
            }
            .accessibilityLabel(proteinAccessibilityLabel)

            Text("\(Int(consumedGrams.rounded())) g")
                .font(.headline)
                .foregroundStyle(ExTrainTheme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text("PROTEIN")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(ExTrainTheme.textTertiary)
        }
        .frame(maxWidth: .infinity)
    }

    private var proteinAccessibilityLabel: String {
        let eaten = Int(consumedGrams.rounded())
        if let target = NutritionProteinGoal.dailyTargetGrams(bodyWeightKg: bodyWeightKg).map({ Int($0.rounded()) }),
           let percent = NutritionProteinGoal.percent(consumedGrams: consumedGrams, bodyWeightKg: bodyWeightKg) {
            return "Protein \(percent) percent, \(eaten) of \(target) grams"
        }
        return "Protein \(eaten) grams, set body weight for daily target"
    }
}

struct MacroLetterSummary: View {
    var title: String
    var grams: Double
    var color: Color
    var letter: String

    var body: some View {
        VStack(spacing: 6) {
            ZStack {
                Circle().fill(color.opacity(0.18)).frame(width: 32, height: 32)
                Text(letter).font(.caption.weight(.bold)).foregroundStyle(color)
            }
            Text("\(Int(grams.rounded())) g")
                .font(.headline)
                .foregroundStyle(ExTrainTheme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(title.uppercased())
                .font(.caption2.weight(.semibold))
                .foregroundStyle(ExTrainTheme.textTertiary)
        }
        .frame(maxWidth: .infinity)
    }
}

struct NutritionDailySummaryCards: View {
    var goal: Int
    var consumed: Int
    var burned: Int
    var bodyWeightKg: Double?
    var totalProtein: Double
    var totalCarbs: Double
    var totalFat: Double

    private var netConsumed: Int { consumed - burned }
    private var remaining: Int { max(0, goal - netConsumed) }

    private let proteinColor = Color.cyan
    private let carbsColor = Color.orange
    private let fatColor = Color(red: 0.78, green: 0.45, blue: 0.95)

    var body: some View {
        VStack(spacing: 22) {
            goalCard
            macrosCard
        }
    }

    private var goalCard: some View {
        VStack(spacing: 16) {
            HStack {
                Text("Daily Goal")
                    .font(.headline)
                    .foregroundStyle(ExTrainTheme.textPrimary)
                Spacer()
                Text("\(goal) kcal")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(ExTrainTheme.accent)
            }

            HStack(spacing: 12) {
                macroTile("Goal", goal, ExTrainTheme.textPrimary)
                consumedTile
                macroTile("Remaining", remaining, ExTrainTheme.accent)
            }

            ProgressBar(
                value: goal > 0 ? max(0, Double(netConsumed) / Double(goal)) : 0,
                tint: netConsumed > goal ? ExTrainTheme.danger : ExTrainTheme.accent
            )

            if burned > 0 {
                HStack(spacing: 6) {
                    Image(systemName: "flame.fill")
                        .font(.caption2)
                        .foregroundStyle(ExTrainTheme.danger)
                    Text("\(burned) kcal burned from activity credited back to your budget.")
                        .font(.caption2)
                        .foregroundStyle(ExTrainTheme.textTertiary)
                    Spacer(minLength: 0)
                }
            }
        }
        .exTrainCard()
    }

    private var consumedTile: some View {
        VStack(spacing: 4) {
            HStack(spacing: 3) {
                Text("\(consumed)")
                    .font(.title3.weight(.bold))
                    .foregroundStyle(ExTrainTheme.warning)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                if burned > 0 {
                    Text("−\(burned)")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(ExTrainTheme.danger)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
            }
            Text("CONSUMED")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(ExTrainTheme.textTertiary)
        }
        .frame(maxWidth: .infinity)
    }

    private func macroTile(_ title: String, _ value: Int, _ color: Color) -> some View {
        VStack(spacing: 4) {
            Text("\(value)")
                .font(.title3.weight(.bold))
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            Text(title.uppercased())
                .font(.caption2.weight(.semibold))
                .foregroundStyle(ExTrainTheme.textTertiary)
        }
        .frame(maxWidth: .infinity)
    }

    private var macrosCard: some View {
        HStack(spacing: 12) {
            ProteinProgressRing(consumedGrams: totalProtein, bodyWeightKg: bodyWeightKg, color: proteinColor)
            Divider().frame(height: 44).overlay(ExTrainTheme.surfaceElevated)
            MacroLetterSummary(title: "Carbs", grams: totalCarbs, color: carbsColor, letter: "C")
            Divider().frame(height: 44).overlay(ExTrainTheme.surfaceElevated)
            MacroLetterSummary(title: "Fat", grams: totalFat, color: fatColor, letter: "F")
        }
        .exTrainCard()
    }
}
