//
//  RestTimerLiveActivity.swift
//  ExtrainWidget
//

import ActivityKit
import SwiftUI
import WidgetKit

private let urgentThreshold = 5
private let lockIconSize: CGFloat = 48

struct RestTimerLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: RestTimerAttributes.self) { context in
            RestTimerLockScreenView(context: context)
                .activityBackgroundTint(Color.black.opacity(0.78))
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    RestTimerLockIcon(context: context, size: 36)
                }
                DynamicIslandExpandedRegion(.center) {
                    VStack(spacing: 2) {
                        Text(context.attributes.exerciseName)
                            .font(.caption2.weight(.medium))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                        RestTimerCountdown(context: context, style: .compactExpanded)
                    }
                }
                DynamicIslandExpandedRegion(.trailing) {
                    RestTimerCountdown(context: context, style: .compact)
                }
            } compactLeading: {
                Image(systemName: "timer")
                    .foregroundStyle(.yellow)
            } compactTrailing: {
                RestTimerCountdown(context: context, style: .compact)
            } minimal: {
                Image(systemName: "timer")
                    .foregroundStyle(.yellow)
            }
        }
    }
}

// MARK: - Lock screen

private struct RestTimerLockScreenView: View {
    let context: ActivityViewContext<RestTimerAttributes>

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            RestTimerLockIcon(context: context, size: lockIconSize)

            VStack(spacing: 2) {
                Text(context.attributes.exerciseName)
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(.white.opacity(0.5))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)

                RestTimerCountdown(context: context, style: .lockScreen)
            }
            .frame(maxWidth: .infinity)

            Color.clear
                .frame(width: lockIconSize, height: lockIconSize)
                .accessibilityHidden(true)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
    }
}

// MARK: - Icon + ring

private struct RestTimerLockIcon: View {
    let context: ActivityViewContext<RestTimerAttributes>
    var size: CGFloat

    private var isUrgent: Bool {
        context.state.remainingSeconds > 0 && context.state.remainingSeconds <= urgentThreshold
    }

    private var fill: Color {
        isUrgent ? .red : Color(red: 155 / 255, green: 92 / 255, blue: 214 / 255)
    }

    var body: some View {
        ZStack {
            Circle()
                .fill(fill)

            // System-driven progress — animates on the lock screen without TimelineView.
            ProgressView(
                timerInterval: context.state.startedAt...context.state.endDate,
                countsDown: true,
                label: { EmptyView() },
                currentValueLabel: { EmptyView() }
            )
            .progressViewStyle(.circular)
            .tint(.white.opacity(0.95))
            .scaleEffect(1.08)

            Image(systemName: "figure.strengthtraining.traditional")
                .font(.system(size: size * 0.38, weight: .bold))
                .foregroundStyle(.white)
        }
        .frame(width: size, height: size)
    }
}

// MARK: - Countdown

private struct RestTimerCountdown: View {
    enum Style { case lockScreen, compact, compactExpanded }

    let context: ActivityViewContext<RestTimerAttributes>
    var style: Style

    private var isUrgent: Bool {
        context.state.remainingSeconds > 0 && context.state.remainingSeconds <= urgentThreshold
    }

    private var color: Color {
        isUrgent ? .red : Color(red: 155 / 255, green: 92 / 255, blue: 214 / 255)
    }

    var body: some View {
        // System-driven countdown text — updates smoothly on the lock screen.
        Text(
            timerInterval: context.state.startedAt...context.state.endDate,
            countsDown: true,
            showsHours: false
        )
        .font(font)
        .foregroundStyle(color)
        .multilineTextAlignment(alignment)
        .monospacedDigit()
        .lineLimit(1)
        .minimumScaleFactor(0.65)
        .frame(maxWidth: frameMaxWidth, alignment: frameAlignment)
    }

    private var font: Font {
        switch style {
        case .lockScreen:
            return .system(size: 44, weight: .bold, design: .rounded).monospacedDigit()
        case .compactExpanded:
            return .title3.weight(.bold).monospacedDigit()
        case .compact:
            return .caption.weight(.bold).monospacedDigit()
        }
    }

    private var alignment: TextAlignment {
        style == .lockScreen ? .center : .trailing
    }

    private var frameAlignment: Alignment {
        style == .lockScreen ? .center : .trailing
    }

    private var frameMaxWidth: CGFloat? {
        style == .compact ? 52 : nil
    }
}
