//
//  HFModelDetailView.swift
//  LLM Calculator
//
//  Device-aware model detail sheet.
//  Shows the best compatible file at the top, all files in a collapsible section below.
//  Context window is adjustable — updates compatibility badges live.
//
//  Created by m.b.kaufman on 06/04/2026.
//

import SwiftUI

struct HFModelDetailView: View {
    let model: HFModel
    let device: AppleDevice
    @Binding var contextWindow: Int

    @Environment(\.dismiss) private var dismiss
    @State private var fullModel: HFModel?
    @State private var isLoadingDetail = false
    @State private var showAllFiles    = false

    var displayModel: HFModel { fullModel ?? model }

    // AIModel representations of GGUF files (for CalculatorEngine)
    private var aiModels: [AIModel] {
        displayModel.ggufFiles.map { AIModel(from: displayModel, file: $0) }
    }

    private var bestFile: AIModel? {
        CalculatorEngine.findBestFile(from: aiModels, device: device, contextWindow: contextWindow)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: AppTheme.Spacing.lg) {
                    heroSection

                    bestForDeviceCard

                    allFilesSection

                    infoCard
                }
                .padding(.bottom, AppTheme.Spacing.xl)
            }
            .navigationTitle(model.displayName)
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
            .task {
                await fetchFullDetail()
                ReviewManager.recordCompatibilityView()
            }
        }
        #if os(macOS)
        .frame(minWidth: 520, minHeight: 600)
        #endif
    }

    // MARK: - Hero

    private var heroSection: some View {
        VStack(spacing: AppTheme.Spacing.xs) {
            ZStack {
                Circle()
                    .fill(Color.teal.opacity(0.12))
                    .frame(width: 104, height: 104)

                Image(systemName: "brain.head.profile.fill")
                    .font(.system(size: 44))
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(
                        LinearGradient(colors: [.purple, .indigo], startPoint: .topLeading, endPoint: .bottomTrailing)
                    )
            }
            .padding(.top)

            if let author = model.author {
                HStack(spacing: 4) {
                    Image(systemName: "person.circle")
                        .foregroundStyle(.secondary)
                    Text(author)
                        .font(AppTheme.Typography.subheadline)
                        .foregroundStyle(.secondary)
                }
            }

            HStack(spacing: AppTheme.Spacing.md) {
                Label(model.downloadsFormatted, systemImage: "arrow.down.circle")
                    .font(AppTheme.Typography.caption)
                    .foregroundStyle(.secondary)
                Label("\(model.likes)", systemImage: "heart")
                    .font(AppTheme.Typography.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: - Best for Device Card

    @ViewBuilder
    private var bestForDeviceCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: AppTheme.Spacing.md) {
                // Header
                HStack {
                    Label("Best for Your Device", systemImage: "star.fill")
                        .font(AppTheme.Typography.headline)
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(
                            LinearGradient(colors: [.purple, .indigo], startPoint: .leading, endPoint: .trailing)
                        )
                    Spacer()
                    if isLoadingDetail {
                        ProgressView().scaleEffect(0.7)
                    }
                }

                Divider().opacity(0.5)

                if let best = bestFile {
                    let result = CalculatorEngine.calculate(model: best, device: device, contextWindow: contextWindow)
                    bestFileContent(file: best, result: result)
                } else if aiModels.isEmpty && isLoadingDetail {
                    HStack {
                        Spacer()
                        ProgressView("Fetching files…")
                            .font(AppTheme.Typography.caption)
                        Spacer()
                    }
                    .padding(.vertical, AppTheme.Spacing.sm)
                } else {
                    noFitContent
                }

                // Context window picker
                Divider().opacity(0.3)
                contextWindowPicker
            }
        }
        .padding(.horizontal)
    }

    private func bestFileContent(file: AIModel, result: CalculationResult) -> some View {
        let used  = result.modelMemoryGB + result.kvCachePerRequestGB + result.systemOverheadGB
        let total = device.availableForInferenceGB

        return VStack(spacing: AppTheme.Spacing.md) {
            // Quant label + quantization tooltip
            HStack(spacing: 6) {
                Text(file.quantLabel)
                    .font(AppTheme.Typography.title3)
                    .fontWeight(.bold)
                    .foregroundStyle(.primary)
                HelpTooltipButton(term: .quantization)
            }

            // Semicircle RAM gauge
            RAMGaugeView(usedGB: used, totalGB: total, status: result.status)
                .padding(.vertical, AppTheme.Spacing.xs)

            // Three supporting stats: Model | KV-Cache | Free
            HStack(spacing: AppTheme.Spacing.md) {
                statTile("Model",    value: result.modelMemoryFormatted, term: nil)
                statTile("KV-Cache", value: result.kvCacheFormatted,     term: .kvCache)
                statTile("Free",     value: freeAfterFormatted(used: used, total: total),
                                     term: .availableRAM)
            }
            .padding(.horizontal, AppTheme.Spacing.xs)
            .padding(.vertical, AppTheme.Spacing.sm)
            .background(
                Color.primary.opacity(0.04),
                in: RoundedRectangle(cornerRadius: AppTheme.CornerRadius.medium, style: .continuous)
            )

            // Compatibility badge + status tooltip
            HStack(spacing: AppTheme.Spacing.xs) {
                CompatibilityBadge(status: result.status, showLabel: true, size: .regular)
                HelpTooltipButton(term: tooltipTerm(for: result.status))
            }

            // View on Hugging Face
            Link(destination: URL(string: "https://huggingface.co/\(displayModel.id)")!) {
                Label("View on Hugging Face", systemImage: "arrow.up.forward.square")
                    .font(AppTheme.Typography.subheadline)
                    .fontWeight(.medium)
                    .foregroundStyle(.primary)
                    .padding(.vertical, AppTheme.Spacing.sm)
                    .padding(.horizontal, AppTheme.Spacing.md)
                    .frame(maxWidth: .infinity)
                    .deepGlass(cornerRadius: AppTheme.CornerRadius.medium, shadow: AppTheme.Shadow.subtle)
            }
        }
    }

    private func statTile(_ label: String, value: String, term: TechTerm?) -> some View {
        VStack(spacing: 2) {
            HStack(spacing: 3) {
                Text(label)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                if let term {
                    HelpTooltipButton(term: term)
                }
            }
            Text(value)
                .font(AppTheme.Typography.caption)
                .fontWeight(.medium)
        }
        .frame(maxWidth: .infinity)
    }

    private func freeAfterFormatted(used: Double, total: Double) -> String {
        let free = max(0, total - used)
        return free >= 1
            ? String(format: "%.1f GB", free)
            : String(format: "%.0f MB", free * 1024)
    }

    private func tooltipTerm(for status: CompatibilityStatus) -> TechTerm {
        switch status {
        case .optimal:     return .optimal
        case .marginal:    return .marginal
        case .impossible:  return .impossible
        case .unknownSize: return .availableRAM
        }
    }

    private var noFitContent: some View {
        VStack(alignment: .leading, spacing: AppTheme.Spacing.sm) {
            HStack {
                Image(systemName: "xmark.octagon.fill")
                    .foregroundStyle(.red)
                Text("Exceeds device RAM")
                    .font(AppTheme.Typography.subheadline)
                    .fontWeight(.semibold)
                    .foregroundStyle(.red)
            }

            if let smallest = aiModels.min(by: { $0.fileSizeGB < $1.fileSizeGB }), smallest.fileSizeGB > 0 {
                Text("This model requires more RAM than your device has. The smallest version needs \(String(format: "%.1f GB", smallest.fileSizeGB)).")
                    .font(AppTheme.Typography.caption)
                    .foregroundStyle(.secondary)
            } else {
                Text("No compatible quantization found for your device.")
                    .font(AppTheme.Typography.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var contextWindowPicker: some View {
        VStack(alignment: .leading, spacing: AppTheme.Spacing.xs) {
            HStack {
                HStack(spacing: 4) {
                    Text("Context Window")
                        .font(AppTheme.Typography.caption)
                        .foregroundStyle(.secondary)
                    HelpTooltipButton(term: .contextWindow)
                }
                Spacer()
                Text("\(contextWindow / 1024)K tokens")
                    .font(AppTheme.Typography.caption)
                    .fontWeight(.medium)
            }

            Picker("Context", selection: $contextWindow) {
                ForEach(CalculatorEngine.ContextPreset.allCases) { preset in
                    Text(preset.displayName).tag(preset.tokenCount)
                }
            }
            .pickerStyle(.segmented)
        }
    }

    // MARK: - All Files Section

    @ViewBuilder
    private var allFilesSection: some View {
        let files = displayModel.ggufFiles

        GlassCard {
            DisclosureGroup(isExpanded: $showAllFiles) {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(files) { file in
                        let aiModel = AIModel(from: displayModel, file: file)
                        let result  = CalculatorEngine.calculate(
                            model: aiModel, device: device, contextWindow: contextWindow
                        )
                        GGUFFileRow(file: file, compatStatus: result.status)

                        if file.id != files.last?.id {
                            Divider().opacity(0.3).padding(.leading, 44)
                        }
                    }
                }
                .padding(.top, AppTheme.Spacing.xs)
            } label: {
                HStack {
                    Text("All Files (\(files.count))")
                        .font(AppTheme.Typography.headline)
                    Spacer()
                    if isLoadingDetail && files.isEmpty {
                        ProgressView().scaleEffect(0.7)
                    }
                }
            }
        }
        .padding(.horizontal)
    }

    // MARK: - Info Card

    private var infoCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: AppTheme.Spacing.sm) {
                Text("Repository")
                    .font(AppTheme.Typography.headline)
                    .gradientText(
                        LinearGradient(colors: [.teal, .blue], startPoint: .leading, endPoint: .trailing)
                    )

                Divider().opacity(0.5)

                detailRow("Repo ID", model.id)

                if let smallest = model.smallestFileSizeGB,
                   let largest  = model.largestFileSizeGB {
                    if abs(smallest - largest) < 0.01 {
                        detailRow("File Size", formatGB(smallest))
                    } else {
                        detailRow("Size Range", "\(formatGB(smallest)) – \(formatGB(largest))")
                    }
                }

                detailRow("Device", "\(device.displayName) (\(device.unifiedMemoryGB)GB)")
                detailRow("Available RAM", String(format: "%.0f GB", device.availableForInferenceGB))
            }
        }
        .padding(.horizontal)
    }

    // MARK: - Helpers

    private func detailRow(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label)
                .font(AppTheme.Typography.subheadline)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(AppTheme.Typography.subheadline)
                .fontWeight(.medium)
                .lineLimit(1)
                .truncationMode(.middle)
        }
    }

    private func formatGB(_ gb: Double) -> String {
        if gb >= 1.0 { return String(format: "%.1f GB", gb) }
        return String(format: "%.0f MB", gb * 1024)
    }

    private func fetchFullDetail() async {
        guard fullModel == nil else { return }
        isLoadingDetail = true
        fullModel = try? await HFAPIClient.shared.fetchDetail(repoId: model.id)
        isLoadingDetail = false
    }
}

// MARK: - GGUF File Row

private struct GGUFFileRow: View {
    let file: HFGGUFFile
    let compatStatus: CompatibilityStatus

    var body: some View {
        HStack(spacing: AppTheme.Spacing.sm) {
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    CompatibilityDot(status: compatStatus)

                    Text(file.quantLabel)
                        .font(AppTheme.Typography.subheadline)
                        .fontWeight(.semibold)
                        .foregroundStyle(.primary)

                    Text(file.mappedQuantization.displayName)
                        .font(AppTheme.Typography.caption)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(Color.blue.opacity(0.1), in: Capsule())
                        .foregroundStyle(.blue)
                }

                HStack(spacing: AppTheme.Spacing.xs) {
                    if let size = file.sizeFormatted {
                        Label(size, systemImage: "doc.fill")
                            .font(AppTheme.Typography.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Spacer()
        }
        .padding(.vertical, AppTheme.Spacing.xs)
    }
}

// MARK: - Preview

#Preview("Model Detail") {
    HFModelDetailView(
        model: .preview,
        device: AppleDevice.sample,
        contextWindow: .constant(8192)
    )
}
