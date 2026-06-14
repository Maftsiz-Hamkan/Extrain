//
//  EditFavoriteMealSheet.swift
//  Extrain
//

import SwiftUI

struct EditFavoriteMealSheet: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    var meal: FavoriteMeal?
    var onSaved: () async -> Void

    @State private var name: String
    @State private var quantity: String
    @State private var caloriesText: String
    @State private var proteinText: String
    @State private var carbsText: String
    @State private var fatText: String
    @State private var isWorking = false
    @State private var showDeleteConfirm = false

    private let proteinColor = Color.cyan
    private let carbsColor = Color.orange
    private let fatColor = Color(red: 0.78, green: 0.45, blue: 0.95)

    init(meal: FavoriteMeal? = nil, onSaved: @escaping () async -> Void) {
        self.meal = meal
        self.onSaved = onSaved
        _name = State(initialValue: meal?.name ?? "")
        _quantity = State(initialValue: meal?.quantity ?? "")
        _caloriesText = State(initialValue: meal.map { String($0.calories) } ?? "")
        _proteinText = State(initialValue: Self.macroString(meal?.protein))
        _carbsText = State(initialValue: Self.macroString(meal?.carbs))
        _fatText = State(initialValue: Self.macroString(meal?.fat))
    }

    private static func macroString(_ v: Double?) -> String {
        guard let v else { return "" }
        return v == v.rounded() ? String(Int(v)) : String(format: "%.1f", v)
    }

    private func parseMacro(_ s: String) -> Double? {
        let t = s.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        guard !t.isEmpty, let v = Double(t), v >= 0 else { return nil }
        return v
    }

    private var isEditing: Bool { meal != nil }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(isEditing ? "Edit Favorite" : "New Favorite")
                        .font(.title2.weight(.bold))
                        .foregroundStyle(ExTrainTheme.textPrimary)

                    Text("Save a meal you eat often. Tap it later to log instantly.")
                        .font(.subheadline)
                        .foregroundStyle(ExTrainTheme.textSecondary)

                    NumericField(placeholder: "Meal name", text: $name, keyboard: .default)
                    NumericField(placeholder: "Quantity (e.g. 200 g)", text: $quantity, keyboard: .default)
                    NumericField(placeholder: "Calories", text: $caloriesText, keyboard: .numberPad)

                    HStack(spacing: 10) {
                        macroField("Protein", $proteinText, proteinColor)
                        macroField("Carbs", $carbsText, carbsColor)
                        macroField("Fat", $fatText, fatColor)
                    }

                    PrimaryButton(
                        title: isEditing ? "Save" : "Add Favorite",
                        isLoading: isWorking,
                        isEnabled: !name.trimmingCharacters(in: .whitespaces).isEmpty && (Int(caloriesText) ?? 0) > 0
                    ) {
                        Task { await save() }
                    }

                    if isEditing {
                        Button("Delete Favorite", role: .destructive) {
                            showDeleteConfirm = true
                        }
                        .font(.subheadline.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.top, 8)
                    }
                }
                .padding(ExTrainTheme.screenPadding)
            }
            .background(ExTrainTheme.background)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .confirmationDialog("Delete this favorite?", isPresented: $showDeleteConfirm) {
                Button("Delete", role: .destructive) { Task { await deleteFavorite() } }
                Button("Cancel", role: .cancel) {}
            }
        }
    }

    private func macroField(_ label: String, _ text: Binding<String>, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label.uppercased())
                .font(.caption2.weight(.semibold))
                .foregroundStyle(color)
            NumericField(placeholder: "g", text: text, keyboard: .decimalPad)
        }
    }

    private func save() async {
        guard let kcal = Int(caloriesText) else { return }
        isWorking = true
        defer { isWorking = false }
        let trimmedName = name.trimmingCharacters(in: .whitespaces)
        let qty = quantity.trimmingCharacters(in: .whitespaces)
        let quantityValue: String? = qty.isEmpty ? nil : qty
        do {
            if let meal {
                try await appState.supabase.updateFavoriteMeal(
                    id: meal.id,
                    name: trimmedName,
                    quantity: quantityValue,
                    calories: kcal,
                    protein: parseMacro(proteinText),
                    carbs: parseMacro(carbsText),
                    fat: parseMacro(fatText)
                )
            } else {
                _ = try await appState.supabase.addFavoriteMeal(
                    name: trimmedName,
                    quantity: quantityValue,
                    calories: kcal,
                    protein: parseMacro(proteinText),
                    carbs: parseMacro(carbsText),
                    fat: parseMacro(fatText)
                )
            }
            Haptics.success()
            await onSaved()
            dismiss()
        } catch {
            appState.handle(error)
        }
    }

    private func deleteFavorite() async {
        guard let meal else { return }
        isWorking = true
        defer { isWorking = false }
        do {
            try await appState.supabase.deleteFavoriteMeal(id: meal.id)
            Haptics.medium()
            await onSaved()
            dismiss()
        } catch {
            appState.handle(error)
        }
    }
}
