//
//  FavoriteFoodsSheet.swift
//  Extrain
//
//  Saved meal templates + recently logged foods for quick adding.
//

import SwiftUI

struct FavoriteFoodsSheet: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    let targetMeal: Meal
    var onQuickAdd: (FavoriteMeal) -> Void
    var onPrefillRecent: (FoodEntry) -> Void
    var onDataChanged: () async -> Void

    @State private var favorites: [FavoriteMeal] = []
    @State private var recents: [FoodEntry] = []
    @State private var isLoading = true
    @State private var search = ""
    @State private var editingFavorite: FavoriteMeal?
    @State private var showNewFavorite = false

    private let proteinColor = Color.cyan
    private let carbsColor = Color.orange
    private let fatColor = Color(red: 0.78, green: 0.45, blue: 0.95)

    private var filteredFavorites: [FavoriteMeal] {
        guard !search.isEmpty else { return favorites }
        return favorites.filter { $0.name.localizedCaseInsensitiveContains(search) }
    }

    private var filteredRecents: [FoodEntry] {
        guard !search.isEmpty else { return recents }
        return recents.filter { $0.name.localizedCaseInsensitiveContains(search) }
    }

    var body: some View {
        NavigationStack {
            Group {
                if isLoading {
                    ProgressView()
                        .tint(ExTrainTheme.accent)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    listContent
                }
            }
            .background(ExTrainTheme.background)
            .navigationTitle("Favorites")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .automatic), prompt: "Search meals")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        showNewFavorite = true
                    } label: {
                        Image(systemName: "plus")
                    }
                    .tint(ExTrainTheme.accent)
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }.tint(ExTrainTheme.accent)
                }
            }
            .task { await reload() }
            .sheet(item: $editingFavorite) { favorite in
                EditFavoriteMealSheet(meal: favorite) {
                    await reload()
                    await onDataChanged()
                }
                .presentationDetents([.medium, .large])
            }
            .sheet(isPresented: $showNewFavorite) {
                EditFavoriteMealSheet {
                    await reload()
                    await onDataChanged()
                }
                .presentationDetents([.medium, .large])
            }
        }
    }

    private var listContent: some View {
        List {
            Section {
                Text("Favorites log instantly to \(targetMeal.label). Recent below fills the form for editing.")
                    .font(.caption)
                    .foregroundStyle(ExTrainTheme.textSecondary)
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 8, trailing: 0))
            }

            Section {
                if filteredFavorites.isEmpty {
                    Text(favorites.isEmpty
                         ? "Create meals you eat often — tap + above."
                         : "No favorites match your search.")
                        .font(.subheadline)
                        .foregroundStyle(ExTrainTheme.textSecondary)
                        .listRowBackground(ExTrainTheme.surface)
                } else {
                    ForEach(filteredFavorites) { favorite in
                        Button {
                            Haptics.success()
                            onQuickAdd(favorite)
                            dismiss()
                        } label: {
                            foodRow(
                                name: favorite.name,
                                quantity: favorite.quantity,
                                calories: favorite.calories,
                                protein: favorite.protein,
                                carbs: favorite.carbs,
                                fat: favorite.fat,
                                trailingIcon: "plus.circle.fill"
                            )
                        }
                        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                            Button {
                                editingFavorite = favorite
                            } label: {
                                Label("Edit", systemImage: "pencil")
                            }
                            .tint(ExTrainTheme.accent)

                            Button(role: .destructive) {
                                Task { await deleteFavorite(favorite) }
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                    }
                }
            } header: {
                Label("Favorites (\(favorites.count))", systemImage: "star.fill")
            }

            Section {
                if filteredRecents.isEmpty {
                    Text(recents.isEmpty
                         ? "Foods you log will appear here to prefill the form."
                         : "No recent foods match your search.")
                        .font(.subheadline)
                        .foregroundStyle(ExTrainTheme.textSecondary)
                        .listRowBackground(ExTrainTheme.surface)
                } else {
                    ForEach(filteredRecents) { food in
                        Button {
                            onPrefillRecent(food)
                            dismiss()
                        } label: {
                            foodRow(
                                name: food.name,
                                quantity: food.quantity,
                                calories: food.calories,
                                protein: food.protein,
                                carbs: food.carbs,
                                fat: food.fat,
                                trailingIcon: "arrow.down.doc"
                            )
                        }
                    }
                }
            } header: {
                Label("Recent (\(recents.count))", systemImage: "clock.arrow.circlepath")
            } footer: {
                Text("Same foods you logged before — tap to prefill the add form.")
                    .font(.caption2)
            }
        }
        .listStyle(.insetGrouped)
        .scrollContentBackground(.hidden)
    }

    private func foodRow(
        name: String,
        quantity: String?,
        calories: Int,
        protein: Double?,
        carbs: Double?,
        fat: Double?,
        trailingIcon: String
    ) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 3) {
                Text(name)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(ExTrainTheme.textPrimary)
                if let q = quantity, !q.isEmpty {
                    Text(q).font(.caption).foregroundStyle(ExTrainTheme.textTertiary)
                }
                if protein != nil || carbs != nil || fat != nil {
                    HStack(spacing: 10) {
                        if let p = protein { macroTag("P", p) }
                        if let c = carbs { macroTag("C", c) }
                        if let f = fat { macroTag("F", f) }
                    }
                }
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 4) {
                Text("\(calories)")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(ExTrainTheme.textSecondary)
                Text("kcal").font(.caption2).foregroundStyle(ExTrainTheme.textTertiary)
                Image(systemName: trailingIcon)
                    .font(.caption)
                    .foregroundStyle(ExTrainTheme.accent)
            }
        }
        .contentShape(Rectangle())
    }

    private func macroTag(_ letter: String, _ grams: Double) -> some View {
        let color: Color = switch letter {
        case "P": proteinColor
        case "C": carbsColor
        default: fatColor
        }
        let text = grams == grams.rounded() ? "\(Int(grams))g" : String(format: "%.1fg", grams)
        return Text("\(letter) \(text)")
            .font(.caption2.weight(.bold))
            .foregroundStyle(color)
    }

    private func deleteFavorite(_ favorite: FavoriteMeal) async {
        do {
            try await appState.supabase.deleteFavoriteMeal(id: favorite.id)
            Haptics.medium()
            await reload()
            await onDataChanged()
        } catch {
            appState.handle(error)
        }
    }

    private func reload() async {
        isLoading = true
        defer { isLoading = false }
        async let fetchedRecents = appState.supabase.fetchRecentFoods()
        async let fetchedFavorites = appState.supabase.fetchFavoriteMeals()
        recents = await fetchedRecents
        favorites = await fetchedFavorites
    }
}
