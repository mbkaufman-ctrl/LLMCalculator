//
//  MemoryGaugeView.swift
//  LLM Calculator
//
//  Apple Design Architect — Memory visualization with gradient segments
//  Shimmer overlay, rounded caps, spring transitions, layered shadows
//
//  Created by m.b.kaufman on 19/01/2026.
//

import SwiftUI

/// Segmented bar showing memory breakdown
struct MemoryGaugeView: View {
    let result: CalculationResult
    let totalMemoryGB: Double

    @State private var animateProgress = false

    private let segmentSpacing: CGFloat = 2
    
    /// Number of visible segments based on current result state
    private var visibleSegmentCount: Int {
        var count = 2 // System + Model always visible
        if result.status.canRun && result.kvCachePerRequestGB > 0 {
            count += 1
        }
        if result.availableAfterModelGB > result.kvCachePerRequestGB {
            count += 1
        }
        return count
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: AppTheme.Spacing.sm) {
            HStack {
                Label("Memory Usage", systemImage: "memorychip.fill")
                    .font(AppTheme.Typography.headline)
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(AppTheme.Colors.primaryGradient)
                
                Spacer()
                
                Text(String(format: "%.0f GB Total", totalMemoryGB))
                    .font(AppTheme.Typography.subheadline)
                    .foregroundStyle(.secondary)
            }
            
            GeometryReader { geometry in
                let width = geometry.size.width
                let segments = visibleSegmentCount
                
                ZStack {
                    // Background track
                    RoundedRectangle(cornerRadius: AppTheme.CornerRadius.small, style: .continuous)
                        .fill(Color.primary.opacity(0.06))
                        .frame(maxWidth: .infinity)
                        .frame(height: 36)
                    
                    // Segments
                    HStack(spacing: segmentSpacing) {
                        GaugeSegment(
                            gradient: LinearGradient(colors: [.gray.opacity(0.4), .gray.opacity(0.25)], startPoint: .top, endPoint: .bottom),
                            width: segmentWidth(for: result.systemOverheadGB, in: width, segmentCount: segments),
                            label: "System"
                        )
                        
                        GaugeSegment(
                            gradient: LinearGradient(colors: [.blue, .cyan], startPoint: .top, endPoint: .bottom),
                            width: segmentWidth(for: result.modelMemoryGB, in: width, segmentCount: segments),
                            label: "Model"
                        )
                        
                        if result.status.canRun && result.kvCachePerRequestGB > 0 {
                            GaugeSegment(
                                gradient: LinearGradient(colors: [.purple, .pink], startPoint: .top, endPoint: .bottom),
                                width: segmentWidth(for: result.kvCachePerRequestGB, in: width, segmentCount: segments),
                                label: "Context"
                            )
                        }
                        
                        if result.availableAfterModelGB > result.kvCachePerRequestGB {
                            GaugeSegment(
                                gradient: LinearGradient(colors: [.mint.opacity(0.4), .green.opacity(0.25)], startPoint: .top, endPoint: .bottom),
                                width: segmentWidth(for: result.availableAfterModelGB - result.kvCachePerRequestGB, in: width, segmentCount: segments),
                                label: "Free"
                            )
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .clipShape(RoundedRectangle(cornerRadius: AppTheme.CornerRadius.small, style: .continuous))
                    .scaleEffect(x: animateProgress ? 1 : 0, anchor: .leading)
                }
                .frame(maxWidth: .infinity)
                .frame(height: 36)
            }
            .frame(height: 36)
            
            // Legend — responsive: single row when it fits, 2x2 grid on narrow windows
            legendView
                .font(AppTheme.Typography.caption)
        }
        .onAppear {
            withAnimation(AppTheme.Animation.standard.delay(0.15)) {
                animateProgress = true
            }
        }
        .onChange(of: result.modelMemoryGB) {
            animateProgress = false
            withAnimation(AppTheme.Animation.standard.delay(0.05)) {
                animateProgress = true
            }
        }
    }
    
    // MARK: - Legend
    
    @ViewBuilder
    private var legendView: some View {
        let items = legendItems
        
        ViewThatFits(in: .horizontal) {
            // Preferred: all items in one row
            HStack(spacing: AppTheme.Spacing.md) {
                ForEach(items, id: \.label) { item in
                    GaugeLegendItem(gradient: item.gradient, label: item.label, value: item.value)
                }
            }
            
            // Compact fallback: 2-column grid
            LazyVGrid(columns: [GridItem(.flexible(), alignment: .leading), GridItem(.flexible(), alignment: .leading)], spacing: 4) {
                ForEach(items, id: \.label) { item in
                    GaugeLegendItem(gradient: item.gradient, label: item.label, value: item.value)
                }
            }
        }
    }
    
    private struct LegendData: Identifiable {
        let gradient: LinearGradient
        let label: String
        let value: Double
        var id: String { label }
    }
    
    private var legendItems: [LegendData] {
        var items: [LegendData] = [
            LegendData(
                gradient: LinearGradient(colors: [.gray.opacity(0.4), .gray.opacity(0.25)], startPoint: .leading, endPoint: .trailing),
                label: "System",
                value: result.systemOverheadGB
            ),
            LegendData(
                gradient: LinearGradient(colors: [.blue, .cyan], startPoint: .leading, endPoint: .trailing),
                label: "Model",
                value: result.modelMemoryGB
            )
        ]
        if result.status.canRun {
            items.append(LegendData(
                gradient: LinearGradient(colors: [.purple, .pink], startPoint: .leading, endPoint: .trailing),
                label: "Context",
                value: result.kvCachePerRequestGB
            ))
        }
        if result.availableAfterModelGB > 0 {
            items.append(LegendData(
                gradient: LinearGradient(colors: [.mint.opacity(0.5), .green.opacity(0.3)], startPoint: .leading, endPoint: .trailing),
                label: "Available",
                value: result.availableAfterModelGB
            ))
        }
        return items
    }
    
    // MARK: - Width Calculation
    
    private func segmentWidth(for value: Double, in totalWidth: CGFloat, segmentCount: Int) -> CGFloat {
        let totalSpacing = CGFloat(max(0, segmentCount - 1)) * segmentSpacing
        let availableWidth = totalWidth - totalSpacing
        let ratio = value / totalMemoryGB
        return max(4, availableWidth * CGFloat(ratio))
    }
}

// MARK: - Gauge Segment

private struct GaugeSegment: View {
    let gradient: LinearGradient
    let width: CGFloat
    let label: String
    
