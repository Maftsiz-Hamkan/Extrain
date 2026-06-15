//
//  NutritionView.swift
//  Extrain
//

import SwiftUI

struct NutrientBasis: Equatable {
    var caloriesPer100: Double
    var proteinPer100: Double?
    var carbsPer100: Double?
    var fatPer100: Double?
}

struct NutritionView: View {
    @Environment(AppState.self) private var appState

    @State private var entries: [FoodEntry] = []
    @State private var selectedDate = Date()
    @State private var showGoalSheet = false
    @State private var showAddFood = false
    @State private var editingEntry: FoodEntry?
    @State private var entryToDelete: FoodEntry?
    @State private var burnedCalories = 0
    @State private var showDiary = false

    private var goal: Int { appState.profile?.dailyCalorieGoal ?? 2200 }
    private var consumed: Int { entries.reduce(0) { $0 + $1.calories } }
    private var burned: Int { burnedCalories }
    private var netConsumed: Int { consumed - burned }
    private var remaining: Int { goal - netConsumed }

    private var totalProtein: Double { entries.compactMap(\.protein).reduce(0, +) }
    private var totalCarbs: Double { entries.compactMap(\.carbs).reduce(0, +) }
    private var totalFat: Double { entries.compactMap(\.fat).reduce(0, +) }

    private let proteinColor = Color.cyan
    private let carbsColor = Color.orange
    private let fatColor = Color(red: 0.78, green: 0.45, blue: 0.95)

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    ScreenHeaderView(
                        title: "Nutrition",
                        subtitle: "Track your daily intake",
                        trailing: { diaryHeaderButton }
                    )

