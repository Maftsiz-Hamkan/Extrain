//
//  EditFoodSheet.swift
//  Extrain
//

import SwiftUI

struct EditFoodSheet: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    let entry: FoodEntry
    var onSaved: () async -> Void

    @State private var meal: Meal
    @State private var name: String
    @State private var quantity: String
    @State private var caloriesText: String
    @State private var proteinText: String
    @State private var carbsText: String
    @State private var fatText: String
    @State private var isWorking = false

    private let proteinColor = Color.cyan
    private let carbsColor = Color.orange
    private let fatColor = Color(red: 0.78, green: 0.45, blue: 0.95)

    init(entry: FoodEntry, onSaved: @escaping () async -> Void) {
        self.entry = entry
        self.onSaved = onSaved
        _meal = State(initialValue: entry.meal)
        _name = State(initialValue: entry.name)
        _quantity = State(initialValue: entry.quantity ?? "")
        _caloriesText = State(initialValue: String(entry.calories))
        _proteinText = State(initialValue: EditFoodSheet.macroString(entry.protein))
        _carbsText = State(initialValue: EditFoodSheet.macroString(entry.carbs))
        _fatText = State(initialValue: EditFoodSheet.macroString(entry.fat))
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

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Edit Entry")
                .font(.title2.weight(.bold))
                .foregroundStyle(ExTrainTheme.textPrimary)

            Picker("Meal", selection: $meal) {
                ForEach(Meal.allCases) { m in Text(m.label).tag(m) }
            }
            .pickerStyle(.segmented)

            NumericField(placeholder: "Food name", text: $name, keyboard: .default)
            NumericField(placeholder: "Quantity (optional)", text: $quantity, keyboard: .default)
            NumericField(placeholder: "Calories", text: $caloriesText, keyboard: .numberPad)

            HStack(spacing: 10) {
                macroField("Protein", $proteinText, proteinColor)
                macroField("Carbs", $carbsText, carbsColor)
                macroField("Fat", $fatText, fatColor)
            }

            PrimaryButton(title: "Save", isLoading: isWorking, isEnabled: !name.isEmpty && (Int(caloriesText) ?? 0) > 0) {
                Task { await save() }
            }
            Spacer()
        }
        .padding(ExTrainTheme.screenPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ExTrainTheme.background)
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
        let qty = quantity.trimmingCharacters(in: .whitespaces)
        do {
            try await appState.supabase.updateFoodEntry(
                id: entry.id,
                meal: meal,
                name: name.trimmingCharacters(in: .whitespaces),
                quantity: qty.isEmpty ? nil : qty,
                calories: kcal,
                protein: parseMacro(proteinText),
                carbs: parseMacro(carbsText),
                fat: parseMacro(fatText)
            )
            Haptics.success()
            await onSaved()
            dismiss()
        } catch {
            appState.handle(error)
        }
    }
}
