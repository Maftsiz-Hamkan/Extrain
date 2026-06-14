//
//  PlateCalculatorSheet.swift
//  Extrain
//
//  Computes the plates per side for a target barbell weight.
//

import SwiftUI

struct PlateCalculatorSheet: View {
    @Environment(\.dismiss) private var dismiss
    var units: Units

    @State private var targetText = "60"
    @State private var barText = "20"

    private var plateSet: [Double] {
        units == .kg ? [25, 20, 15, 10, 5, 2.5, 1.25] : [45, 35, 25, 10, 5, 2.5]
    }

    struct PlateResult: Identifiable {
        var plate: Double
        var count: Int
        var id: Double { plate }
    }

    private var perSide: [PlateResult] {
        guard let target = UnitsFormatter.parseDecimal(targetText),
              let bar = UnitsFormatter.parseDecimal(barText),
              target > bar else { return [] }
        var remaining = (target - bar) / 2
        var result: [PlateResult] = []
        for plate in plateSet {
            let count = Int((remaining / plate).rounded(.down) + 1e-6)
            if count > 0 {
                result.append(PlateResult(plate: plate, count: count))
                remaining -= Double(count) * plate
            }
        }
        return result
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Plate Calculator")
                .font(.title2.weight(.bold))
                .foregroundStyle(ExTrainTheme.textPrimary)

            HStack(spacing: 12) {
                labeled("Target") { NumericField(placeholder: "60", text: $targetText) }
                labeled("Bar") { NumericField(placeholder: "20", text: $barText) }
            }

            if perSide.isEmpty {
                EmptyStateView(systemImage: "circle.grid.2x2", title: "Enter a target", message: "Target must be greater than the bar weight.")
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Per side")
                        .font(.headline)
                        .foregroundStyle(ExTrainTheme.textPrimary)
                    ForEach(perSide) { item in
                        HStack {
                            Text("\(UnitsFormatter.trimmedNumber(item.plate)) \(units.label)")
                                .foregroundStyle(ExTrainTheme.textPrimary)
                            Spacer()
                            Text("× \(item.count)")
                                .font(.headline)
                                .foregroundStyle(ExTrainTheme.accent)
                        }
                        .padding(.vertical, 10)
                        .padding(.horizontal, 14)
                        .background(ExTrainTheme.surface, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                    }
                }
            }
            Spacer()
        }
        .padding(ExTrainTheme.screenPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ExTrainTheme.background)
    }

    private func labeled<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title.uppercased()).font(.caption2.weight(.semibold)).foregroundStyle(ExTrainTheme.textTertiary)
            content()
        }
    }
}
