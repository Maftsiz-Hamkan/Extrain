//
//  ExTrainTheme.swift
//  Extrain
//
//  Centralized design system. Never hard-code colors inline — always go
//  through ExTrainTheme so the app stays consistent and easy to re-skin.
//

import SwiftUI

enum ThemePreference: String, CaseIterable, Identifiable, Sendable {
    case dark
    case light

    var id: String { rawValue }

    var label: String {
        switch self {
        case .dark: return "Dark"
        case .light: return "Light"
        }
    }

    var colorScheme: ColorScheme {
        switch self {
        case .dark: return .dark
        case .light: return .light
        }
    }
}

enum ExTrainTheme {

    /// Active palette. Updated by `AppState` when the user changes appearance.
    static var preference: ThemePreference = .dark

    private static var isLight: Bool { preference == .light }

    // MARK: - Palette

    static var background: Color {
        isLight
            ? Color(red: 0.90, green: 0.91, blue: 0.93)
            : Color(red: 0.04, green: 0.05, blue: 0.06)
    }

    static var surface: Color {
        isLight
            ? Color.white
            : Color(red: 0.09, green: 0.10, blue: 0.12)
    }

    static var surfaceElevated: Color {
        isLight
            ? Color(red: 0.87, green: 0.88, blue: 0.91)
            : Color(red: 0.13, green: 0.14, blue: 0.17)
    }

    /// Brand purple (#9B5CD6) — works on both backgrounds.
    static let accent = Color(red: 155 / 255, green: 92 / 255, blue: 214 / 255)
    static let accentDim = Color(red: 107 / 255, green: 63 / 255, blue: 150 / 255)

    static var textPrimary: Color {
        isLight ? Color(red: 0.08, green: 0.09, blue: 0.11) : .white
    }

    static var textSecondary: Color {
        isLight ? Color(red: 0.38, green: 0.40, blue: 0.44) : Color(white: 0.66)
    }

    static var textTertiary: Color {
        isLight ? Color(red: 0.55, green: 0.57, blue: 0.60) : Color(white: 0.42)
    }

    static var separator: Color {
        isLight ? Color.black.opacity(0.12) : Color.white.opacity(0.08)
    }

    static var cardStroke: Color {
        isLight ? Color.black.opacity(0.13) : Color.white.opacity(0.06)
    }

    static let danger = Color(red: 0.95, green: 0.35, blue: 0.35)
    static let warning = Color(red: 0.98, green: 0.74, blue: 0.30)

    // MARK: - Metrics

    static let cornerRadius: CGFloat = 18
    static let smallCornerRadius: CGFloat = 12
    static let cardPadding: CGFloat = 16
    static let screenPadding: CGFloat = 20

    // MARK: - Gradients

    static var accentGradient: LinearGradient {
        LinearGradient(
            colors: [accent, accentDim],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    static var quickStartGradient: LinearGradient {
        if isLight {
            return LinearGradient(
                colors: [
                    Color(red: 169 / 255, green: 114 / 255, blue: 224 / 255),
                    accentDim
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
        return LinearGradient(
            colors: [accent, accentDim],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

// MARK: - View Modifiers

private struct ExTrainCard: ViewModifier {
    var padding: CGFloat = ExTrainTheme.cardPadding
    var showsStroke = true

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: ExTrainTheme.cornerRadius, style: .continuous)
                    .fill(ExTrainTheme.surface)
            )
            .overlay(
                Group {
                    if showsStroke {
                        RoundedRectangle(cornerRadius: ExTrainTheme.cornerRadius, style: .continuous)
                            .stroke(ExTrainTheme.cardStroke, lineWidth: 1)
                    }
                }
            )
    }
}

private struct ExTrainScreen: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(ExTrainTheme.background.ignoresSafeArea())
            .tint(ExTrainTheme.accent)
    }
}

extension View {
    /// Wraps content in a standard rounded, bordered card surface.
    func exTrainCard(padding: CGFloat = ExTrainTheme.cardPadding, showsStroke: Bool = true) -> some View {
        modifier(ExTrainCard(padding: padding, showsStroke: showsStroke))
    }

    /// Applies the screen background + accent tint for the active theme.
    func exTrainScreen() -> some View {
        modifier(ExTrainScreen())
    }
}
