//
//  RAMGaugeView.swift
//  LLM Calculator
//
//  Semicircle RAM usage gauge for the model detail view.
//  Arc spans 180°–360° (left to right, flat bottom).
//  Fill fraction = usedGB / totalGB; overflow shows full red arc.
//  Animates via SemicircleArc.animatableData on context window changes.
//
//  Created by m.b.kaufman on 10/04/2026.
//

import SwiftUI

// MARK: - RAM Gauge View

struct RAMGaugeView: View {
    let usedGB: Double               // modelMemoryGB + kvCachePerRequestGB
    let totalGB: Double              // device.availableForInferenceGB
    let status: CompatibilityStatus  // drives fill color

    private var fraction: Double    { totalGB > 0 ? usedGB / totalGB : 0 }
    private var clamped: Double     { min(1.0, max(0.0, fraction)) }
    private var isOverflow: Bool    { fraction > 1.0 }
    private var percentText: String { "\(Int(round(fraction * 100)))%" }
    private var fillColor: Color    { isOverflow ? .red : status.color }

    var body: some View {
        ZStack {
            // Background track — full semicircle
            SemicircleArc(progress: 1.0)
                .stroke(
                    Color.primary.opacity(0.10),
                    style: StrokeStyle(lineWidth: 18, lineCap: .round)
                )

            // Filled arc
            SemicircleArc(progress: isOverflow ? 1.0 : clamped)
                .stroke(
                    fillColor,
                    style: StrokeStyle(lineWidth: 18, lineCap: .round)
                )
                .animation(AppTheme.Animation.standard, value: clamped)

            // Center label
            VStack(spacing: 2) {
                Text(percentText)
                    .font(.system(size: 44, weight: .bold, design: .rounded))
                    .foregroundStyle(fillColor)
                    .contentTransition(.numericText())
                    .animation(AppTheme.Animation.standard, value: percentText)

                Text(isOverflow ? "Over device RAM" : "of available RAM")
                    .font(AppTheme.Typography.caption)
                    .foregroundStyle(.secondary)
            }
            .offset(y: 12)
        }
        .aspectRatio(2.0, contentMode: .fit)
        .frame(maxWidth: 260)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("RAM usage")
        .accessibilityValue("\(percentText), \(isOverflow ? "exceeds" : "of") available RAM")
    }
}

// MARK: - Semicircle Arc Shape

/// Draws a partial arc from 180° (left) clockwise to 180° + 180°×progress (right).
/// progress = 0 → empty; progress = 1 → full flat-bottom semicircle.
private struct SemicircleArc: Shape {
    var progress: Double

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let strokeInset: CGFloat = 10
        let radius = min(rect.width / 2, rect.height) - strokeInset
        let center = CGPoint(x: rect.midX, y: rect.maxY - strokeInset)
        let sweep = 180.0 * progress
        var path = Path()
        path.addArc(
            center: center,
            radius: radius,
            startAngle: .degrees(180),
            endAngle: .degrees(180 + sweep),
            clockwise: false
        )
        return path
    }
}

// MARK: - Previews

#Preview("Gauge States") {
    VStack(spacing: 32) {
        VStack(spacing: 4) {
            RAMGaugeView(usedGB: 22, totalGB: 51.2, status: .optimal)
            Text("Optimal ~43%").font(.caption).foregroundStyle(.secondary)
        }
        VStack(spacing: 4) {
            RAMGaugeView(usedGB: 44, totalGB: 51.2, status: .marginal)
            Text("Marginal ~86%").font(.caption).foregroundStyle(.secondary)
        }
        VStack(spacing: 4) {
            RAMGaugeView(usedGB: 175, totalGB: 51.2, status: .impossible)
            Text("Overflow ~342%").font(.caption).foregroundStyle(.secondary)
        }
    }
    .padding()
}
