//
//  AppTheme.swift
//  LLM Calculator
//
//  Design system — Apple premium.
//  Clean fills, restrained shadows, purposeful typography.
//  No blur on content cards. No infinite animations. No blend modes.
//
//  Created by m.b.kaufman on 19/01/2026.
//

import SwiftUI

// MARK: - App Theme

enum AppTheme {

    // MARK: - Spacing

    enum Spacing {
        static let xxs: CGFloat = 4
        static let xs: CGFloat = 8
        static let sm: CGFloat = 12
        static let md: CGFloat = 16
        static let lg: CGFloat = 24
        static let xl: CGFloat = 32
        static let xxl: CGFloat = 48
    }

    // MARK: - Corner Radius

    enum CornerRadius {
        static let small: CGFloat = 8
        static let medium: CGFloat = 12
        static let large: CGFloat = 16
        static let extraLarge: CGFloat = 24
        static let pill: CGFloat = 100
    }

    // MARK: - Typography

    enum Typography {
        static let heroTitle  = Font.system(size: 48, weight: .bold,     design: .rounded)
        static let largeTitle = Font.system(size: 34, weight: .bold,     design: .rounded)
        static let title      = Font.system(size: 28, weight: .semibold, design: .rounded)
        static let title2     = Font.system(size: 22, weight: .semibold, design: .rounded)
        static let title3     = Font.system(size: 20, weight: .semibold, design: .rounded)
        static let headline   = Font.system(size: 17, weight: .semibold, design: .rounded)
        static let body       = Font.system(size: 17, weight: .regular,  design: .default)
        static let callout    = Font.system(size: 16, weight: .regular,  design: .default)
        static let subheadline = Font.system(size: 15, weight: .regular, design: .default)
        static let footnote   = Font.system(size: 13, weight: .regular,  design: .default)
        static let caption    = Font.system(size: 12, weight: .regular,  design: .default)
        static let metric     = Font.system(size: 56, weight: .bold,     design: .rounded)
        static let metricSmall = Font.system(size: 32, weight: .bold,    design: .rounded)
        static let mono       = Font.system(size: 14, weight: .medium,   design: .monospaced)
    }

    // MARK: - Semantic Colors

    enum Colors {
        static let optimal   = Color.mint
        static let marginal  = Color.orange
        static let impossible = Color.red

        static let systemMemory  = Color.gray.opacity(0.3)
        static let modelMemory   = Color.blue
        static let contextMemory = Color.purple
        static let freeMemory    = Color.mint.opacity(0.3)

        // Brand gradients — used sparingly for emphasis only
        static let primaryGradient = LinearGradient(
            colors: [.blue, .cyan],
            startPoint: .topLeading, endPoint: .bottomTrailing
        )
        static let compatibleGradient = LinearGradient(
            colors: [.mint, .green],
            startPoint: .topLeading, endPoint: .bottomTrailing
        )
        static let warningGradient = LinearGradient(
            colors: [.orange, .yellow],
            startPoint: .topLeading, endPoint: .bottomTrailing
        )
        static let dangerGradient = LinearGradient(
            colors: [.red, .pink],
            startPoint: .topLeading, endPoint: .bottomTrailing
        )
        static let headlineGradient = LinearGradient(
            colors: [.blue, .purple],
            startPoint: .leading, endPoint: .trailing
        )
        static let accentGradient = LinearGradient(
            colors: [.indigo, .cyan],
            startPoint: .topLeading, endPoint: .bottomTrailing
        )
    }

    // MARK: - Shadows
    // Single-layer only. Applied only to floating elements — not content cards.

    enum Shadow {
        /// Keeps the LayeredShadow shape for backward compat, but second layer is zero.
        struct LayeredShadow {
            let color1: Color
            let radius1: CGFloat
            let y1: CGFloat
            let color2: Color   // unused — zeroed out
            let radius2: CGFloat
            let y2: CGFloat
        }

        static let subtle = LayeredShadow(
            color1: .black.opacity(0.07), radius1: 2, y1: 2,
            color2: .clear, radius2: 0, y2: 0
        )
        static let medium = LayeredShadow(
            color1: .black.opacity(0.10), radius1: 4, y1: 4,
            color2: .clear, radius2: 0, y2: 0
        )
        static let deep = LayeredShadow(
            color1: .black.opacity(0.14), radius1: 8, y1: 8,
            color2: .clear, radius2: 0, y2: 0
        )

