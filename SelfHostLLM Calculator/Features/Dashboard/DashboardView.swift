//
//  DashboardView.swift
//  LLM Calculator
//
//  Unified single-screen experience.
//  Device header + search bar + merged repo list sorted by compatibility.
//  Tapping any row opens HFModelDetailView as a device-aware detail sheet.
//
//  Created by m.b.kaufman on 19/01/2026.
//

import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

struct DashboardView: View {
    @State private var viewModel     = DashboardViewModel()
    @State private var showAbout     = false

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 0) {
                    deviceHeaderCard
                        .padding(.horizontal)
                        .padding(.top, AppTheme.Spacing.sm)
                        .padding(.bottom, AppTheme.Spacing.md)

                    mainContent
                }
                .frame(maxWidth: 760)
                .frame(maxWidth: .infinity)
            }
            .navigationTitle("LLM Calculator")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.large)
            #endif
            #if os(iOS)
            .searchable(
                text: $viewModel.searchText,
                placement: .navigationBarDrawer(displayMode: .always),
                prompt: "Search GGUF models…"
            )
            #else
            .searchable(text: $viewModel.searchText, prompt: "Search GGUF models…")
            #endif
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button { showAbout = true } label: {
                        Image(systemName: "info.circle")
                            .symbolRenderingMode(.hierarchical)
                            .foregroundStyle(AppTheme.Colors.primaryGradient)
                    }
                }
            }
            .sheet(item: $viewModel.selectedRepoForDetail) { repo in
                HFModelDetailView(
                    model: repo,
                    device: viewModel.currentDevice,
                    contextWindow: $viewModel.contextWindow
                )
            }
            .sheet(isPresented: $showAbout) {
                NavigationStack {
                    #if os(macOS)
                    MacAboutView()
                    #else
                    AboutView()
                    #endif
                }
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { showAbout = false }
                    }
                }
            }
        }
        .task {
            await viewModel.initialize()
        }
    }

    // MARK: - Main Content

    @ViewBuilder
    private var mainContent: some View {
        if viewModel.isLoadingInitial {
            loadingState
        } else if viewModel.loadFailed {
            errorState
        } else if viewModel.isSearching {
            searchingState
        } else {
            repoList
        }
    }

    // MARK: - Repo List

    private var repoList: some View {
        VStack(alignment: .leading, spacing: AppTheme.Spacing.xs) {
            let compatible   = viewModel.compatibleEntries
            let incompatible = viewModel.incompatibleEntries

            if compatible.isEmpty && !viewModel.isShowingSearchResults {
                noCompatibleState
            } else {
                sectionHeader(
                    viewModel.isShowingSearchResults
                        ? "Search Results"
                        : "Models for Your Device"
                )
                .padding(.horizontal)
                .padding(.bottom, AppTheme.Spacing.xs)

                ForEach(compatible) { entry in
                    RepoListRow(entry: entry) {
                        viewModel.openDetail(entry.repo)
                    }
                    .padding(.horizontal)
                    .padding(.vertical, 3)
                }
            }

            if !incompatible.isEmpty {
                incompatibleSection(incompatible)
                    .padding(.top, AppTheme.Spacing.sm)
            }
        }
        .padding(.bottom, AppTheme.Spacing.xl)
        .animation(AppTheme.Animation.standard, value: viewModel.compatibleEntries.map(\.id))
    }

    // MARK: - Incompatible Section

    private func incompatibleSection(_ entries: [DashboardViewModel.RepoListEntry]) -> some View {
        DisclosureGroup {
            VStack(spacing: 6) {
                ForEach(entries) { entry in
                    RepoListRow(entry: entry) {
                        viewModel.openDetail(entry.repo)
                    }
                    .padding(.horizontal)
                }
            }
            .padding(.top, AppTheme.Spacing.xs)
        } label: {
            Label("Models that exceed your device (\(entries.count))", systemImage: "exclamationmark.triangle")
                .font(AppTheme.Typography.subheadline)
                .fontWeight(.medium)
                .foregroundStyle(.secondary)
                .padding(.horizontal)
                .padding(.vertical, AppTheme.Spacing.xs)
        }
    }

    // MARK: - Device Header Card

    private var deviceHeaderCard: some View {
        HStack(spacing: AppTheme.Spacing.md) {
            Image(systemName: viewModel.currentDevice.category.symbolName)
                .font(.title2)
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(AppTheme.Colors.primaryGradient)
                .frame(width: 44)

            VStack(alignment: .leading, spacing: 2) {
                Text(viewModel.currentDevice.shortName)
                    .font(AppTheme.Typography.headline)
                    .lineLimit(1)

                HStack(spacing: 4) {
                    Text("\(viewModel.currentDevice.unifiedMemoryGB) GB Unified Memory")
                        .font(AppTheme.Typography.caption)
                        .foregroundStyle(.secondary)
                    HelpTooltipButton(term: .availableRAM)
                }
            }

            Spacer()
        }
        .padding(AppTheme.Spacing.md)
        .deepGlass(cornerRadius: AppTheme.CornerRadius.large, shadow: AppTheme.Shadow.subtle)
    }

    // MARK: - States

    private var loadingState: some View {
        VStack(spacing: AppTheme.Spacing.lg) {
            Image(systemName: "brain.head.profile.fill")
                .font(.system(size: 56))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(AppTheme.Colors.primaryGradient)

            VStack(spacing: AppTheme.Spacing.xs) {
                Text(loadingPhaseTitle)
                    .font(AppTheme.Typography.headline)
                    .foregroundStyle(.primary)
                    .contentTransition(.opacity)
                    .animation(AppTheme.Animation.standard, value: loadingPhaseTitle)

                Text(loadingPhaseSubtitle)
                    .font(AppTheme.Typography.subheadline)
                    .foregroundStyle(.secondary)
                    .contentTransition(.opacity)
                    .animation(AppTheme.Animation.standard, value: loadingPhaseSubtitle)
            }
            .multilineTextAlignment(.center)

            ProgressView()
                .padding(.top, AppTheme.Spacing.xs)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 80)
        .padding(.horizontal)
    }

    private var loadingPhaseTitle: String {
        switch viewModel.loadingPhase {
        case .fetchingRepos:   return "Finding popular models…"
        case .enrichingSizes:  return "Analyzing compatibility…"
        case .idle:            return "Loading models…"
        }
    }

    private var loadingPhaseSubtitle: String {
        switch viewModel.loadingPhase {
        case .fetchingRepos:   return "Fetching the top GGUF models"
        case .enrichingSizes:  return "Checking what fits on your device"
        case .idle:            return ""
        }
    }

    private var errorState: some View {
        VStack(spacing: AppTheme.Spacing.lg) {
            Image(systemName: "wifi.exclamationmark")
                .font(.system(size: 48))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(.secondary)

            Text("Couldn't Load Models")
                .font(AppTheme.Typography.title2)
                .fontWidth(.expanded)
                .gradientText()

            Text("Check your internet connection and try again.")
                .font(AppTheme.Typography.subheadline)
                .foregroundStyle(.tertiary)
                .multilineTextAlignment(.center)

            Button("Try Again") {
                Task { await viewModel.retryLoad() }
            }
            .buttonStyle(TactileButtonStyle())
            .padding(.top, AppTheme.Spacing.xs)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 80)
        .padding(.horizontal)
    }

    private var noCompatibleState: some View {
        VStack(spacing: AppTheme.Spacing.lg) {
            Image(systemName: "memorychip")
                .font(.system(size: 48))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(.secondary)

            Text("No Compatible Models")
                .font(AppTheme.Typography.title2)
                .fontWidth(.expanded)
                .gradientText()

            Text("These popular models are too large for your device — try searching for smaller models.")
                .font(AppTheme.Typography.subheadline)
                .foregroundStyle(.tertiary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 40)
        .padding(.horizontal)
    }

    private var searchingState: some View {
        VStack(spacing: AppTheme.Spacing.md) {
            ProgressView()
            Text("Searching HuggingFace…")
                .font(AppTheme.Typography.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 80)
    }

    // MARK: - Section Header

    private func sectionHeader(_ title: String) -> some View {
        Text(title)
            .font(AppTheme.Typography.headline)
            .fontWeight(.semibold)
    }
}

// MARK: - Repo List Row

private struct RepoListRow: View {
    let entry: DashboardViewModel.RepoListEntry
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: AppTheme.Spacing.md) {
                // Icon
                Image(systemName: "brain.head.profile.fill")
                    .font(.title2)
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(
                        LinearGradient(
                            colors: [.purple, .indigo],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 44)

                // Text
                VStack(alignment: .leading, spacing: 4) {
                    Text(entry.repo.displayName)
                        .font(AppTheme.Typography.headline)
                        .foregroundStyle(.primary)
                        .lineLimit(1)

                    subtitleText
                        .font(AppTheme.Typography.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer()

                CompatibilityBadge(status: entry.status, showLabel: false, size: .compact)
            }
            .padding(AppTheme.Spacing.md)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .deepGlass(cornerRadius: AppTheme.CornerRadius.large, shadow: AppTheme.Shadow.subtle)
    }

    @ViewBuilder
    private var subtitleText: some View {
        if let file = entry.bestFile, let result = entry.bestResult, entry.status != .unknownSize {
            let author = entry.repo.author.map { "\($0) · " } ?? ""
            Text("\(author)\(file.quantLabel) · \(result.modelMemoryFormatted)")
        } else if let author = entry.repo.author {
            let count = entry.repo.ggufFiles.count
            Text("\(author) · \(count) file\(count == 1 ? "" : "s")")
        } else {
            Text("\(entry.repo.ggufFiles.count) GGUF files")
        }
    }
}

// MARK: - Previews

#Preview("Dashboard") {
    DashboardView()
}

#Preview("Repo Rows") {
    let sample = HFModel.preview
    VStack(spacing: 8) {
        RepoListRow(
            entry: .init(
                repo: sample,
                bestFile: .sample,
                bestResult: .sampleCompatible,
                status: .optimal
            )
        ) {}
        RepoListRow(
            entry: .init(
                repo: sample,
                bestFile: .sample,
                bestResult: .sampleMarginal,
                status: .marginal
            )
        ) {}
        RepoListRow(
            entry: .init(
                repo: sample,
                bestFile: nil,
                bestResult: nil,
                status: .impossible
            )
        ) {}
        RepoListRow(
            entry: .init(
                repo: sample,
                bestFile: nil,
                bestResult: nil,
                status: .unknownSize
            )
        ) {}
    }
    .padding()
}
