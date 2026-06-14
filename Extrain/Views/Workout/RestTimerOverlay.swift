//
//  RestTimerOverlay.swift
//  Extrain
//

import SwiftUI

struct RestTimerOverlay: View {
    var exerciseName: String
    var startedAt: Date
    var endDate: Date
    var now: Date
    var onAdd: () -> Void
    var onSubtract: () -> Void
    var onSkip: () -> Void

    private let circleSize: CGFloat = 256
    private let ringWidth: CGFloat = 6
    private let urgentThreshold = 5

    private var total: TimeInterval {
        max(endDate.timeIntervalSince(startedAt), 1)
    }

    private var remaining: TimeInterval {
        max(0, endDate.timeIntervalSince(now))
    }

    private var remainingSeconds: Int {
        Int(remaining.rounded(.up))
    }

    private var progress: Double {
        min(1, max(0, remaining / total))
    }

    private var isUrgent: Bool {
        remainingSeconds > 0 && remainingSeconds <= urgentThreshold
    }

    private var ringColor: Color {
        isUrgent ? ExTrainTheme.danger : ExTrainTheme.accent
    }

    private var timeColor: Color {
        isUrgent ? ExTrainTheme.danger : .white
    }

    private var totalLabel: String {
        UnitsFormatter.formatDuration(Int(total.rounded()))
    }

    var body: some View {
        ZStack {
            Circle()
                .fill(Color.black)
                .shadow(color: .black.opacity(0.45), radius: 18, y: 6)

            Circle()
                .stroke(Color.white.opacity(0.1), lineWidth: ringWidth)

            Circle()
                .trim(from: 0, to: progress)
                .stroke(
                    ringColor,
                    style: StrokeStyle(lineWidth: ringWidth, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .animation(.linear(duration: 0.35), value: progress)

            VStack(spacing: 10) {
                Text("REST · \(totalLabel)")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(ExTrainTheme.textTertiary)
                    .textCase(.uppercase)

                Text(timerInterval: now...endDate, countsDown: true, showsHours: false)
                    .font(.system(size: 56, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(timeColor)
                    .multilineTextAlignment(.center)
                    .minimumScaleFactor(0.7)
                    .lineLimit(1)
                    .animation(.snappy(duration: 0.2), value: isUrgent)

                Text(exerciseName)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(ExTrainTheme.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .padding(.horizontal, 12)

                HStack(spacing: 12) {
                    adjustButton(title: "−15s", role: .subtract, action: onSubtract)
                    adjustButton(title: "+15s", role: .add, action: onAdd)
                }
                .padding(.top, 4)
            }
            .padding(.horizontal, 20)

            VStack {
                skipButton
                Spacer()
            }
            .frame(width: circleSize, height: circleSize)
            .padding(.top, 14)
        }
        .frame(width: circleSize, height: circleSize)
        .overlay {
            Circle()
                .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Rest timer, \(remainingSeconds) seconds remaining for \(exerciseName)")
    }

    private enum AdjustRole { case add, subtract }

    private func adjustButton(title: String, role: AdjustRole, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.tap()
            action()
        } label: {
            Text(title)
                .font(.subheadline.weight(.bold))
                .foregroundStyle(role == .add ? ExTrainTheme.accent : ExTrainTheme.textSecondary)
                .padding(.horizontal, 18)
                .padding(.vertical, 8)
                .background(
                    (role == .add ? ExTrainTheme.accent : Color.white).opacity(0.15),
                    in: Capsule()
                )
        }
        .buttonStyle(.plain)
    }

    private var skipButton: some View {
        Button {
            Haptics.tap()
            onSkip()
        } label: {
            Image(systemName: "xmark")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(ExTrainTheme.danger)
                .padding(.horizontal, 18)
                .padding(.vertical, 8)
                .background(ExTrainTheme.danger.opacity(0.2), in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Skip rest")
    }
}