        // Legacy compatibility
        static let small = (color: Color.black.opacity(0.07), radius: CGFloat(2), x: CGFloat(0), y: CGFloat(2))
    }

    // MARK: - Animations
    // Two speeds. Aliases kept for backward compat.

    enum Animation {
        static let quick    = SwiftUI.Animation.spring(response: 0.35, dampingFraction: 0.82)
        static let standard = SwiftUI.Animation.spring(response: 0.50, dampingFraction: 0.82)

        // Aliases → kept so existing call sites compile without changes
        static let micro    = quick
        static let slow     = standard
        static let spring   = standard
        static let bouncy   = quick
    }
}

// MARK: - Card Modifier (replaces DeepGlassModifier)
//
// Before: blendMode + ultraThinMaterial + LinearGradient + stroke overlay + 2 shadows
// After:  solid adaptive fill + clip + optional single shadow
//
// The `.deepGlass()` extension is kept as an alias so all existing call sites
// compile without changes.

struct CardModifier: ViewModifier {
    var cornerRadius: CGFloat = AppTheme.CornerRadius.large
    var shadowLevel: AppTheme.Shadow.LayeredShadow = AppTheme.Shadow.subtle

    func body(content: Content) -> some View {
        content
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    #if os(macOS)
                    .fill(Color(.controlBackgroundColor))
                    #else
                    .fill(Color(.secondarySystemGroupedBackground))
                    #endif
            )
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .shadow(
                color: shadowLevel.color1,
                radius: shadowLevel.radius1,
                x: 0,
                y: shadowLevel.y1
            )
    }
}

// MARK: - Button Style

struct TactileButtonStyle: ButtonStyle {
    var cornerRadius: CGFloat = AppTheme.CornerRadius.large

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(Color.accentColor)
            )
            .scaleEffect(configuration.isPressed ? 0.97 : 1.0)
            .animation(AppTheme.Animation.quick, value: configuration.isPressed)
    }
}

// MARK: - Layered Shadow Modifier (legacy compat — now single shadow)

struct LayeredShadowModifier: ViewModifier {
    var level: AppTheme.Shadow.LayeredShadow = AppTheme.Shadow.medium

    func body(content: Content) -> some View {
        content
            .shadow(color: level.color1, radius: level.radius1, x: 0, y: level.y1)
    }
}

// MARK: - Gradient Text Modifier

struct GradientTextModifier: ViewModifier {
    var gradient: LinearGradient = AppTheme.Colors.headlineGradient

    func body(content: Content) -> some View {
        content.foregroundStyle(gradient)
    }
}

// MARK: - View Extensions

extension View {

    /// Clean card background. Alias kept as `deepGlass` so all existing call sites compile.
    func deepGlass(
        cornerRadius: CGFloat = AppTheme.CornerRadius.extraLarge,
        shadow: AppTheme.Shadow.LayeredShadow = AppTheme.Shadow.medium
    ) -> some View {
        modifier(CardModifier(cornerRadius: cornerRadius, shadowLevel: shadow))
    }

    /// Single-layer shadow
    func layeredShadow(_ level: AppTheme.Shadow.LayeredShadow = AppTheme.Shadow.medium) -> some View {
        modifier(LayeredShadowModifier(level: level))
    }

    /// Gradient text
    func gradientText(_ gradient: LinearGradient = AppTheme.Colors.headlineGradient) -> some View {
        modifier(GradientTextModifier(gradient: gradient))
    }

    /// Card styling (same as deepGlass, cleaner name for new code)
    func glassCard() -> some View {
        deepGlass(cornerRadius: AppTheme.CornerRadius.large, shadow: AppTheme.Shadow.subtle)
    }

    /// Very subtle tinted card — for inline chips, pills, secondary surfaces
    func subtleCard() -> some View {
        self
            .background(
                RoundedRectangle(cornerRadius: AppTheme.CornerRadius.medium, style: .continuous)
                    .fill(Color.primary.opacity(0.05))
            )
    }

    /// Apply status color
    func statusColor(_ status: CompatibilityStatus) -> some View {
        self.foregroundStyle(status.color)
    }
}

// MARK: - Image Helpers (legacy compat)

extension Image {
    func hierarchicalGradient(_ gradient: LinearGradient) -> some View {
        self
            .symbolRenderingMode(.hierarchical)
            .foregroundStyle(gradient)
    }

    func statusStyled(_ status: CompatibilityStatus) -> some View {
        self
            .symbolRenderingMode(.hierarchical)
            .foregroundStyle(status.color)
    }
}
