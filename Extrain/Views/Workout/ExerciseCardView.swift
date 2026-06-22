//
//  ExerciseCardView.swift
//  Extrain
//

import SwiftUI

private let restDurationOptions = [30, 60, 90, 120, 180]

private enum SetTableLayout {
    static let spacing: CGFloat = 10
    static let setWidth: CGFloat = 28
    static let typeWidth: CGFloat = 38
    static let checkWidth: CGFloat = 32
    static let rowHeight: CGFloat = 36
    static let stepperButtonWidth: CGFloat = 22
    static let stepperSpacing: CGFloat = 4

    /// SET + gaps + TYPE + gaps + CHECK + gaps (four 10pt gaps across five columns).
    static var fixedTrackWidth: CGFloat {
        setWidth + typeWidth + checkWidth + spacing * 4
    }

    static func metricColumnWidth(forTableWidth width: CGFloat) -> CGFloat {
        max(48, (width - fixedTrackWidth) / 2)
    }
}

/// Shared column grid for header + set rows (everything except the SET number on swipe rows).
private struct SetTableDataColumns<TypeContent: View, WeightContent: View, RepsContent: View, CheckContent: View>: View {
    var metricWidth: CGFloat
    @ViewBuilder var typeContent: () -> TypeContent
    @ViewBuilder var weightContent: () -> WeightContent
    @ViewBuilder var repsContent: () -> RepsContent
    @ViewBuilder var checkContent: () -> CheckContent

    var body: some View {
        HStack(spacing: SetTableLayout.spacing) {
            typeContent()
                .frame(width: SetTableLayout.typeWidth, height: SetTableLayout.rowHeight, alignment: .center)
            metricSlot { weightContent() }
            metricSlot { repsContent() }
            checkContent()
                .frame(width: SetTableLayout.checkWidth, height: SetTableLayout.rowHeight, alignment: .center)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func metricSlot<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        content()
            .frame(width: metricWidth, height: SetTableLayout.rowHeight, alignment: .center)
    }
}

struct ExerciseCardView: View {
    @Binding var live: LiveExercise
    var displayName: String
    var units: Units
    var onAddSet: () -> Void
    var onPersistSet: (WorkoutSet) -> Void
    var onDeleteSet: (WorkoutSet) -> Void
    var onDeleteExercise: () -> Void
    var onSetCompleted: (Int) -> Void
    var onRestSecondsChanged: (Int) -> Void
    var onRename: (() -> Void)? = nil

    @State private var tableWidth: CGFloat = 0

    private var metricColumnWidth: CGFloat {
        SetTableLayout.metricColumnWidth(forTableWidth: effectiveTableWidth)
    }

    private var effectiveTableWidth: CGFloat {
        if tableWidth > 1 { return tableWidth }
        // Reasonable fallback before the first layout pass.
        return LayoutFallback.contentWidth - (ExTrainTheme.screenPadding * 2 + ExTrainTheme.cardPadding * 2)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(displayName)
                        .font(.headline)
                        .foregroundStyle(ExTrainTheme.textPrimary)
                    Text(live.exercise.muscleGroup.label)
                        .font(.caption)
                        .foregroundStyle(ExTrainTheme.accent)
                }
                Spacer()
                Menu {
                    Menu {
                        ForEach(restDurationOptions, id: \.self) { seconds in
                            Button {
                                live.restSeconds = seconds
                                onRestSecondsChanged(seconds)
                                Haptics.selection()
                            } label: {
                                if live.restSeconds == seconds {
                                    Label("\(seconds)s rest", systemImage: "checkmark")
                                } else {
                                    Text("\(seconds)s rest")
                                }
                            }
                        }
                    } label: {
                        Label("Rest timer (\(live.restSeconds)s)", systemImage: "timer")
                    }
                    if let onRename {
                        Button(action: onRename) {
                            Label("Rename", systemImage: "pencil")
                        }
                    }
                    Button(role: .destructive) { onDeleteExercise() } label: {
                        Label("Remove Exercise", systemImage: "trash")
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .foregroundStyle(ExTrainTheme.textSecondary)
                        .frame(width: 32, height: 32)
                }
            }

            setTable

