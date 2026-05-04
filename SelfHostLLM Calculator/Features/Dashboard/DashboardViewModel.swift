//
//  DashboardViewModel.swift
//  LLM Calculator
//
//  State management for the unified single-screen experience.
//  Owns device detection, search, merged repo list with compatibility, and detail sheet state.
//
//  Created by m.b.kaufman on 19/01/2026.
//

import Foundation
import SwiftUI

@MainActor
@Observable
final class DashboardViewModel {

    // MARK: - Load State

    var isLoadingInitial = false

    var loadFailed: Bool { modelRepository.loadFailed }
    var loadingPhase: ModelRepository.LoadingPhase { modelRepository.loadingPhase }

    // MARK: - Search

    var searchText: String = "" {
        didSet {
            if searchText != oldValue { scheduleSearch() }
        }
    }
    var searchResults: [HFModel] = []
    var isSearching = false
    var searchError: String?
    private var searchTask: Task<Void, Never>?

    // MARK: - Detail Sheet

    var selectedRepoForDetail: HFModel?

    // MARK: - Context Window (used by detail view; main list always uses 8K)

    var contextWindow: Int = 8192

    // MARK: - Dependencies

    private let hardwareDetector = HardwareDetector.shared
    private let modelRepository  = ModelRepository.shared

    // MARK: - Computed: Device

    var currentDevice: AppleDevice {
        hardwareDetector.detectedDevice ?? AppleDevice.sample
    }

    // MARK: - Computed: Repo List

    var isShowingSearchResults: Bool { !searchText.isEmpty }

    /// The repos to display — search results when searching, top popular otherwise.
    private var sourceRepos: [HFModel] {
        isShowingSearchResults ? searchResults : modelRepository.topPopularRepos
    }

    // MARK: - RepoListEntry

    /// A repo paired with its best compatible file + status for the current device.
    struct RepoListEntry: Identifiable {
        let repo: HFModel
        let bestFile: AIModel?
        let bestResult: CalculationResult?
        let status: CompatibilityStatus
        var id: String { repo.id }
    }

    private func makeEntries(from repos: [HFModel]) -> [RepoListEntry] {
        repos.map { repo -> RepoListEntry in
            let files = repo.ggufFiles.map { AIModel(from: repo, file: $0) }
            let best  = CalculatorEngine.findBestFile(
                from: files, device: currentDevice, contextWindow: Self.mainListContext
            )
            let result = best.map {
                CalculatorEngine.calculate(model: $0, device: currentDevice, contextWindow: Self.mainListContext)
            }

            // Derive overall status: best-file status, or .unknownSize if all unknown, .impossible if all impossible
            let status: CompatibilityStatus
            if let r = result {
                status = r.status
            } else if files.isEmpty {
                status = .impossible
            } else {
                // Check if all files have unknown size or all are impossible
                let statuses = files.map {
                    CalculatorEngine.calculate(model: $0, device: currentDevice, contextWindow: Self.mainListContext).status
                }
                if statuses.allSatisfy({ $0 == .unknownSize }) {
                    status = .unknownSize
                } else {
                    status = .impossible
                }
            }

            return RepoListEntry(repo: repo, bestFile: best, bestResult: result, status: status)
        }
    }

    /// Repos that fit the device (optimal/marginal/unknownSize), sorted best-first.
    var compatibleEntries: [RepoListEntry] {
        let all = makeEntries(from: sourceRepos)
        return all
            .filter { $0.status != .impossible }
            .sorted { lhs, rhs in
                // unknownSize sinks to the bottom; otherwise sort by best file size desc
                let lSize = lhs.bestFile?.fileSizeGB ?? -1
                let rSize = rhs.bestFile?.fileSizeGB ?? -1
                if lhs.status == .unknownSize && rhs.status != .unknownSize { return false }
                if lhs.status != .unknownSize && rhs.status == .unknownSize { return true }
                return lSize > rSize
            }
    }

    /// Repos that don't fit the device at all.
    var incompatibleEntries: [RepoListEntry] {
        makeEntries(from: sourceRepos).filter { $0.status == .impossible }
    }

    private static let mainListContext = 8192

    // MARK: - Initialization

    func initialize() async {
        isLoadingInitial = true
        await hardwareDetector.detect()
        await modelRepository.loadModels()
        isLoadingInitial = false
    }

    func retryLoad() async {
        isLoadingInitial = true
        await modelRepository.retryLoad()
        isLoadingInitial = false
    }

    // MARK: - Detail Actions

    func openDetail(_ repo: HFModel) {
        selectedRepoForDetail = repo
    }

    // MARK: - Context Window

    func setContextWindow(_ tokens: Int) {
        contextWindow = tokens
    }

    // MARK: - Search

    private func scheduleSearch() {
        searchTask?.cancel()
        let query = searchText
        guard !query.isEmpty else {
            searchResults = []
            isSearching   = false
            searchError   = nil
            return
        }
        searchTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(300))
            guard !Task.isCancelled else { return }
            await self?.performSearch(query)
        }
    }

    private func performSearch(_ query: String) async {
        guard !query.isEmpty else { return }
        isSearching = true
        searchError = nil
        do {
            let results = try await HFAPIClient.shared.search(query: query, limit: 30)
            if searchText == query {
                searchResults = results
            }
        } catch {
            if searchText == query {
                searchError = "Search failed. Check your connection."
            }
        }
        if searchText == query { isSearching = false }
    }
}
