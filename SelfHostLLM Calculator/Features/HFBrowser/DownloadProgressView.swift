//
//  DownloadProgressView.swift
//  LLM Calculator
//
//  Reusable download state indicator: idle button, progress ring, completed checkmark.
//
//  Created by m.b.kaufman on 06/04/2026.
//

import SwiftUI

struct DownloadProgressView: View {
    let state: DownloadState
    let onDownload: () -> Void
    let onCancel: () -> Void

    var body: some View {
        switch state {
        case .idle:
            idleButton

        case .downloading(let progress):
            progressRing(progress: progress)

        case .completed:
            completedBadge

        case .failed:
            retryButton
        }
    }

    // MARK: - States

    private var idleButton: some View {
        Button(action: onDownload) {
            Image(systemName: "arrow.down.circle.fill")
                .font(.title2)
                .foregroundStyle(AppTheme.Colors.primaryGradient)
        }
        .buttonStyle(.plain)
    }

    private func progressRing(progress: Double) -> some View {
        ZStack {
            // Track
            Circle()
                .stroke(Color.primary.opacity(0.1), lineWidth: 3)
                .frame(width: 32, height: 32)

            // Fill
            Circle()
                .trim(from: 0, to: progress)
                .stroke(
                    LinearGradient(colors: [.blue, .cyan], startPoint: .topLeading, endPoint: .bottomTrailing),
                    style: StrokeStyle(lineWidth: 3, lineCap: .round)
                )
                .frame(width: 32, height: 32)
                .rotationEffect(.degrees(-90))
                .animation(AppTheme.Animation.quick, value: progress)

            // Percentage
            Text("\(Int(progress * 100))%")
                .font(.system(size: 8, weight: .semibold, design: .rounded))
                .foregroundStyle(.secondary)
        }
        .contentShape(Rectangle())
        .onTapGesture(perform: onCancel)
    }

    private var completedBadge: some View {
        Image(systemName: "checkmark.circle.fill")
            .font(.title2)
            .foregroundStyle(.mint)
            .symbolEffect(.bounce, value: true)
    }

    private var retryButton: some View {
        Button(action: onDownload) {
            Image(systemName: "arrow.counterclockwise.circle.fill")
                .font(.title2)
                .foregroundStyle(AppTheme.Colors.warningGradient)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Preview

#Preview {
    HStack(spacing: 32) {
        DownloadProgressView(state: .idle, onDownload: {}, onCancel: {})
        DownloadProgressView(state: .downloading(progress: 0.6), onDownload: {}, onCancel: {})
        DownloadProgressView(state: .completed(localURL: URL(fileURLWithPath: "")), onDownload: {}, onCancel: {})
        DownloadProgressView(state: .failed("error"), onDownload: {}, onCancel: {})
    }
    .padding()
}