                    dateNavigator
                    heroCard
                    entriesSection
                }
                .padding(.horizontal, ExTrainTheme.screenPadding)
                .padding(.vertical, 16)
                .padding(.bottom, 88)
                .frame(maxWidth: .infinity)
            }
            .overlay(alignment: .bottomTrailing) { addFoodFAB }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(isPresented: $showDiary) {
                FoodDiaryView().environment(appState)
            }
            .scrollDismissesKeyboard(.immediately)
            .refreshable { await load(); await loadBurned() }
            .task { await load(); await loadBurned() }
            .onAppear { Task { await loadBurned() } }
            .onChange(of: appState.selectedTab) { _, tab in
                if tab == .nutrition { Task { await loadBurned() } }
            }
            .sheet(item: $editingEntry) { entry in
                EditFoodSheet(entry: entry) { await load() }
                    .environment(appState)
                    .presentationDetents([.height(520), .large])
            }
            .sheet(isPresented: $showAddFood) {
                AddFoodSheetView(selectedDate: selectedDate) {
                    await load()
                }
                .environment(appState)
                .presentationDetents([.medium, .large])
                .presentationCornerRadius(24)
            }
            .confirmationDialog("Delete this entry?", isPresented: deleteBinding, presenting: entryToDelete) { entry in
                Button("Delete", role: .destructive) { Task { await delete(entry) } }
                Button("Cancel", role: .cancel) {}
            }
            .sheet(isPresented: $showGoalSheet) {
                NutritionGoalEditSheet(currentGoal: goal)
                    .environment(appState)
                    .presentationDetents([.height(280)])
                    .presentationCornerRadius(24)
            }
        }
    }

    // MARK: - Header button

    private var diaryHeaderButton: some View {
        Button {
            Haptics.tap()
            showDiary = true
        } label: {
            ZStack {
                Circle().fill(ExTrainTheme.surface).frame(width: 44, height: 44)
                Image(systemName: "book.closed.fill")
                    .font(.system(size: 18))
                    .foregroundStyle(ExTrainTheme.accent)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Food diary")
    }

    // MARK: - Date navigator

    private var dateNavigator: some View {
        HStack {
            Button { shiftDay(by: -1) } label: {
                Image(systemName: "chevron.left")
                    .font(.headline)
                    .foregroundStyle(ExTrainTheme.textPrimary)
                    .frame(width: 40, height: 40)
                    .background(ExTrainTheme.surface, in: Circle())
            }
            Spacer()
            VStack(spacing: 2) {
                Text(NutritionDayLabels.relativeTitle(for: selectedDate))
                    .font(.headline).foregroundStyle(ExTrainTheme.textPrimary)
                Text(NutritionDayLabels.subtitle(for: selectedDate))
                    .font(.caption).foregroundStyle(ExTrainTheme.textTertiary)
            }
            Spacer()
            Button { shiftDay(by: 1) } label: {
                Image(systemName: "chevron.right")
                    .font(.headline)
                    .foregroundStyle(ExTrainTheme.textPrimary)
                    .frame(width: 40, height: 40)
                    .background(ExTrainTheme.surface, in: Circle())
            }
            .disabled(isToday)
            .opacity(isToday ? 0.3 : 1)
        }
    }

    // MARK: - Hero card (merges goal + macros)

    private var heroCard: some View {
        VStack(spacing: 14) {
            HStack {
                Text("Daily Nutrition")
                    .font(.headline).foregroundStyle(ExTrainTheme.textPrimary)
                Spacer()
                Button { showGoalSheet = true } label: {
                    Label("Edit", systemImage: "pencil")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(ExTrainTheme.accent)
                }
            }

            VStack(spacing: 3) {
                Text("\(abs(remaining))")
                    .font(.system(size: 54, weight: .bold, design: .rounded))
                    .foregroundStyle(remaining < 0 ? ExTrainTheme.danger : ExTrainTheme.accent)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .contentTransition(.numericText())
                Text(remaining < 0 ? "KCAL OVER BUDGET" : "KCAL REMAINING")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(ExTrainTheme.textTertiary)
            }
            .frame(maxWidth: .infinity)

            HStack(spacing: 0) {
                contextItem("GOAL", goal.formatted())
                Spacer()
                consumedContextItem
                if burned > 0 {
                    Spacer()
                    contextItem("BURNED", "−\(burned.formatted())", color: ExTrainTheme.danger)
                }
            }

            ProgressBar(
                value: goal > 0 ? min(1, max(0, Double(netConsumed) / Double(goal))) : 0,
                tint: netConsumed > goal ? ExTrainTheme.danger : ExTrainTheme.accent
            )

            if burned > 0 {
                HStack(spacing: 6) {
                    Image(systemName: "flame.fill").font(.caption2).foregroundStyle(ExTrainTheme.danger)
                    Text("\(burned) kcal burned from activity credited back to your budget.")
                        .font(.caption2).foregroundStyle(ExTrainTheme.textTertiary)
                    Spacer(minLength: 0)
                }
            }

            Divider().overlay(ExTrainTheme.separator)

            HStack(spacing: 12) {
                ProteinProgressRing(
                    consumedGrams: totalProtein,
                    bodyWeightKg: appState.profile?.bodyWeight,
                    color: proteinColor
                )
                Divider().frame(height: 44).overlay(ExTrainTheme.surfaceElevated)
                MacroLetterSummary(title: "Carbs", grams: totalCarbs, color: carbsColor, letter: "C")
                Divider().frame(height: 44).overlay(ExTrainTheme.surfaceElevated)
                MacroLetterSummary(title: "Fat", grams: totalFat, color: fatColor, letter: "F")
            }
        }
        .exTrainCard()
    }

    private func contextItem(_ label: String, _ value: String, color: Color = ExTrainTheme.textPrimary) -> some View {
        VStack(spacing: 2) {
            Text(value)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(color)
            Text(label)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(ExTrainTheme.textTertiary)
        }
    }

    private var consumedContextItem: some View {
        VStack(spacing: 2) {
            HStack(spacing: 3) {
                Text(consumed.formatted())
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(ExTrainTheme.warning)
                if burned > 0 {
                    Text("−\(burned.formatted())")
                        .font(.caption.weight(.bold))
                        .foregroundStyle(ExTrainTheme.danger)
                }
            }
            Text("CONSUMED")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(ExTrainTheme.textTertiary)
        }
    }

    // MARK: - FAB

    private var addFoodFAB: some View {
        Button {
            Haptics.tap()
            showAddFood = true
        } label: {
            ZStack {
                Circle()
                    .fill(ExTrainTheme.accentGradient)
                    .frame(width: 60, height: 60)
                    .shadow(color: ExTrainTheme.accent.opacity(0.4), radius: 8, y: 4)
                Image(systemName: "plus")
                    .font(.title2.weight(.bold))
                    .foregroundStyle(.white)
            }
        }
        .buttonStyle(.plain)
        .padding(.trailing, ExTrainTheme.screenPadding)
        .padding(.bottom, 24)
    }

    // MARK: - Entries

    private var entriesSection: some View {
        NutritionFoodEntriesSection(
            title: NutritionDayLabels.relativeTitle(for: selectedDate),
            entries: entries,
            emptyTitle: "Nothing logged",
            emptyMessage: isToday
                ? "Tap + to log your first meal."
                : "No meals were logged on this day.",
            onEdit: { editingEntry = $0 },
            onDelete: { entryToDelete = $0 }
        )
    }

    // MARK: - Helpers

    private var isToday: Bool { Calendar.current.isDateInToday(selectedDate) }

    private var deleteBinding: Binding<Bool> {
        Binding(get: { entryToDelete != nil }, set: { if !$0 { entryToDelete = nil } })
    }

    private func shiftDay(by days: Int) {
        let cal = Calendar.current
        guard let newDate = cal.date(byAdding: .day, value: days, to: selectedDate) else { return }
        if days > 0 && cal.startOfDay(for: newDate) > cal.startOfDay(for: Date()) { return }
        Haptics.tap()
        KeyboardDismiss.dismiss()
        selectedDate = newDate
        Task { await load(); await loadBurned() }
    }

    private func load() async {
        entries = await appState.supabase.fetchFoodEntries(on: selectedDate)
    }

    private func loadBurned() async {
        guard appState.health.isAvailable else { burnedCalories = 0; return }
        appState.health.refreshAuthorizationStatus()
        let kcal = await appState.health.activeEnergyKcal(on: selectedDate) ?? 0
        burnedCalories = max(0, Int(kcal.rounded()))
        if burnedCalories > 0 { appState.health.markConnectedIfNeeded() }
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

// MARK: - Add Food Sheet

private struct AddFoodSheetView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    var selectedDate: Date
    var onFoodAdded: () async -> Void

    @State private var meal: Meal = .breakfast
    @State private var foodName = ""
    @State private var amountText = ""
    @State private var unit = "g"
    @State private var caloriesText = ""
    @State private var proteinText = ""
    @State private var carbsText = ""
    @State private var fatText = ""
    @State private var basis: NutrientBasis?
    @State private var showMacroFields = false
    @State private var showScanner = false
    @State private var showFavorites = false
    @State private var recentFoods: [FoodEntry] = []
    @State private var favoriteMeals: [FavoriteMeal] = []

    private let proteinColor = Color.cyan
    private let carbsColor = Color.orange
    private let fatColor = Color(red: 0.78, green: 0.45, blue: 0.95)

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    HStack(spacing: 10) {
                        quickActionButton("Scan Barcode", "barcode.viewfinder") { showScanner = true }
                        quickActionButton("Favorites", "star.fill") { showFavorites = true }
                    }

                    Picker("Meal", selection: $meal) {
                        ForEach(Meal.allCases) { m in Text(m.label).tag(m) }
                    }
                    .pickerStyle(.segmented)

                    NumericField(placeholder: "Food name", text: $foodName, keyboard: .default)

                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("AMOUNT")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(ExTrainTheme.textTertiary)
                            HStack(spacing: 8) {
                                NumericField(
                                    placeholder: basis == nil ? "Qty (optional)" : "Amount",
                                    text: $amountText,
                                    keyboard: .decimalPad
                                )
                                unitPicker
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)

                        VStack(alignment: .leading, spacing: 4) {
                            Text("CALORIES")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(ExTrainTheme.textTertiary)
                            NumericField(
                                placeholder: "kcal",
                                text: $caloriesText,
                                keyboard: .numberPad,
                                alignment: .leading
                            )
                            .disabled(basis != nil)
                            .opacity(basis != nil ? 0.7 : 1)
                        }
                        .frame(width: 96)
                    }

                    Button {
                        withAnimation(.spring(response: 0.3)) { showMacroFields.toggle() }
                    } label: {
                        HStack(spacing: 6) {
                            Text(showMacroFields ? "Hide macros" : "Add macros")
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(ExTrainTheme.accent)
                            Image(systemName: showMacroFields ? "chevron.up" : "chevron.down")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(ExTrainTheme.accent)
                            Spacer()
                        }
                    }
                    .buttonStyle(.plain)

                    if showMacroFields {
                        HStack(spacing: 10) {
                            macroField("Protein", $proteinText, proteinColor)
                            macroField("Carbs", $carbsText, carbsColor)
                            macroField("Fat", $fatText, fatColor)
                        }
                        .transition(.opacity.combined(with: .move(edge: .top)))
                    }

                    if basis != nil {
                        Text("Values scale automatically with the amount. Tap the calculator icon to clear and enter manually.")
                            .font(.caption2)
                            .foregroundStyle(ExTrainTheme.textTertiary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }

                    PrimaryButton(title: "Add Food", systemImage: "plus", isEnabled: canAdd) {
                        KeyboardDismiss.dismiss()
                        Task { await add() }
                    }
                }
                .padding(ExTrainTheme.screenPadding)
                .frame(maxWidth: .infinity)
            }
            .background(ExTrainTheme.background)
            .navigationTitle("Add Food")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .tint(ExTrainTheme.accent)
                }
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { KeyboardDismiss.dismiss() }
                        .fontWeight(.semibold)
                }
            }
            .scrollDismissesKeyboard(.immediately)
            .task { await loadRecents(); await loadFavorites() }
            .sheet(isPresented: $showScanner) {
                BarcodeScannerSheet { product in applyScanned(product) }
            }
            .sheet(isPresented: $showFavorites) {
                FavoriteFoodsSheet(
                    targetMeal: meal,
                    onQuickAdd: { favorite in Task { await quickAddFavorite(favorite) } },
                    onPrefillRecent: { applyRecent($0) },
                    onDataChanged: {
                        await loadRecents()
                        await loadFavorites()
                    }
                )
            }
            .onChange(of: amountText) { _, _ in recomputeFromBasis() }
        }
    }

    // MARK: - Components

    private var unitPicker: some View {
        Menu {
            Button("grams (g)") { unit = "g" }
            Button("milliliters (ml)") { unit = "ml" }
            if basis != nil {
                Divider()
                Button("Clear auto-calc", systemImage: "xmark.circle") { basis = nil }
            }
        } label: {
            HStack(spacing: 4) {
                Text(unit)
                Image(systemName: basis != nil ? "function" : "chevron.up.chevron.down")
                    .font(.caption2)
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(basis != nil ? ExTrainTheme.accent : ExTrainTheme.textSecondary)
            .frame(width: 56)
            .padding(.vertical, 11)
            .background(ExTrainTheme.surfaceElevated, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
    }

    private func quickActionButton(_ title: String, _ systemImage: String, action: @escaping () -> Void) -> some View {
        Button {
            KeyboardDismiss.dismiss()
            Haptics.tap()
            action()
        } label: {
            Label(title, systemImage: systemImage)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(ExTrainTheme.accent)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 11)
                .background(ExTrainTheme.accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func macroField(_ label: String, _ text: Binding<String>, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label.uppercased())
                .font(.caption2.weight(.semibold))
                .foregroundStyle(color)
            NumericField(placeholder: "g", text: text, keyboard: .decimalPad)
        }
    }

    // MARK: - State helpers

    private var canAdd: Bool {
        !foodName.trimmingCharacters(in: .whitespaces).isEmpty && (Int(caloriesText) ?? 0) > 0
    }

    private func parseMacro(_ s: String) -> Double? {
        let t = s.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        guard !t.isEmpty, let v = Double(t), v >= 0 else { return nil }
        return v
    }

    private func macroInputString(_ v: Double?) -> String {
        guard let v else { return "" }
        return v == v.rounded() ? String(Int(v)) : String(format: "%.1f", v)
    }

    private var amountValue: Double? {
        let t = amountText.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        guard !t.isEmpty, let v = Double(t), v >= 0 else { return nil }
        return v
    }

    private func recomputeFromBasis() {
        guard let basis else { return }
        let factor = (amountValue ?? 0) / 100.0
        caloriesText = String(Int((basis.caloriesPer100 * factor).rounded()))
        proteinText = macroInputString(basis.proteinPer100.map { $0 * factor })
        carbsText = macroInputString(basis.carbsPer100.map { $0 * factor })
        fatText = macroInputString(basis.fatPer100.map { $0 * factor })
    }

    private func resetForm() {
        foodName = ""; amountText = ""; unit = "g"; caloriesText = ""
        proteinText = ""; carbsText = ""; fatText = ""
        basis = nil; showMacroFields = false
    }

    private func consumedTimestamp() -> Date {
        if Calendar.current.isDateInToday(selectedDate) { return Date() }
        let cal = Calendar.current
        let t = cal.dateComponents([.hour, .minute, .second], from: Date())
        return cal.date(bySettingHour: t.hour ?? 12, minute: t.minute ?? 0, second: t.second ?? 0, of: selectedDate) ?? selectedDate
    }

    // MARK: - Actions

    private func add() async {
        guard canAdd, let kcal = Int(caloriesText) else { return }
        let name = foodName.trimmingCharacters(in: .whitespaces)
        let qty: String? = amountValue.map { "\(macroInputString($0)) \(unit)" }
        do {
            _ = try await appState.supabase.addFoodEntry(
                meal: meal,
                name: name,
                quantity: qty,
                calories: kcal,
                protein: parseMacro(proteinText),
                carbs: parseMacro(carbsText),
                fat: parseMacro(fatText),
                consumedAt: consumedTimestamp()
            )
            resetForm()
            Haptics.success()
            dismiss()
            Task { await onFoodAdded() }
        } catch {
            appState.handle(error)
        }
    }

    private func quickAddFavorite(_ favorite: FavoriteMeal) async {
        do {
            _ = try await appState.supabase.addFoodEntry(
                meal: meal,
                name: favorite.name,
                quantity: favorite.quantity,
                calories: favorite.calories,
                protein: favorite.protein,
                carbs: favorite.carbs,
                fat: favorite.fat,
                consumedAt: consumedTimestamp()
            )
            Haptics.success()
            Task { await onFoodAdded() }
        } catch {
            appState.handle(error)
        }
    }

    private func applyRecent(_ food: FoodEntry) {
        basis = nil
        foodName = food.name
        caloriesText = String(food.calories)
        proteinText = macroInputString(food.protein)
        carbsText = macroInputString(food.carbs)
        fatText = macroInputString(food.fat)
        if let q = food.quantity, let parsed = parseQuantity(q) {
            amountText = parsed.amount
            unit = parsed.unit
        } else {
            amountText = ""
            unit = "g"
        }
        if food.protein != nil || food.carbs != nil || food.fat != nil {
            showMacroFields = true
        }
        Haptics.success()
    }

    private func parseQuantity(_ s: String) -> (amount: String, unit: String)? {
        let parts = s.split(separator: " ", maxSplits: 1, omittingEmptySubsequences: true)
        guard let first = parts.first, Double(first.replacingOccurrences(of: ",", with: ".")) != nil else { return nil }
        let unitPart = parts.count > 1 ? parts[1].lowercased() : "g"
        return (String(first), unitPart.contains("ml") ? "ml" : "g")
    }

    private func applyScanned(_ product: OFFProduct) {
        foodName = product.displayName
        unit = product.unit ?? "g"

        if let cal100 = product.caloriesPer100g {
            basis = NutrientBasis(
                caloriesPer100: cal100,
                proteinPer100: product.proteinPer100g,
                carbsPer100: product.carbsPer100g,
                fatPer100: product.fatPer100g
            )
            amountText = macroInputString(product.servingQuantity ?? 100)
            recomputeFromBasis()
        } else if let calServ = product.caloriesPerServing, let servQty = product.servingQuantity, servQty > 0 {
            let f = 100.0 / servQty
            basis = NutrientBasis(
                caloriesPer100: calServ * f,
                proteinPer100: product.proteinPerServing.map { $0 * f },
                carbsPer100: product.carbsPerServing.map { $0 * f },
                fatPer100: product.fatPerServing.map { $0 * f }
            )
            amountText = macroInputString(servQty)
            recomputeFromBasis()
        } else {
            basis = nil
            amountText = macroInputString(product.servingQuantity)
            caloriesText = macroInputString(product.caloriesPerServing ?? product.caloriesPer100g)
            proteinText = macroInputString(product.proteinPerServing ?? product.proteinPer100g)
            carbsText = macroInputString(product.carbsPerServing ?? product.carbsPer100g)
            fatText = macroInputString(product.fatPerServing ?? product.fatPer100g)
        }
        if product.proteinPer100g != nil || product.proteinPerServing != nil {
            showMacroFields = true
        }
        Haptics.success()
    }

    private func loadRecents() async {
        recentFoods = await appState.supabase.fetchRecentFoods()
    }

    private func loadFavorites() async {
        favoriteMeals = await appState.supabase.fetchFavoriteMeals()
    }
}