    var body: some View {
        Rectangle()
            .fill(gradient)
            .frame(width: width)
            .overlay {
                if width > 44 {
                    Text(label)
                        .font(.caption2)
                        .fontWeight(.semibold)
                        .foregroundStyle(.white)
                        .shadow(color: .black.opacity(0.3), radius: 2)
                }
            }
    }
}

// MARK: - Gauge Legend Item

private struct GaugeLegendItem: View {
    let gradient: LinearGradient
    let label: String
    let value: Double
    
    var body: some View {
        HStack(spacing: 4) {
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(gradient)
                .frame(width: 10, height: 10)
            
            Text("\(label): \(formatGB(value))")
                .foregroundStyle(.secondary)
                .lineLimit(1)
        }
    }
    
    private func formatGB(_ value: Double) -> String {
        if value >= 1 {
            return String(format: "%.1fGB", value)
        } else {
            return String(format: "%.0fMB", value * 1024)
        }
    }
}

// MARK: - Preview

#Preview("Memory Gauge - Compatible") {
    MemoryGaugeView(
        result: .sampleCompatible,
        totalMemoryGB: 64
    )
    .padding()
}

#Preview("Memory Gauge - Marginal") {
    MemoryGaugeView(
        result: .sampleMarginal,
        totalMemoryGB: 64
    )
    .padding()
}

#Preview("Memory Gauge - Too Large") {
    MemoryGaugeView(
        result: .sampleTooLarge,
        totalMemoryGB: 64
    )
    .padding()
}
