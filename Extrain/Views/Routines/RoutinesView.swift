//
//  RoutinesView.swift
//  Extrain
//

import SwiftUI

struct RoutinesView: View {
    @Environment(AppState.self) private var appState

    @State private var showCreate = false
    @State private var routineToDelete: Routine?
    @State private var selectedRoutine: Routine?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                if appState.routines.isEmpty {
                    EmptyStateView(
                        systemImage: "square.stack.3d.up",
                        title: "No routines yet",
                        message: "Create a routine to quickly start structured workouts.",
                        actionTitle: "Create routine",
                        action: { showCreate = true }
                    )
                    .padding(.top, 20)
                } else {
                    ForEach(appState.routines) { routine in
                        SwipeToDelete(
                            onDelete: { routineToDelete = routine },
                            onTap: { selectedRoutine = routine }
                        ) {
                            routineRow(routine)
                        }
                    }
                }
            }
            .padding(.horizontal, ExTrainTheme.screenPadding)
            .padding(.vertical, 16)
        }
        .background(ExTrainTheme.background)
        .navigationTitle("Routines")
        .navigationBarTitleDisplayMode(.large)
        .navigationDestination(item: $selectedRoutine) { routine in
            RoutineDetailView(routine: routine).environment(appState)
        }
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showCreate = true } label: { Image(systemName: "plus") }
                    .tint(ExTrainTheme.accent)
            }
        }
        .task { await load() }
        .refreshable { await load() }
        .sheet(isPresented: $showCreate) {
            CreateRoutineSheet { await load() }
                .environment(appState)
                .presentationDetents([.height(420)])
        }
        .confirmationDialog("Delete routine?", isPresented: deleteBinding, presenting: routineToDelete) { routine in
            Button("Delete", role: .destructive) { Task { await delete(routine) } }
            Button("Cancel", role: .cancel) {}
        } message: { _ in
            Text("This permanently removes the routine and its exercises.")
        }
    }

    private func routineRow(_ routine: Routine) -> some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(ExTrainTheme.accent.opacity(0.15)).frame(width: 46, height: 46)
                Image(systemName: "square.stack.3d.up.fill").foregroundStyle(ExTrainTheme.accent)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(routine.name).font(.headline).foregroundStyle(ExTrainTheme.textPrimary)
                if let split = routine.splitType {
                    Text(split.label).font(.caption).foregroundStyle(ExTrainTheme.textTertiary)
                }
            }
            Spacer()
            Image(systemName: "chevron.right").font(.caption).foregroundStyle(ExTrainTheme.textTertiary)
        }
        .exTrainCard(showsStroke: false)
    }

    private var deleteBinding: Binding<Bool> {
        Binding(get: { routineToDelete != nil }, set: { if !$0 { routineToDelete = nil } })
    }

    private func load() async {
        await appState.refreshRoutines()
    }

    private func delete(_ routine: Routine) async {
        do {
            try await appState.supabase.deleteRoutine(id: routine.id)
            await load()
        } catch { appState.handle(error) }
        routineToDelete = nil
    }
}

struct CreateRoutineSheet: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    var onCreated: () async -> Void

    @State private var name = ""
    @State private var notes = ""
    @State private var split: SplitType = .full_body
    @State private var isWorking = false

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("New Routine").font(.title2.weight(.bold)).foregroundStyle(ExTrainTheme.textPrimary)

            NumericField(placeholder: "Routine name", text: $name, keyboard: .default)

            Picker("Split", selection: $split) {
                ForEach(SplitType.allCases) { s in Text(s.label).tag(s) }
            }
            .pickerStyle(.menu)
            .tint(ExTrainTheme.accent)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 12).padding(.vertical, 8)
            .background(ExTrainTheme.surfaceElevated, in: RoundedRectangle(cornerRadius: 10))

            NumericField(placeholder: "Notes (optional)", text: $notes, keyboard: .default)

            PrimaryButton(title: "Create", isLoading: isWorking, isEnabled: !name.trimmingCharacters(in: .whitespaces).isEmpty) {
                Task { await create() }
            }
            Spacer()
        }
        .padding(ExTrainTheme.screenPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ExTrainTheme.background)
    }

    private func create() async {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        isWorking = true
        defer { isWorking = false }
        do {
            _ = try await appState.supabase.createRoutine(name: trimmed, notes: notes.isEmpty ? nil : notes, splitType: split)
            Haptics.success()
            await onCreated()
            dismiss()
        } catch { appState.handle(error) }
    }
}
