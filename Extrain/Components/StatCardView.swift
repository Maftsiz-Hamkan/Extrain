//
//  StatCardView.swift
//  Extrain
//

import SwiftUI

struct StatCardView: View {
    var title: String
    var value: String
    var subtitle: String?
    var systemImage: String?
    var accent: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                if let systemImage {
                    Image(systemName: systemImage)
                        .font(.caption)
                        .foregroundStyle(accent ? ExTrainTheme.accent : ExTrainTheme.textTertiary)
                }
                Text(title.uppercased())
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(ExTrainTheme.textTertiary)
            }
            Text(value)
                .font(.title2.weight(.bold))
                .foregroundStyle(accent ? ExTrainTheme.accent : ExTrainTheme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
            if let subtitle {
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(ExTrainTheme.textSecondary)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .exTrainCard()
    }
}
