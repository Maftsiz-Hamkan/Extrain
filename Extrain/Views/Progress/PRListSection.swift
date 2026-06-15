//
//  PRListSection.swift
//  Extrain
//

import SwiftUI

struct PRListSection: View {
    @Environment(AppState.self) private var appState

    var prs: [PRItem]
    var muscleGroupById: [UUID: MuscleGroup]

    @State private var search = ""
    @State private var collapsedGroups: Set<MuscleGroup> = []

    private var metric: ProgressMetric { appState.progressMetric }

    private var filtered: [PRItem] {
        let query = search.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !query.isEmpty else { return prs }
        return prs.filter { $0.name.lowercased().contains(query) }
    }

    private var grouped: [(MuscleGroup, [PRItem])] {
        let dict = Dictionary(grouping: filtered) { pr in
            muscleGroupById[pr.id] ?? .full_body
        }
        return MuscleGroup.allCases.compactMap { group in
            guard let items = dict[group], !items.isEmpty else { return nil }
            let sorted = items.sorted {
                $0.displayValue(for: metric) > $1.displayValue(for: metric)
            }
            return (group, sorted)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if prs.isEmpty {
                EmptyStateView(
                    systemImage: "trophy",
                    title: "No PRs yet",
                    message: "Complete sets with weight and reps to track your personal records."
                )
            } else {
                summaryHeader
                searchField

                if grouped.isEmpty {
                    Text("No exercises match \"\(search)\".")
                        .font(.subheadline)
                        .foregroundStyle(ExTrainTheme.textSecondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 24)
                } else {
                    ForEach(grouped, id: \.0) { group, items in
                        muscleGroupSection(group: group, items: items)
                    }
                }
            }
        }
    }

    private var summaryHeader: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(ExTrainTheme.accent.opacity(0.15))
                    .frame(width: 48, height: 48)
                Image(systemName: "trophy.fill")
                    .font(.title3)
                    .foregroundStyle(ExTrainTheme.accent)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text("\(prs.count) personal records")
                    .font(.headline)
                    .foregroundStyle(ExTrainTheme.textPrimary)
                Text("Sorted by \(metric.label.lowercased())")
                    .font(.caption)
                    .foregroundStyle(ExTrainTheme.textSecondary)
            }
            Spacer()
        }
        .exTrainCard()
    }

    private var searchField: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(ExTrainTheme.textTertiary)
            TextField("Search exercises", text: $search)
                .foregroundStyle(ExTrainTheme.textPrimary)
            if !search.isEmpty {
                Button {
                    search = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(ExTrainTheme.textTertiary)
                }
                .buttonStyle(.plain)
            }
        }
        .font(.subheadline)
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(ExTrainTheme.surface, in: RoundedRectangle(cornerRadius: ExTrainTheme.smallCornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: ExTrainTheme.smallCornerRadius, style: .continuous)
                .stroke(ExTrainTheme.cardStroke, lineWidth: 1)
        )
    }

    private func muscleGroupSection(group: MuscleGroup, items: [PRItem]) -> some View {
        let isCollapsed = collapsedGroups.contains(group)
        return VStack(alignment: .leading, spacing: 8) {
            Button {
                withAnimation(.easeInOut(duration: 0.2)) {
                    if isCollapsed {
                        collapsedGroups.remove(group)
                    } else {
                        collapsedGroups.insert(group)
                    }
                }
                Haptics.selection()
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: group.systemImage)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(ExTrainTheme.accent)
                        .frame(width: 28)
                    Text(group.label)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(ExTrainTheme.textPrimary)
                    Text("\(items.count)")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(ExTrainTheme.textSecondary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(ExTrainTheme.surfaceElevated, in: Capsule())
                    Spacer()
                    Image(systemName: isCollapsed ? "chevron.down" : "chevron.up")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(ExTrainTheme.textTertiary)
                }
                .padding(.horizontal, 4)
            }
            .buttonStyle(.plain)

            if !isCollapsed {
                VStack(spacing: 8) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, pr in
                        NavigationLink {
                            ExerciseProgressDetailView(exerciseId: pr.id, exerciseName: pr.name)
                                .environment(appState)
                        } label: {
                            prRow(pr, rank: index + 1)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private func prRow(_ pr: PRItem, rank: Int) -> some View {
        HStack(spacing: 12) {
            Text("\(rank)")
                .font(.caption.weight(.bold))
                .foregroundStyle(rank <= 3 ? ExTrainTheme.accent : ExTrainTheme.textTertiary)
                .frame(width: 22)

            VStack(alignment: .leading, spacing: 3) {
                Text(pr.name)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(ExTrainTheme.textPrimary)
                    .lineLimit(1)
                Text(pr.detailSubtitle(for: metric, units: appState.units))
                    .font(.caption)
                    .foregroundStyle(ExTrainTheme.textTertiary)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 2) {
                Text(metric.displayValue(pr.displayValue(for: metric), units: appState.units))
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(ExTrainTheme.accent)
                Text(metric.prSubtitle)
                    .font(.caption2)
                    .foregroundStyle(ExTrainTheme.textTertiary)
            }

            Image(systemName: "chevron.right")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(ExTrainTheme.textTertiary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(ExTrainTheme.surface, in: RoundedRectangle(cornerRadius: ExTrainTheme.smallCornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: ExTrainTheme.smallCornerRadius, style: .continuous)
                .stroke(ExTrainTheme.cardStroke, lineWidth: 1)
        )
    }
}

extension PRItem {
    func detailSubtitle(for metric: ProgressMetric, units: Units) -> String {
        switch metric {
        case .estimated1RM:
            let w = UnitsFormatter.displayWeight(bestOneRMWeight, units: units)
            return "from \(w) × \(bestOneRMReps)"
        case .topWeight:
            return "heaviest set logged"
        case .volume:
            return "best session volume"
        }
    }
}
