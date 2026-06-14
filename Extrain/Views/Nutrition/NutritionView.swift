//
//  NutritionView.swift
//  Extrain
//

import SwiftUI

struct NutritionView: View {
    @Environment(AppState.self) private var appState

    @State private var entries: [FoodEntry] = []
    @State private var selectedDate = Date()
    @State private var goalText = ""
    @State private var editingGoal = false

    // Add-food form
    @State private var meal: Meal = .breakfast
    @State private var foodName = ""
    @State private var amountText = ""
    @State private var unit = "g"
    @State private var caloriesText = ""
    @State private var proteinText = ""
    @State private var carbsText = ""
    @State private var fatText = ""
    /// Per-100-unit nutrient density captured from a scan. When present, the
    /// calories/macros recompute automatically from the amount field.
    @State private var basis: NutrientBasis?

    @State private var editingEntry: FoodEntry?
    @State private var entryToDelete: FoodEntry?
    @State private var showScanner = false
    @State private var showFavorites = false
    @State private var recentFoods: [FoodEntry] = []
    @State private var favoriteMeals: [FavoriteMeal] = []
    @State private var burnedCalories = 0
    @State private var showDiary = false

    private var goal: Int { appState.profile?.dailyCalorieGoal ?? 2200 }
    private var consumed: Int { entries.reduce(0) { $0 + $1.calories } }
    /// Calories burned from activity (Apple Health) credit back to the budget.
    private var burned: Int { burnedCalories }
    /// Food eaten minus calories burned by activity.
    private var netConsumed: Int { consumed - burned }
    private var remaining: Int { max(0, goal - netConsumed) }

    private var totalProtein: Double { entries.compactMap(\.protein).reduce(0, +) }
    private var totalCarbs: Double { entries.compactMap(\.carbs).reduce(0, +) }
    private var totalFat: Double { entries.compactMap(\.fat).reduce(0, +) }

    private let proteinColor = Color.cyan
    private let carbsColor = Color.orange
    private let fatColor = Color(red: 0.78, green: 0.45, blue: 0.95)