            Button {
                onAddSet()
            } label: {
                Label("Add Set", systemImage: "plus")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(ExTrainTheme.accent)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .background(ExTrainTheme.accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
            .buttonStyle(.plain)
        }
        .exTrainCard()
    }

    private var setTable: some View {
        VStack(spacing: 4) {
            setTableHeader

            ForEach(Array(live.sets.enumerated()), id: \.element.id) { index, _ in
                HStack(spacing: SetTableLayout.spacing) {
                    Text("\(index + 1)")
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(ExTrainTheme.textSecondary)
                        .frame(width: SetTableLayout.setWidth, height: SetTableLayout.rowHeight, alignment: .leading)

                    SwipeToDelete(
                        onDelete: { onDeleteSet(live.sets[index]) },
                        handle: .trailingHandle(width: 44)
                    ) {
                        SetRowView(
                            set: $live.sets[index],
                            setNumber: index + 1,
                            units: units,
                            metricColumnWidth: metricColumnWidth,
                            showsSetColumn: false,
                            isSuggested: live.suggestedSetIds.contains(live.sets[index].id),
                            onPersist: { updated in handlePersist(updated, at: index) },
                            onSetCompleted: { onSetCompleted(index) }
                        )
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .background {
            GeometryReader { geo in
                Color.clear
                    .onAppear { tableWidth = geo.size.width }
                    .onChange(of: geo.size.width) { _, width in
                        tableWidth = width
                    }
            }
        }
    }

    private var setTableHeader: some View {
        HStack(spacing: SetTableLayout.spacing) {
            Text("SET")
                .frame(width: SetTableLayout.setWidth, height: SetTableLayout.rowHeight, alignment: .leading)

            SetTableDataColumns(
                metricWidth: metricColumnWidth,
                typeContent: {
                    Text("TYPE")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                },
                weightContent: {
                    setTableMetricHeader(units == .kg ? "KG" : "LBS")
                },
                repsContent: {
                    setTableMetricHeader("REPS")
                },
                checkContent: {
                    Image(systemName: "checkmark")
                        .font(.caption.weight(.semibold))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            )
        }
        .font(.caption2.weight(.semibold))
        .foregroundStyle(ExTrainTheme.textTertiary)
    }

    private func setTableMetricHeader(_ title: String) -> some View {
        HStack(spacing: SetTableLayout.stepperSpacing) {
            Color.clear.frame(width: SetTableLayout.stepperButtonWidth, height: SetTableLayout.rowHeight)
            Text(title)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            Color.clear.frame(width: SetTableLayout.stepperButtonWidth, height: SetTableLayout.rowHeight)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func handlePersist(_ set: WorkoutSet, at index: Int) {
        live.sets[index] = set
        if live.suggestedSetIds.contains(set.id) {
            live.suggestedSetIds.remove(set.id)
        }
        if index == 0 {
            propagateTemplate(fromFirstSet: set)
        }
        onPersistSet(set)
    }

    private func propagateTemplate(fromFirstSet first: WorkoutSet) {
        guard let w = first.weight, let r = first.reps, w > 0, r > 0 else { return }
        for i in 1..<live.sets.count where !live.sets[i].completed {
            let id = live.sets[i].id
            live.sets[i].weight = w
            live.sets[i].reps = r
            live.suggestedSetIds.insert(id)
            onPersistSet(live.sets[i])
        }
    }
}

// MARK: - Set row

private enum SetInputField: Hashable {
    case weight, reps
}

struct SetRowView: View {
    @Binding var set: WorkoutSet
    var setNumber: Int
    var units: Units
    var metricColumnWidth: CGFloat
    var showsSetColumn: Bool = true
    var isSuggested: Bool
    var onPersist: (WorkoutSet) -> Void
    var onSetCompleted: () -> Void

    @FocusState private var focusedField: SetInputField?
    @State private var weightDraft = ""
    @State private var repsDraft = ""

    private var canComplete: Bool {
        guard !set.completed else { return true }
        let w = set.weight ?? 0
        let r = set.reps ?? 0
        return w > 0 && r > 0
    }

    private var weightDisplay: String {
        guard let kg = set.weight else { return "" }
        return UnitsFormatter.trimmedNumber(UnitsFormatter.fromKg(kg, units: units))
    }

    private var repsDisplay: String {
        self.set.reps.map(String.init) ?? ""
    }

    var body: some View {
        HStack(spacing: SetTableLayout.spacing) {
            if showsSetColumn {
                Text("\(setNumber)")
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(ExTrainTheme.textSecondary)
                    .frame(width: SetTableLayout.setWidth, height: SetTableLayout.rowHeight, alignment: .leading)
            }

            SetTableDataColumns(
                metricWidth: metricColumnWidth,
                typeContent: { setTypeControl },
                weightContent: {
                    stepperCell(
                        display: weightDisplay,
                        placeholder: "0",
                        isSuggested: isSuggested && !set.completed,
                        field: .weight,
                        draft: $weightDraft,
                        keyboard: .decimalPad,
                        onDecrement: decrementWeight,
                        onIncrement: incrementWeight
                    )
                },
                repsContent: {
                    stepperCell(
                        display: repsDisplay,
                        placeholder: "0",
                        isSuggested: isSuggested && !set.completed,
                        field: .reps,
                        draft: $repsDraft,
                        keyboard: .numberPad,
                        onDecrement: { adjustReps(by: -1) },
                        onIncrement: { adjustReps(by: 1) }
                    )
                },
                checkContent: { completionControl }
            )
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onAppear { syncDrafts() }
        .onChange(of: set.weight) { _, _ in
            if focusedField != .weight { weightDraft = weightDisplay }
        }
        .onChange(of: set.reps) { _, _ in
            if focusedField != .reps { repsDraft = repsDisplay }
        }
        .onChange(of: focusedField) { old, new in
            if let old, old != new {
                commitDraft(for: old)
            }
            if let new {
                loadDraft(for: new)
            }
            if old != nil && new == nil {
                onPersist(set)
            }
        }
    }

    private var setTypeControl: some View {
        Menu {
            Picker("Set type", selection: Binding(get: { set.setType }, set: { set.setType = $0; onPersist(set) })) {
                ForEach(SetType.allCases) { type in
                    Text(type.label).tag(type)
                }
            }
        } label: {
            Text(set.setType.short)
                .font(.caption.weight(.bold))
                .foregroundStyle(set.setType.tint)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(ExTrainTheme.surfaceElevated, in: RoundedRectangle(cornerRadius: 8))
        }
    }

    private var completionControl: some View {
        Button {
            toggleCompleted()
        } label: {
            Image(systemName: set.completed ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 22))
                .foregroundStyle(set.completed ? ExTrainTheme.accent : (canComplete ? ExTrainTheme.textTertiary : ExTrainTheme.textTertiary.opacity(0.35)))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .buttonStyle(.plain)
        .disabled(!set.completed && !canComplete)
    }

    // MARK: - Stepper layout

    /// `[∨] value [∧]` — chevrons sit outside the value pill so decimals never clip.
    private func stepperCell(
        display: String,
        placeholder: String,
        isSuggested: Bool,
        field: SetInputField,
        draft: Binding<String>,
        keyboard: UIKeyboardType,
        onDecrement: @escaping () -> Void,
        onIncrement: @escaping () -> Void
    ) -> some View {
        HStack(spacing: SetTableLayout.stepperSpacing) {
            if !set.completed {
                stepperButton(systemName: "chevron.down", action: onDecrement)
            } else {
                Color.clear.frame(width: SetTableLayout.stepperButtonWidth, height: SetTableLayout.rowHeight)
            }

            valueBox(
                display: display,
                placeholder: placeholder,
                isSuggested: isSuggested,
                field: field,
                draft: draft,
                keyboard: keyboard
            )

            if !set.completed {
                stepperButton(systemName: "chevron.up", action: onIncrement)
            } else {
                Color.clear.frame(width: SetTableLayout.stepperButtonWidth, height: SetTableLayout.rowHeight)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func stepperButton(systemName: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.caption2.weight(.bold))
                .foregroundStyle(ExTrainTheme.textTertiary)
                .frame(width: SetTableLayout.stepperButtonWidth, height: SetTableLayout.rowHeight)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func valueBox(
        display: String,
        placeholder: String,
        isSuggested: Bool,
        field: SetInputField,
        draft: Binding<String>,
        keyboard: UIKeyboardType
    ) -> some View {
        Group {
            if set.completed {
                Text(display.isEmpty ? placeholder : display)
                    .font(valueFont)
                    .foregroundStyle(valueColor(display: display, placeholder: placeholder, isSuggested: isSuggested))
                    .lineLimit(1)
                    .minimumScaleFactor(0.65)
                    .frame(maxWidth: .infinity)
            } else {
                TextField(placeholder, text: draft)
                    .keyboardType(keyboard)
                    .multilineTextAlignment(.center)
                    .font(valueFont)
                    .foregroundStyle(valueColor(display: display, placeholder: placeholder, isSuggested: isSuggested))
                    .focused($focusedField, equals: field)
                    .onSubmit { commitDraft(for: field) }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .padding(.horizontal, 4)
        .background(ExTrainTheme.surfaceElevated, in: RoundedRectangle(cornerRadius: 8))
    }

    private var valueFont: Font {
        .subheadline.weight(.semibold).monospacedDigit()
    }

    private func valueColor(display: String, placeholder: String, isSuggested: Bool) -> Color {
        if display.isEmpty { return ExTrainTheme.textTertiary.opacity(0.45) }
        return isSuggested ? ExTrainTheme.textTertiary : ExTrainTheme.textPrimary
    }

    private func syncDrafts() {
        if focusedField != .weight { weightDraft = weightDisplay }
        if focusedField != .reps { repsDraft = repsDisplay }
    }

    private func commitEdit() {
        if let field = focusedField {
            commitDraft(for: field)
        }
        focusedField = nil
        onPersist(set)
    }

    private func loadDraft(for field: SetInputField) {
        switch field {
        case .weight:
            weightDraft = weightDisplay
        case .reps:
            repsDraft = repsDisplay
        }
    }

    private func commitDraft(for field: SetInputField) {
        switch field {
        case .weight:
            applyWeightDraft()
        case .reps:
            applyRepsDraft()
        }
    }

    private func applyWeightDraft() {
        let trimmed = weightDraft.trimmingCharacters(in: .whitespaces)
        if trimmed.isEmpty {
            set.weight = nil
        } else if let value = UnitsFormatter.parseDecimal(trimmed) {
            set.weight = UnitsFormatter.toKg(value, units: units)
        }
        weightDraft = weightDisplay
    }

    private func applyRepsDraft() {
        let trimmed = repsDraft.trimmingCharacters(in: .whitespaces)
        if trimmed.isEmpty {
            set.reps = nil
        } else if let value = Int(trimmed) {
            set.reps = value
        }
        repsDraft = repsDisplay
    }

    // MARK: - Actions

    private func toggleCompleted() {
        focusedField = nil
        if set.completed {
            set.completed = false
            Haptics.tap()
            onPersist(set)
            return
        }
        guard canComplete else {
            Haptics.error()
            return
        }
        set.completed = true
        Haptics.success()
        onPersist(set)
        onSetCompleted()
    }

    private func incrementWeight() {
        guard !set.completed else { return }
        commitDraft(for: .weight)
        focusedField = nil
        let display = UnitsFormatter.fromKg(set.weight ?? 0, units: units)
        let next = UnitsFormatter.nextPlateWeight(displayValue: display, units: units)
        set.weight = UnitsFormatter.toKg(next, units: units)
        weightDraft = weightDisplay
        onPersist(set)
        Haptics.selection()
    }

    private func decrementWeight() {
        guard !set.completed else { return }
        commitDraft(for: .weight)
        focusedField = nil
        let display = UnitsFormatter.fromKg(set.weight ?? 0, units: units)
        let previous = UnitsFormatter.previousPlateWeight(displayValue: display, units: units)
        if previous <= 0 {
            set.weight = nil
        } else {
            set.weight = UnitsFormatter.toKg(previous, units: units)
        }
        weightDraft = weightDisplay
        onPersist(set)
        Haptics.selection()
    }

    private func adjustReps(by delta: Int) {
        guard !set.completed else { return }
        commitDraft(for: .reps)
        focusedField = nil
        set.reps = max(0, (set.reps ?? 0) + delta)
        repsDraft = repsDisplay
        onPersist(set)
        Haptics.selection()
    }

    // MARK: - Display helpers
}
