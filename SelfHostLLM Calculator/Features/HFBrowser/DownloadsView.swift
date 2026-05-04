//
//  DownloadsView.swift
//  LLM Calculator
//
//  Downloads management sheet — shows active downloads and completed models.
//  Accessible from the Browse tab toolbar.
//
//  Created by m.b.kaufman on 06/04/2026.
//

import SwiftUI

struct DownloadsView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var downloadManager = DownloadManager.shared

    var body: some View {
        NavigationStack {
            Group {
                if downloadManager.downloadedModels.isEmpty && activeDownloads.isEmpty {
                    emptyState
                } else {
                    list
                }
            }
            .navigationTitle("Downloads")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.large)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        #if os(macOS)
        .frame(minWidth: 420, minHeight: 480)
        #endif
    }

    // MARK: - Active Downloads

    private var activeDownloads: [(key: String, progress: Double)] {
        downloadManager.states.compactMap { key, state in
            if case .downloading(let p) = state { return (key, p) }
            return nil
        }
    }

    // MARK: - List

    private var list: some View {
        List {
            // Active downloads section
            if !activeDownloads.isEmpty {
                Section("Active") {
                    ForEach(activeDownloads, id: \.key) { item in
                        activeRow(key: item.key, progress: item.progress)
                    }
                }
            }

            // Completed downloads section
            if !downloadManager.downloadedModels.isEmpty {
                Section {
                    ForEach(downloadManager.downloadedModels) { model in
                        completedRow(model: model)
                    }
                } header: {
                    HStack {
                        Text("Downloaded")
                        Spacer()
                        Text(String(format: "%.1f GB total", downloadManager.totalStorageUsedGB))
                            .font(AppTheme.Typography.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        #if os(macOS)
        .listStyle(.inset)
        #else
        .listStyle(.insetGrouped)
        #endif
    }

    // MARK: - Row Views

    private func activeRow(key: String, progress: Double) -> some View {
        HStack(spacing: AppTheme.Spacing.sm) {
            Image(systemName: "arrow.down.circle")
                .foregroundStyle(AppTheme.Colors.primaryGradient)
                .font(.title3)

            VStack(alignment: .leading, spacing: 4) {
                // Extract filename from key "repoId/filename"
                let filename = key.components(separatedBy: "/").last ?? key
                Text(filename)
                    .font(AppTheme.Typography.subheadline)
                    .lineLimit(1)

                ProgressView(value: progress)
                    .tint(.blue)
            }

            Text("\(Int(progress * 100))%")
                .font(AppTheme.Typography.caption)
                .foregroundStyle(.secondary)
                .monospacedDigit()
        }
        .padding(.vertical, AppTheme.Spacing.xxs)
    }

    private func completedRow(model: DownloadedModel) -> some View {
        HStack(spacing: AppTheme.Spacing.sm) {
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(.mint)
                .font(.title3)

            VStack(alignment: .leading, spacing: 3) {
                Text(model.displayName)
                    .font(AppTheme.Typography.subheadline)
                    .lineLimit(1)

                HStack(spacing: AppTheme.Spacing.xs) {
                    Text(model.quantLabel)
                        .font(AppTheme.Typography.caption)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 1)
                        .background(Color.blue.opacity(0.1), in: Capsule())
                        .foregroundStyle(.blue)

                    Text(String(format: "%.1f GB", model.fileSizeGB))
                        .font(AppTheme.Typography.caption)
                        .foregroundStyle(.secondary)

                    Text(model.downloadDate.formatted(.relative(presentation: .named)))
                        .font(AppTheme.Typography.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            Button(role: .destructive) {
                downloadManager.delete(model)
            } label: {
                Label("Delete", systemImage: "trash")
            }
        }
    }

    // MARK: - Empty State

    private var emptyState: some View {
        VStack(spacing: AppTheme.Spacing.md) {
            Image(systemName: "arrow.down.circle.dotted")
                .font(.system(size: 56))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(
                    LinearGradient(colors: [.teal, .blue], startPoint: .topLeading, endPoint: .bottomTrailing)
                )

            Text("No Downloads Yet")
                .font(AppTheme.Typography.title3)
                .fontWeight(.semibold)

            Text("Browse models and tap the download button to save GGUF files to your device.")
                .font(AppTheme.Typography.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, AppTheme.Spacing.xl)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - Preview

#Preview {
    DownloadsView()
}
