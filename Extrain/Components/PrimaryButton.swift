//
//  PrimaryButton.swift
//  Extrain
//

import SwiftUI

struct PrimaryButton: View {
    var title: String
    var systemImage: String?
    var isLoading: Bool = false
    var isEnabled: Bool = true
    var role: Role = .filled
    var action: () -> Void

    enum Role { case filled, tinted, destructive }

    var body: some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            HStack(spacing: 8) {
                if isLoading {
                    ProgressView()
                        .tint(foreground)
                } else {
                    if let systemImage {
                        Image(systemName: systemImage)
                    }
                    Text(title)
                }
            }
            .font(.headline)
            .foregroundStyle(foreground)
            .frame(maxWidth: .infinity)
            .frame(height: 54)
            .background(background)
            .clipShape(RoundedRectangle(cornerRadius: ExTrainTheme.smallCornerRadius, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(!isEnabled || isLoading)
        .opacity(isEnabled ? 1 : 0.5)
    }

    private var foreground: Color {
        switch role {
        case .filled: return .black
        case .tinted: return ExTrainTheme.accent
        case .destructive: return ExTrainTheme.danger
        }
    }

    @ViewBuilder private var background: some View {
        switch role {
        case .filled:
            ExTrainTheme.accentGradient
        case .tinted:
            ExTrainTheme.accent.opacity(0.15)
        case .destructive:
            ExTrainTheme.danger.opacity(0.15)
        }
    }
}
