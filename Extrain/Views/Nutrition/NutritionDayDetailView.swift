//
//  NutritionDayDetailView.swift
//  Extrain
//

import SwiftUI

struct NutritionDayDetailView: View {
    @Environment(AppState.self) private var appState

    let date: Date

    @State private var entries: [FoodEntry] = []
    @State private var burnedCalories = 0
    @State private var editingEntry: FoodEntry?
    @State private var entryToDelete: FoodEntry?

    private var goal: Int { appState.profile?.dailyCalorieGoal ?? 2200 }
    private var consumed: Int { entries.reduce(0) { $0 + $1.calories } }
    private var totalProtein: Double { entries.compactMap(\.protein).reduce(0, +) }
    private var totalCarbs: Double { entries.compactMap(\.carbs).reduce(0, +) }
    private var totalFat: Double { entries.compactMap(\.fat).reduce(0, +) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                VStack(spacing: 2) {
                    Text(NutritionDayLabels.relativeTitle(for: date))
                        .font(.headline)
                        .foregroundStyle(ExTrainTheme.textPrimary)
                    Text(NutritionDayLabels.subtitle(for: date))
                        .font(.caption)
                        .foregroundStyle(ExTrainTheme.textTertiary)
                }
                .frame(maxWidth: .infinity)

                NutritionDailySummaryCards(
                    goal: goal,
                    consumed: consumed,
                    burned: burnedCalories,
                    bodyWeightKg: appState.profile?.bodyWeight,
                    totalProtein: totalProtein,
                    totalCarbs: totalCarbs,
                    totalFat: totalFat
                )

                NutritionFoodEntriesSection(
                    title: NutritionDayLabels.relativeTitle(for: date),
                    entries: entries,
                    onEdit: { editingEntry = $0 },
                    onDelete: { entryToDelete = $0 }
                )
            }
            .padding(.horizontal, ExTrainTheme.screenPadding)
            .padding(.vertical, 16)
        }
        .background(ExTrainTheme.background)
        .navigationTitle("Day Detail")
        .navigationBarTitleDisplayMode(.inline)
        .task { await load() }
        .refreshable { await load() }
        .sheet(item: $editingEntry) { entry in
            EditFoodSheet(entry: entry) { await load() }
                .environment(appState)
                .presentationDetents([.height(520), .large])
        }
        .confirmationDialog("Delete this entry?", isPresented: deleteBinding, presenting: entryToDelete) { entry in
            Button("Delete", role: .destructive) { Task { await delete(entry) } }
            Button("Cancel", role: .cancel) {}
        }
    }

    private var deleteBinding: Binding<Bool> {
        Binding(get: { entryToDelete != nil }, set: { if !$0 { entryToDelete = nil } })
    }

    private func load() async {
        entries = await appState.supabase.fetchFoodEntries(on: date)
        await loadBurned()
    }

    private func loadBurned() async {
        guard appState.health.isAvailable else {
            burnedCalories = 0
            return
        }
        appState.health.refreshAuthorizationStatus()
        let kcal = await appState.health.activeEnergyKcal(on: date) ?? 0
        burnedCalories = max(0, Int(kcal.rounded()))
    }

    private func delete(_ entry: FoodEntry) async {
        do {
            try await appState.supabase.deleteFoodEntry(id: entry.id)
            await load()
        } catch {
            appState.handle(error)
        }
        entryToDelete = nil
    }
}
