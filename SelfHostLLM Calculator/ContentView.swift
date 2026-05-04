//
//  ContentView.swift
//  LLM Calculator
//
//  Apple Design Architect — Root view with fluid cross-dissolve transition
//
//  Created by m.b.kaufman on 19/01/2026.
//

import SwiftUI

struct ContentView: View {
    @AppStorage("hasSeenOnboarding") private var hasSeenOnboarding = false

    var body: some View {
        ZStack {
            if hasSeenOnboarding {
                DashboardView()
                    .transition(
                        .asymmetric(
                            insertion: .opacity.combined(with: .scale(scale: 1.02)).animation(AppTheme.Animation.standard),
                            removal: .opacity.animation(AppTheme.Animation.quick)
                        )
                    )
            } else {
                OnboardingView()
                    .transition(
                        .asymmetric(
                            insertion: .opacity.animation(AppTheme.Animation.standard),
                            removal: .opacity.combined(with: .scale(scale: 0.95)).animation(AppTheme.Animation.standard)
                        )
                    )
            }
        }
        .animation(AppTheme.Animation.standard, value: hasSeenOnboarding)
    }
}

#Preview("Dashboard") {
    ContentView()
}

#Preview("Onboarding") {
    ContentView()
        .onAppear {
            UserDefaults.standard.set(false, forKey: "hasSeenOnboarding")
        }
}