    /// Nutrient values per 100 units (g or ml). Used to scale by amount.
    struct NutrientBasis: Equatable {
        var caloriesPer100: Double
        var proteinPer100: Double?
        var carbsPer100: Double?
        var fatPer100: Double?
    }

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
                    goalCard
                    macrosCard
                    addFoodCard
                    entriesSection
                }
                .padding(.horizontal, ExTrainTheme.screenPadding)
                .padding(.vertical, 16)
                .frame(maxWidth: .infinity)
                .background {
                    Color.clear
                        .contentShape(Rectangle())
                        .onTapGesture { KeyboardDismiss.dismiss() }
                }
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(isPresented: $showDiary) {
                FoodDiaryView()
                    .environment(appState)
            }
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") { KeyboardDismiss.dismiss() }
                        .fontWeight(.semibold)
                }
            }
            .scrollDismissesKeyboard(.immediately)
            .refreshable { await load(); await loadRecents(); await loadFavorites(); await loadBurned() }
            .task { await load(); await loadRecents(); await loadFavorites(); await loadBurned() }
            .onAppear { Task { await loadBurned() } }
            .onChange(of: appState.selectedTab) { _, tab in
                if tab == .nutrition { Task { await loadBurned() } }
            }
            .sheet(item: $editingEntry) { entry in
                EditFoodSheet(entry: entry) { await load(); await loadRecents(); await loadFavorites() }
                    .environment(appState)
                    .presentationDetents([.height(520), .large])
            }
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
            .confirmationDialog("Delete this entry?", isPresented: deleteBinding, presenting: entryToDelete) { entry in
                Button("Delete", role: .destructive) { Task { await delete(entry) } }
                Button("Cancel", role: .cancel) {}
            }
        }
    }

    // MARK: - Cards

    private var diaryHeaderButton: some View {
        Button {
            Haptics.tap()
            showDiary = true
        } label: {
            ZStack {
                Circle()
                    .fill(ExTrainTheme.surface)
                    .frame(width: 44, height: 44)
                Image(systemName: "book.closed.fill")
                    .font(.system(size: 18))
                    .foregroundStyle(ExTrainTheme.accent)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Food diary")
    }

    private var dateNavigator: some View {
        HStack {
            Button {
                shiftDay(by: -1)
            } label: {
                Image(systemName: "chevron.left")
                    .font(.headline)
                    .foregroundStyle(ExTrainTheme.textPrimary)
                    .frame(width: 40, height: 40)
                    .background(ExTrainTheme.surface, in: Circle())
            }

            Spacer()

            VStack(spacing: 2) {
                Text(NutritionDayLabels.relativeTitle(for: selectedDate))
                    .font(.headline)
                    .foregroundStyle(ExTrainTheme.textPrimary)
                Text(NutritionDayLabels.subtitle(for: selectedDate))
                    .font(.caption)
                    .foregroundStyle(ExTrainTheme.textTertiary)
            }

            Spacer()

            Button {
                shiftDay(by: 1)
            } label: {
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

    private var goalCard: some View {
        VStack(spacing: 16) {
            HStack {
                Text("Daily Goal")
                    .font(.headline)
                    .foregroundStyle(ExTrainTheme.textPrimary)
                Spacer()
                if editingGoal {
                    HStack(spacing: 8) {
                        TextField("Goal", text: $goalText)
                            .keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing)
                            .frame(width: 80)
                            .padding(8)
                            .background(ExTrainTheme.surfaceElevated, in: RoundedRectangle(cornerRadius: 8))
                            .foregroundStyle(ExTrainTheme.textPrimary)
                        Button("Save") { Task { await saveGoal() } }
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(ExTrainTheme.accent)
                    }
                } else {
                    Button {
                        goalText = String(goal)
                        editingGoal = true
                    } label: {
                        Label("\(goal) kcal", systemImage: "pencil")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(ExTrainTheme.accent)
                    }
                }
            }

            HStack(spacing: 12) {
                macroTile("Goal", goal, ExTrainTheme.textPrimary)
                consumedTile
                macroTile("Remaining", remaining, ExTrainTheme.accent)
            }

            ProgressBar(value: goal > 0 ? max(0, Double(netConsumed) / Double(goal)) : 0,
                        tint: netConsumed > goal ? ExTrainTheme.danger : ExTrainTheme.accent)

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

    /// Consumed tile. When activity calories exist, shows "1400 −200" with the
    /// workout deduction in red so the credit is clearly attributed to activity.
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
        .exTrainCard()
    }

    private func macroField(_ label: String, _ text: Binding<String>, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label.uppercased())
                .font(.caption2.weight(.semibold))
                .foregroundStyle(color)
            NumericField(placeholder: "g", text: text, keyboard: .decimalPad)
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

    private var addFoodCard: some View {
        VStack(spacing: 12) {
            HStack(spacing: 10) {
                quickActionButton("Scan Barcode", "barcode.viewfinder") {
                    showScanner = true
                }
                quickActionButton("Favorites", "star.fill") {
                    showFavorites = true
                }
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
                        NumericField(placeholder: basis == nil ? "Qty (optional)" : "Amount", text: $amountText, keyboard: .decimalPad)
                        unitPicker
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                VStack(alignment: .leading, spacing: 4) {
                    Text("CALORIES")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(ExTrainTheme.textTertiary)
                    NumericField(placeholder: "kcal", text: $caloriesText, keyboard: .numberPad, alignment: .leading)
                        .disabled(basis != nil)
                        .opacity(basis != nil ? 0.7 : 1)
                }
                .frame(width: 96)
            }

            HStack(spacing: 10) {
                macroField("Protein", $proteinText, proteinColor)
                macroField("Carbs", $carbsText, carbsColor)
                macroField("Fat", $fatText, fatColor)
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
        .exTrainCard()
        .onChange(of: amountText) { _, _ in recomputeFromBasis() }
    }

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

    private var entriesSection: some View {
        NutritionFoodEntriesSection(
            title: NutritionDayLabels.relativeTitle(for: selectedDate),
            entries: entries,
            emptyTitle: "Nothing logged",
            emptyMessage: isToday
                ? "Add your first meal to start tracking calories."
                : "No meals were logged on this day.",
            onEdit: { editingEntry = $0 },
            onDelete: { entryToDelete = $0 }
        )
    }

    // MARK: - State helpers

    private var canAdd: Bool {
        !foodName.trimmingCharacters(in: .whitespaces).isEmpty && (Int(caloriesText) ?? 0) > 0
    }

    /// Parse an optional macro value from a text field ("" -> nil).
    private func parseMacro(_ s: String) -> Double? {
        let t = s.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        guard !t.isEmpty, let v = Double(t), v >= 0 else { return nil }
        return v
    }

    /// Render an optional macro for prefilling a text field (no trailing ".0").
    private func macroInputString(_ v: Double?) -> String {
        guard let v else { return "" }
        return v == v.rounded() ? String(Int(v)) : String(format: "%.1f", v)
    }

    private var amountValue: Double? {
        let t = amountText.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        guard !t.isEmpty, let v = Double(t), v >= 0 else { return nil }
        return v
    }

    /// When a scan basis is set, recompute calories/macros from the amount.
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
        basis = nil
    }

    private var deleteBinding: Binding<Bool> {
        Binding(get: { entryToDelete != nil }, set: { if !$0 { entryToDelete = nil } })
    }

    private var isToday: Bool { Calendar.current.isDateInToday(selectedDate) }

    /// A timestamp that lands on `selectedDate` but keeps the current clock time,
    /// so entries logged for a past day sort naturally.
    private func consumedTimestamp() -> Date {
        if isToday { return Date() }
        let cal = Calendar.current
        let t = cal.dateComponents([.hour, .minute, .second], from: Date())
        return cal.date(bySettingHour: t.hour ?? 12, minute: t.minute ?? 0, second: t.second ?? 0, of: selectedDate) ?? selectedDate
    }

    // MARK: - Actions

    private func shiftDay(by days: Int) {
        let cal = Calendar.current
        guard let newDate = cal.date(byAdding: .day, value: days, to: selectedDate) else { return }
        // Don't allow navigating into the future.
        if days > 0 && cal.startOfDay(for: newDate) > cal.startOfDay(for: Date()) { return }
        Haptics.tap()
        KeyboardDismiss.dismiss()
        selectedDate = newDate
        Task { await load(); await loadBurned() }
    }

    private func load() async {
        entries = await appState.supabase.fetchFoodEntries(on: selectedDate)
    }

    private func loadRecents() async {
        recentFoods = await appState.supabase.fetchRecentFoods()
    }

    private func loadFavorites() async {
        favoriteMeals = await appState.supabase.fetchFavoriteMeals()
    }

    private func loadBurned() async {
        guard appState.health.isAvailable else {
            burnedCalories = 0
            return
        }
        appState.health.refreshAuthorizationStatus()
        let kcal = await appState.health.activeEnergyKcal(on: selectedDate) ?? 0
        burnedCalories = max(0, Int(kcal.rounded()))
        if burnedCalories > 0 {
            appState.health.markConnectedIfNeeded()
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
            await load()
            await loadRecents()
        } catch {
            appState.handle(error)
        }
    }

    /// Prefill the form from a previously logged food. Values are absolute (no
    /// auto-calc basis), matching how the entry was originally saved.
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
        Haptics.success()
    }

    /// Split a stored quantity label like "330 ml" into ("330", "ml").
    private func parseQuantity(_ s: String) -> (amount: String, unit: String)? {
        let parts = s.split(separator: " ", maxSplits: 1, omittingEmptySubsequences: true)
        guard let first = parts.first, Double(first.replacingOccurrences(of: ",", with: ".")) != nil else { return nil }
        let unitPart = parts.count > 1 ? parts[1].lowercased() : "g"
        return (String(first), unitPart.contains("ml") ? "ml" : "g")
    }

    private func saveGoal() async {
        editingGoal = false
        guard let value = Int(goalText), value > 0 else { return }
        guard appState.supabase.isConfigured else { return }
        do {
            try await appState.supabase.updateProfileFields(ProfilePatch(dailyCalorieGoal: value))
            await appState.reloadProfile()
        } catch {
            appState.handle(error)
        }
    }

    /// Prefill the add-food form from a scanned product. Builds a per-100
    /// nutrient density so the amount field can scale everything, and defaults
    /// the amount to the recommended serving when Open Food Facts provides one.
    private func applyScanned(_ product: OFFProduct) {
        foodName = product.displayName
        unit = product.unit ?? "g"

        if let cal100 = product.caloriesPer100g {
            // Density is known directly (per 100 g/ml).
            basis = NutrientBasis(
                caloriesPer100: cal100,
                proteinPer100: product.proteinPer100g,
                carbsPer100: product.carbsPer100g,
                fatPer100: product.fatPer100g
            )
            amountText = macroInputString(product.servingQuantity ?? 100)
            recomputeFromBasis()
        } else if let calServ = product.caloriesPerServing, let servQty = product.servingQuantity, servQty > 0 {
            // Derive per-100 density from the per-serving values.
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
            // No scalable density: fall back to manual values.
            basis = nil
            amountText = macroInputString(product.servingQuantity)
            caloriesText = macroInputString(product.caloriesPerServing ?? product.caloriesPer100g)
            proteinText = macroInputString(product.proteinPerServing ?? product.proteinPer100g)
            carbsText = macroInputString(product.carbsPerServing ?? product.carbsPer100g)
            fatText = macroInputString(product.fatPerServing ?? product.fatPer100g)
        }
        Haptics.success()
    }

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
            await load()
            await loadRecents()
            await loadFavorites()
        } catch {
            appState.handle(error)
        }
    }

    private func delete(_ entry: FoodEntry) async {
        do {
            try await appState.supabase.deleteFoodEntry(id: entry.id)
            await load()
            await loadRecents()
            await loadFavorites()
        } catch {
            appState.handle(error)
        }
        entryToDelete = nil
    }
}
