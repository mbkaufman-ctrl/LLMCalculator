//
//  CompatibilityBadge.swift
//  LLM Calculator
//
//  Status indicators — clean fills, no blur, no glow, no infinite animations.
//
//  Created by m.b.kaufman on 19/01/2026.
//

import SwiftUI

// MARK: - Compatibility Badge

/// Clean tinted capsule showing compatibility status.
struct CompatibilityBadge: View {
    let status: CompatibilityStatus
    var showLabel: Bool = true
    var size: BadgeSize = .regular

    enum BadgeSize {
        case compact, regular, large

        var iconSize: CGFloat {
            switch self {
            case .compact: return 14
            case .regular: return 16
            case .large:   return 20
            }
        }
        var font: Font {
            switch self {
            case .compact: return AppTheme.Typography.caption
            case .regular: return AppTheme.Typography.subheadline
            case .large:   return AppTheme.Typography.headline
            }
        }
        var padding: CGFloat {
            switch self {
            case .compact: return 6
            case .regular: return 10
            case .large:   return 14
            }
        }
    }

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: status.symbolName)
                .font(.system(size: size.iconSize, weight: .semibold))
                .symbolRenderingMode(.hierarchical)

            if showLabel {
                Text(status.displayName)
                    .font(size.font)
                    .fontWeight(.medium)
            }
        }
        .foregroundStyle(status.color)
        .padding(.horizontal, size.padding)
        .padding(.vertical, size.padding * 0.6)
        .background(status.color.opacity(0.12), in: Capsule())
    }
}

// MARK: - Status Icon

/// Static SF Symbol with status color. No blur, no infinite animation.
struct StatusIcon: View {
    let status: CompatibilityStatus
    var size: CGFloat = 48

    var body: some View {
        Image(systemName: status.symbolName)
            .font(.system(size: size, weight: .semibold))
            .symbolRenderingMode(.hierarchical)
            .foregroundStyle(status.color)
    }
}

// MARK: - Compatibility Dot

struct CompatibilityDot: View {
    let status: CompatibilityStatus

    var body: some View {
        Circle()
            .fill(status.color)
            .frame(width: 10, height: 10)
    }
}

// MARK: - Traffic Light Indicator

/// The hero status display on the results screen.
/// Flat circle with status color + SF Symbol. Clean entrance, no glow or infinite animation.
struct TrafficLightIndicator: View {
    let status: CompatibilityStatus
    var showLabel: Bool = true
    var size: CGFloat = 80

    @State private var appeared = false

    var body: some View {
        VStack(spacing: AppTheme.Spacing.md) {
            // Status circle
            ZStack {
                Circle()
                    .fill(status.color.opacity(0.15))
                    .frame(width: size * 1.3, height: size * 1.3)

                Circle()
                    .fill(status.color)
                    .frame(width: size, height: size)

                Image(systemName: status.trafficLightSymbol)
                    .font(.system(size: size * 0.38, weight: .bold))
                    .foregroundStyle(.white)
            }
            .scaleEffect(appeared ? 1.0 : 0.85)
            .opacity(appeared ? 1.0 : 0)

            if showLabel {
                VStack(spacing: 4) {
                    Text(status.actionLabel)
                        .font(AppTheme.Typography.title2)
                        .fontWeight(.bold)
                        .foregroundStyle(status.color)

                    Text(status.description)
                        .font(AppTheme.Typography.subheadline)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: 280)
                }
                .opacity(appeared ? 1.0 : 0)
                .offset(y: appeared ? 0 : 6)
            }
        }
        .onAppear {
            withAnimation(AppTheme.Animation.standard) {
                appeared = true
            }
        }
    }
}

// MARK: - Compact Traffic Light

/// Compact status pill for sidebars and list rows.
struct CompactTrafficLight: View {
    let status: CompatibilityStatus

    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(status.color)
                .frame(width: 8, height: 8)

            Text(status.actionLabel)
                .font(AppTheme.Typography.caption)
                .fontWeight(.semibold)
                .foregroundStyle(status.color)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(status.color.opacity(0.10), in: Capsule())
    }
}

// MARK: - Previews

#Preview("Badges") {
    VStack(spacing: 20) {
        ForEach([CompatibilityStatus.optimal, .marginal, .impossible, .unknownSize], id: \.self) { status in
            HStack(spacing: 20) {
                CompatibilityBadge(status: status, size: .compact)
                CompatibilityBadge(status: status, size: .regular)
                CompatibilityBadge(status: status, size: .large)
            }
        }
    }
    .padding()
}

#Preview("Status Icons") {
    HStack(spacing: 40) {
        StatusIcon(status: .optimal)
        StatusIcon(status: .marginal)
        StatusIcon(status: .impossible)
        StatusIcon(status: .unknownSize)
    }
    .padding()
}

#Preview("Dots") {
    HStack(spacing: 10) {
        CompatibilityDot(status: .optimal)
        CompatibilityDot(status: .marginal)
        CompatibilityDot(status: .impossible)
        CompatibilityDot(status: .unknownSize)
    }
    .padding()
}

#Preview("Traffic Lights") {
    HStack(spacing: 40) {
        TrafficLightIndicator(status: .optimal)
        TrafficLightIndicator(status: .marginal)
        TrafficLightIndicator(status: .impossible)
        TrafficLightIndicator(status: .unknownSize)
    }
    .padding()
}

#Preview("Compact Traffic Lights") {
    VStack(spacing: 12) {
        CompactTrafficLight(status: .optimal)
        CompactTrafficLight(status: .marginal)
        CompactTrafficLight(status: .impossible)
        CompactTrafficLight(status: .unknownSize)
    }
    .padding()
}
