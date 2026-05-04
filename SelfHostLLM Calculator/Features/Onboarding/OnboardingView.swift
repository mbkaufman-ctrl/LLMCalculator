//
//  OnboardingView.swift
//  LLM Calculator
//
//  Single welcome screen — clean, confident, no pitch.
//
//  Created by m.b.kaufman on 19/01/2026.
//

import SwiftUI

struct OnboardingView: View {
    @AppStorage("hasSeenOnboarding") private var hasSeenOnboarding = false
    @Environment(\.colorScheme) private var colorScheme
    @State private var appeared = false

    private var isDark: Bool { colorScheme == .dark }

    var body: some View {
        VStack(spacing: AppTheme.Spacing.xl) {
            Spacer()

            // Icon
            Image("AppIconImage")
                .resizable()
                .scaledToFit()
                .frame(width: 100, height: 100)
                .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                .opacity(appeared ? 1 : 0)
                .scaleEffect(appeared ? 1 : 0.9)

            // Title + subtitle
            VStack(spacing: AppTheme.Spacing.md) {
                Text("LLM Calculator")
                    .font(AppTheme.Typography.largeTitle)
                    .fontWidth(.expanded)
                    .foregroundStyle(.blue)
                    .opacity(appeared ? 1 : 0)
                    .scaleEffect(appeared ? 1 : 0.9)

                Text("Your device. The right models. Instantly.")
                    .font(AppTheme.Typography.title3)
                    .foregroundStyle(isDark ? .white.opacity(0.7) : .secondary)
                    .multilineTextAlignment(.center)
                    .opacity(appeared ? 1 : 0)
            }

            Spacer()
            Spacer()

            // Get Started
            Button {
                completeOnboarding()
            } label: {
                Text("Get Started")
                    .font(AppTheme.Typography.headline)
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, AppTheme.Spacing.md)
            }
            .buttonStyle(TactileButtonStyle(cornerRadius: AppTheme.CornerRadius.extraLarge))
            .padding(.horizontal, AppTheme.Spacing.xl)
            .opacity(appeared ? 1 : 0)
        }
        .padding(.bottom, AppTheme.Spacing.xl)
        .opacity(appeared ? 1 : 0)
        .onAppear {
            withAnimation(AppTheme.Animation.slow) {
                appeared = true
            }
        }
    }

    private func completeOnboarding() {
        withAnimation(AppTheme.Animation.standard) {
            hasSeenOnboarding = true
        }
    }
}

// MARK: - Preview

#Preview("Onboarding — Dark") {
    OnboardingView()
        .preferredColorScheme(.dark)
}

#Preview("Onboarding — Light") {
    OnboardingView()
        .preferredColorScheme(.light)
}
