//
//  ExercisesView.swift
//  Extrain
//

import SwiftUI

struct ExercisesView: View {
    @Environment(AppState.self) private var appState

    @State private var search = ""
    @State private var group: MuscleGroup?
    @State private var selected: Exercise?
    @State private var showCreate = false

    private var exercises: [Exercise] { appState.exerciseCatalog }

    private var filtered: [Exercise] {
        exercises
            .filter { group == nil || $0.muscleGroup == group }
            .filter { exercise in
                guard !search.isEmpty else { return true }
                let display = appState.displayName(for: exercise)
                return display.localizedCaseInsensitiveContains(search)
                    || exercise.name.localizedCaseInsensitiveContains(search)
            }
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
                
                if filtered.isEmpty {
                    Spacer()
                    EmptyStateView(
                        systemImage: "magnifyingglass",
                        title: "No exercises found",
                        message: "Try a different search or create a custom exercise.",
                        actionTitle: "New exercise",
                        action: { showCreate = true }
                    )
                    .padding(.horizontal, ExTrainTheme.screenPadding)
                    .transition(.scale.combined(with: .opacity))
                    Spacer()
                } else {
                    List {
                        ForEach(grouped, id: \.group) { section in
                            Section {
                                ForEach(section.exercises) { exercise in
                                    Button { 
                                        selected = exercise 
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
            .navigationTitle("Exercises")
            .navigationBarTitleDisplayMode(.large)
            .searchable(text: $search, prompt: "Search exercises")
            .toolbar {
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
                    Button { 
                        showCreate = true 
                    } label: { 
                        Image(systemName: "plus.circle.fill")
                            .font(.title3)
                            .foregroundStyle(
                                LinearGradient(
                                    colors: [.purple, .blue],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                            .symbolEffect(.bounce, value: showCreate)
                    }
                }
            }
            .task { await load() }
            .refreshable { await load() }
            .sheet(item: $selected) { exercise in
                ExerciseDetailView(exercise: exercise).environment(appState)
            }
            .sheet(isPresented: $showCreate) {
                CreateExerciseView { await load() }
                    .environment(appState)
                    .presentationDetents([.medium, .large])
            }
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
            
            Image(systemName: "chevron.right")
                .font(.caption.weight(.semibold))
                .foregroundStyle(ExTrainTheme.textTertiary)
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

    private func load() async {
        if appState.exerciseDisplayNameByExerciseId.isEmpty && appState.exerciseRestByExerciseId.isEmpty {
            await appState.loadExercisePreferences()
        }
        await appState.refreshExerciseCatalog()
    }
}
