//
//  ExercisePickerSheet.swift
//  Extrain
//

import SwiftUI

struct ExercisePickerSheet: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss

    /// Exercise ids that are already added and should be hidden from the list.
    var excludedIds: Set<UUID> = []
    /// When `false`, the sheet stays open so multiple exercises can be added; dismiss with Done.
    var dismissOnPick: Bool = true
    var onPick: (Exercise) -> Void

    @State private var isLoading = false
    @State private var search = ""
    @State private var group: MuscleGroup?
    @State private var pickedIds: Set<UUID> = []

    private var exercises: [Exercise] { appState.exerciseCatalog }

    private var hiddenIds: Set<UUID> { excludedIds.union(pickedIds) }

    private var filtered: [Exercise] {
        exercises
            .filter { !hiddenIds.contains($0.id) }
            .filter { group == nil || $0.muscleGroup == group }
            .filter { exercise in
                guard !search.isEmpty else { return true }
                let display = appState.displayName(for: exercise)
                return display.localizedCaseInsensitiveContains(search)
                    || exercise.name.localizedCaseInsensitiveContains(search)
            }
            .sorted { appState.displayName(for: $0).localizedCaseInsensitiveCompare(appState.displayName(for: $1)) == .orderedAscending }
    }
    
    private var grouped: [(group: MuscleGroup, exercises: [Exercise])] {
        MuscleGroup.allCases.compactMap { mg in
            let items = filtered.filter { $0.muscleGroup == mg }
            return items.isEmpty ? nil : (group: mg, exercises: items)
        }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                // Compact filter section
                if !search.isEmpty || group != nil {
                    filterSection
                        .transition(.move(edge: .top).combined(with: .opacity))
                        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: group)
                        .animation(.spring(response: 0.3, dampingFraction: 0.7), value: search)
                }

                if isLoading {
                    Spacer()
                    VStack(spacing: 20) {
                        ZStack {
                            Circle()
                                .stroke(lineWidth: 3)
                                .foregroundStyle(.purple.opacity(0.2))
                                .frame(width: 60, height: 60)
                            
                            Circle()
                                .trim(from: 0, to: 0.7)
                                .stroke(
                                    LinearGradient(
                                        colors: [.purple, .blue],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    ),
                                    style: StrokeStyle(lineWidth: 3, lineCap: .round)
                                )
                                .frame(width: 60, height: 60)
                                .rotationEffect(.degrees(-90))
                                .rotationEffect(.degrees(isLoading ? 360 : 0))
                                .animation(.linear(duration: 1).repeatForever(autoreverses: false), value: isLoading)
                        }
                        
                        Text("Loading exercises...")
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(ExTrainTheme.textSecondary)
                    }
                    Spacer()
                } else if filtered.isEmpty {
                    Spacer()
                    VStack(spacing: 16) {
                        ZStack {
                            Circle()
                                .fill(ExTrainTheme.textTertiary.opacity(0.1))
                                .frame(width: 80, height: 80)
                            
                            Image(systemName: "magnifyingglass")
                                .font(.system(size: 36))
                                .foregroundStyle(ExTrainTheme.textTertiary)
                        }
                        
                        VStack(spacing: 8) {
                            Text("No exercises found")
                                .font(.headline)
                                .foregroundStyle(ExTrainTheme.textPrimary)
                            
                            Text(emptyMessage)
                                .font(.subheadline)
                                .foregroundStyle(ExTrainTheme.textTertiary)
                                .multilineTextAlignment(.center)
                        }
                    }
                    .padding(.horizontal, ExTrainTheme.screenPadding)
                    .transition(.scale.combined(with: .opacity))
                    Spacer()
                } else {
                    List {
                        ForEach(grouped, id: \.group) { section in
                            Section {
                                ForEach(section.exercises) { exercise in
                                    Button {
                                        Haptics.tap()
                                        withAnimation(.spring(response: 0.3, dampingFraction: 0.6)) {
                                            onPick(exercise)
                                            pickedIds.insert(exercise.id)
                                        }
                                        if dismissOnPick { 
                                            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                                                dismiss() 
                                            }
                                        }
                                    } label: {
                                        exerciseRow(exercise)
                                    }
                                    .listRowBackground(ExTrainTheme.surface)
                                }
                            } header: {
                                sectionHeader(section.group, count: section.exercises.count)
                            }
                        }
                    }
                    .listStyle(.plain)
                    .scrollContentBackground(.hidden)
                }
            }
            .background(ExTrainTheme.background)
            .navigationTitle("Add Exercise")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $search, placement: .navigationBarDrawer(displayMode: .always), prompt: "Search exercises")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    if !dismissOnPick && !pickedIds.isEmpty {
                        HStack(spacing: 6) {
                            Image(systemName: "checkmark.circle.fill")
                                .foregroundStyle(.green)
                            Text("\(pickedIds.count) added")
                                .font(.subheadline.weight(.medium))
                        }
                        .foregroundStyle(ExTrainTheme.textSecondary)
                    }
                }
                
                ToolbarItem(placement: .topBarTrailing) {
                    Menu {
                        Button {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                                group = nil
                            }
                        } label: {
                            Label("All Exercises", systemImage: group == nil ? "checkmark" : "")
                        }
                        
                        Divider()
                        
                        ForEach(MuscleGroup.allCases) { mg in
                            Button {
                                withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                                    group = (group == mg) ? nil : mg
                                }
                            } label: {
                                Label(mg.label, systemImage: group == mg ? "checkmark" : mg.systemImage)
                            }
                        }
                    } label: {
                        Image(systemName: group == nil ? "line.3.horizontal.decrease.circle" : "line.3.horizontal.decrease.circle.fill")
                            .foregroundStyle(group == nil ? ExTrainTheme.textSecondary : ExTrainTheme.accent)
                            .symbolEffect(.bounce, value: group)
                    }
                }
                
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { 
                        dismiss() 
                    }
                    .font(.body.weight(.semibold))
                    .tint(ExTrainTheme.accent)
                }
            }
            .task { await load() }
        }
    }
    
    private var filterSection: some View {
        HStack(spacing: 12) {
            if let currentGroup = group {
                HStack(spacing: 8) {
                    Image(systemName: currentGroup.systemImage)
                        .font(.caption)
                    Text(currentGroup.label)
                        .font(.subheadline.weight(.medium))
                    Button {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) {
                            group = nil
                        }
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.caption)
                    }
                }
                .foregroundStyle(.white)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(
                    Capsule()
                        .fill(
                            LinearGradient(
                                colors: [.purple, .blue],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                )
                .shadow(color: .purple.opacity(0.2), radius: 4, y: 2)
            }
            
            if !search.isEmpty {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass")
                        .font(.caption2)
                    Text("'\(search)'")
                        .font(.caption.weight(.medium))
                        .lineLimit(1)
                }
                .foregroundStyle(ExTrainTheme.textSecondary)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(
                    Capsule()
                        .fill(ExTrainTheme.surface)
                )
            }
            
            Spacer()
            
            Text("\(filtered.count) exercises")
                .font(.caption.weight(.medium))
                .foregroundStyle(ExTrainTheme.textTertiary)
        }
        .padding(.horizontal, ExTrainTheme.screenPadding)
        .padding(.vertical, 8)
        .background(ExTrainTheme.background)
    }
    
    private func exerciseRow(_ exercise: Exercise) -> some View {
        HStack(spacing: 12) {
            // Muscle group icon
            ZStack {
                Circle()
                    .fill(exercise.muscleGroup.color.opacity(0.15))
                    .frame(width: 40, height: 40)
                
                Image(systemName: exercise.muscleGroup.systemImage)
                    .font(.system(size: 16))
                    .foregroundStyle(exercise.muscleGroup.color)
            }
            
            VStack(alignment: .leading, spacing: 4) {
                Text(appState.displayName(for: exercise))
                    .font(.body.weight(.medium))
                    .foregroundStyle(ExTrainTheme.textPrimary)
                
                HStack(spacing: 6) {
                    if appState.hasDisplayAlias(for: exercise) {
                        Text(exercise.name)
                            .font(.caption)
                            .foregroundStyle(ExTrainTheme.textTertiary)
                    } else if let equipment = exercise.equipment, !equipment.isEmpty {
                        Image(systemName: "dumbbell.fill")
                            .font(.caption2)
                            .foregroundStyle(ExTrainTheme.textTertiary)
                        Text(equipment)
                            .font(.caption)
                            .foregroundStyle(ExTrainTheme.textTertiary)
                        
                        if !exercise.isSystem {
                            Text("•")
                                .font(.caption2)
                                .foregroundStyle(ExTrainTheme.textTertiary)
                            Text("Custom")
                                .font(.caption.weight(.medium))
                                .foregroundStyle(ExTrainTheme.accent)
                        }
                    } else if !exercise.isSystem {
                        HStack(spacing: 4) {
                            Image(systemName: "star.fill")
                                .font(.caption2)
                            Text("Custom")
                        }
                        .font(.caption.weight(.medium))
                        .foregroundStyle(ExTrainTheme.accent)
                    }
                }
            }
            
            Spacer()
            
            // Add button with animation
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [.green, .green.opacity(0.8)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 32, height: 32)
                    .shadow(color: .green.opacity(0.3), radius: 4, y: 2)
                
                Image(systemName: "plus")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(.white)
            }
        }
        .padding(.vertical, 4)
    }
    
    private func sectionHeader(_ group: MuscleGroup, count: Int) -> some View {
        HStack(spacing: 8) {
            Image(systemName: group.systemImage)
                .font(.caption)
                .foregroundStyle(group.color)
            
            Text(group.label)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(ExTrainTheme.textPrimary)
            
            Spacer()
            
            Text("\(count)")
                .font(.caption2.weight(.bold))
                .foregroundStyle(.white)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(
                    Capsule()
                        .fill(group.color.opacity(0.8))
                )
        }
        .padding(.vertical, 4)
    }

    private var emptyMessage: String {
        if !search.isEmpty { return "No exercises match \"\(search)\"." }
        if group != nil { return "No exercises in this group yet." }
        return "No exercises available."
    }

    private func load() async {
        let showSpinner = appState.exerciseCatalog.isEmpty
        if showSpinner { isLoading = true }
        defer { isLoading = false }
        if appState.exerciseDisplayNameByExerciseId.isEmpty && appState.exerciseRestByExerciseId.isEmpty {
            await appState.loadExercisePreferences()
        }
        await appState.refreshExerciseCatalog()
    }
}
