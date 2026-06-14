//
//  EmptyStateView.swift
//  Extrain
//
//  Dashed-border empty state card with an optional call to action.
//

import SwiftUI

struct EmptyStateView: View {
    var systemImage: String
    var title: String
    var message: String
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: systemImage)
                .font(.system(size: 38, weight: .regular))
                .foregroundStyle(ExTrainTheme.accent)
            VStack(spacing: 6) {
                Text(title)
                    .font(.headline)
                    .foregroundStyle(ExTrainTheme.textPrimary)
                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(ExTrainTheme.textSecondary)
                    .multilineTextAlignment(.center)
            }
            if let actionTitle, let action {
                Button {
                    Haptics.tap()
                    action()
                } label: {
                    Text(actionTitle)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(ExTrainTheme.accent)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 10)
                        .background(ExTrainTheme.accent.opacity(0.14), in: Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(28)
        .background(
            RoundedRectangle(cornerRadius: ExTrainTheme.cornerRadius, style: .continuous)
                .fill(ExTrainTheme.surface.opacity(0.4))
        )
        .overlay(
            RoundedRectangle(cornerRadius: ExTrainTheme.cornerRadius, style: .continuous)
                .strokeBorder(
                    ExTrainTheme.textTertiary.opacity(0.5),
                    style: StrokeStyle(lineWidth: 1.5, dash: [7, 6])
                )
        )
    }
}
