//
//  GlassCard.swift
//  LLM Calculator
//
//  Card components — clean fills, no entrance animations.
//
//  Created by m.b.kaufman on 19/01/2026.
//

import SwiftUI

// MARK: - Glass Card

struct GlassCard<Content: View>: View {
    let content: Content
    var padding: CGFloat = AppTheme.Spacing.md
    var cornerRadius: CGFloat = AppTheme.CornerRadius.large

    init(
        padding: CGFloat = AppTheme.Spacing.md,
        cornerRadius: CGFloat = AppTheme.CornerRadius.large,
        @ViewBuilder content: () -> Content
    ) {
        self.padding = padding
        self.cornerRadius = cornerRadius
        self.content = content()
    }

    var body: some View {
        content
            .padding(padding)
            .deepGlass(cornerRadius: cornerRadius, shadow: AppTheme.Shadow.subtle)
    }
}

// MARK: - Metric Card

struct MetricCard: View {
    let value: String
    let label: String
    let icon: String
    var iconColor: Color = .blue
    var valueColor: Color = .primary

    var body: some View {
        GlassCard {
            VStack(spacing: AppTheme.Spacing.xs) {
                Image(systemName: icon)
                    .font(.system(size: 28))
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(iconColor)

                Text(value)
                    .font(AppTheme.Typography.metricSmall)
                    .foregroundStyle(valueColor)
                    .minimumScaleFactor(0.5)
                    .lineLimit(1)

                Text(label)
                    .font(AppTheme.Typography.caption)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
        }
    }
}

// MARK: - Info Card

struct InfoCard: View {
    let title: String
    let items: [(label: String, value: String)]
    var icon: String? = nil

    var body: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: AppTheme.Spacing.sm) {
                HStack {
                    if let icon {
                        Image(systemName: icon)
                            .symbolRenderingMode(.hierarchical)
                            .foregroundStyle(AppTheme.Colors.primaryGradient)
                    }
                    Text(title)
                        .font(AppTheme.Typography.headline)
                }

                Divider().opacity(0.5)

                ForEach(items, id: \.label) { item in
                    HStack {
                        Text(item.label).foregroundStyle(.secondary)
                        Spacer()
                        Text(item.value).fontWeight(.medium)
                    }
                    .font(AppTheme.Typography.subheadline)
                }
            }
        }
    }
}

// MARK: - Selectable Card

struct SelectableCard<Content: View>: View {
    let isSelected: Bool
    let action: () -> Void
    let content: Content

    init(
        isSelected: Bool,
        action: @escaping () -> Void,
        @ViewBuilder content: () -> Content
    ) {
        self.isSelected = isSelected
        self.action = action
        self.content = content()
    }

    var body: some View {
        Button(action: action) {
            content
                .padding(AppTheme.Spacing.md)
                .deepGlass(
                    cornerRadius: AppTheme.CornerRadius.medium,
                    shadow: isSelected ? AppTheme.Shadow.medium : AppTheme.Shadow.subtle
                )
                .overlay(
                    RoundedRectangle(cornerRadius: AppTheme.CornerRadius.medium, style: .continuous)
                        .stroke(isSelected ? Color.accentColor.opacity(0.5) : Color.clear, lineWidth: 1.5)
                )
        }
        .buttonStyle(.plain)
        .animation(AppTheme.Animation.quick, value: isSelected)
    }
}

// MARK: - Previews

#Preview("Glass Card") {
    GlassCard {
        VStack {
            Text("Card Title").font(AppTheme.Typography.headline)
            Text("Supporting text").foregroundStyle(.secondary)
        }
    }
    .padding()
}

#Preview("Metric Cards") {
    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 16) {
        MetricCard(value: "64", label: "Max Requests", icon: "arrow.up.arrow.down", iconColor: .mint)
        MetricCard(value: "4.0 GB", label: "Model Size", icon: "brain.head.profile", iconColor: .purple)
        MetricCard(value: "8K", label: "Context", icon: "text.quote", iconColor: .orange)
        MetricCard(value: "128 GB", label: "Total RAM", icon: "memorychip", iconColor: .blue)
    }
    .padding()
}

#Preview("Info Card") {
    InfoCard(
        title: "Hardware Details",
        items: [("Chip", "M4 Max"), ("Memory", "128 GB"), ("GPU Cores", "40")],
        icon: "desktopcomputer"
    )
    .padding()
}

#Preview("Selectable Card") {
    VStack {
        SelectableCard(isSelected: true, action: {}) { Text("Selected") }
        SelectableCard(isSelected: false, action: {}) { Text("Unselected") }
    }
    .padding()
}
