//
//  MeshGradientBackground.swift
//  LLM Calculator
//
//  Stub — animated MeshGradient removed for performance.
//  Struct names kept so all call sites compile without changes.
//
//  Created by m.b.kaufman on 17/02/2026.
//

import SwiftUI

/// No-op background — renders clear so the system background shows through.
struct MeshGradientBackground: View {
    var intensity: CGFloat = 1.0
    var body: some View { Color.clear.ignoresSafeArea() }
}

struct MeshGradientBackgroundLight: View {
    var intensity: CGFloat = 1.0
    var body: some View { Color.clear.ignoresSafeArea() }
}

struct AdaptiveMeshBackground: View {
    var intensity: CGFloat = 1.0
    var body: some View { Color.clear.ignoresSafeArea() }
}
