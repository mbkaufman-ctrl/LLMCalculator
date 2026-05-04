//
//  ModelRepository.swift
//  LLM Calculator
//
//  Data access layer — HuggingFace as the single source of truth.
//
//  Loading pipeline:
//    1. Instant: cached HFModel JSON from Documents         → populate UI immediately
//    2. Background: fetch top-20 popular GGUF repos from HF API
//    3. Save to cache
//    4. Merge downloaded models (always available offline)
//
//  Created by m.b.kaufman on 19/01/2026.
//

import Foundation
import Combine
import os.log

@MainActor
final class ModelRepository: ObservableObject {

    enum LoadingPhase { case idle, fetchingRepos, enrichingSizes }

    // MARK: - Published Properties

    /// All GGUF file variants (one AIModel per file), including downloaded models.
    @Published private(set) var models: [AIModel] = []

    /// Top-20 most-downloaded GGUF repos from HuggingFace, enriched with real file sizes.
    @Published private(set) var topPopularRepos: [HFModel] = []

    @Published private(set) var isLoading = false
    @Published private(set) var loadFailed = false
    @Published private(set) var loadingPhase: LoadingPhase = .idle
    @Published private(set) var lastUpdated: Date?
    @Published private(set) var downloadedModels: [DownloadedModel] = []

    // MARK: - Singleton

    static let shared = ModelRepository()
    private init() {}

    // MARK: - Dependencies

    private let apiClient = HFAPIClient.shared
    private let logger = Logger(subsystem: "com.mbk.llm-calculator", category: "ModelRepository")

    // MARK: - Cache

    private static let hfCacheFilename = "SelfHostLLM/hf_repos_cache.json"

    private var hfCacheURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent(Self.hfCacheFilename)
    }

    // MARK: - Public Methods

    /// Load models using offline-first strategy.
    func loadModels() async {
        isLoading = true

        // Step 1: Serve from local cache immediately (offline-first)
        let hasCachedData: Bool
        if let cached = loadCachedRepos(), !cached.isEmpty {
            applyRepos(cached)
            logger.info("Populated from cache: \(cached.count) repos")
            hasCachedData = true
        } else {
            hasCachedData = false
        }

        // Step 2: Merge any already-downloaded models
        await refreshDownloadedModels()

        if hasCachedData {
            // Cache is available — show it now, refresh silently in background
            lastUpdated = Date()
            isLoading = false
            Task.detached(priority: .utility) { [weak self] in
                await self?.backgroundRefresh()
            }
        } else {
            // No cache (first launch) — await refresh so UI stays in loading state
            let success = await backgroundRefresh()
            loadFailed = !success
            lastUpdated = Date()
            isLoading = false
        }
    }

    /// Retry after a failed initial load.
    func retryLoad() async {
        isLoading = true
        loadFailed = false
        let success = await backgroundRefresh()
        loadFailed = !success
        lastUpdated = Date()
        isLoading = false
    }

    /// All GGUF files belonging to a specific HF repo.
    func modelsForRepo(_ repoId: String) -> [AIModel] {
        models.filter { $0.hfRepoId == repoId && !$0.isDownloaded }
    }

    /// Models grouped by the repo name (for display grouping).
    var modelsByFamily: [String: [AIModel]] {
        Dictionary(grouping: models, by: \.family)
    }

    /// Search models by name, repo ID, or quant label.
    func search(_ query: String) -> [AIModel] {
        guard !query.isEmpty else { return models }
        let q = query.lowercased()
        return models.filter { m in
            m.name.lowercased().contains(q) ||
            m.hfRepoId.lowercased().contains(q) ||
            m.quantLabel.lowercased().contains(q) ||
            (m.description?.lowercased().contains(q) ?? false)
        }
    }

    /// GGUF files compatible (not impossible) with a device.
    func compatibleModels(for device: AppleDevice, contextWindow: Int = 8192) -> [AIModel] {
        CalculatorEngine.compatibleModels(from: models, device: device, contextWindow: contextWindow)
    }

    /// Reload downloaded models registry and merge into models list.
    /// Called by DownloadManager after a download completes or a model is deleted.
    func refreshDownloadedModels() async {
        let dm = DownloadManager.shared
        downloadedModels = dm.downloadedModels

        var current = models.filter { !$0.isDownloaded }
        let downloadedAsAIModels = downloadedModels.map { $0.toAIModel() }
        current += downloadedAsAIModels

        models = current
        logger.info("Merged \(downloadedAsAIModels.count) downloaded model(s)")
    }

    // MARK: - Private

    /// Returns `true` if repos were fetched and applied successfully.
    @discardableResult
    private func backgroundRefresh() async -> Bool {
        // Phase 1: Fetch the top-20 repo list (fast, no sizes)
        loadingPhase = .fetchingRepos
        let popular: [HFModel]
        do {
            popular = try await apiClient.fetchTopGGUF(limit: 20)
        } catch {
            logger.error("HF fetch failed: \(error.localizedDescription) [\(String(describing: error))]")
            loadingPhase = .idle
            return false
        }

        guard !popular.isEmpty else {
            logger.warning("HF fetch returned 0 GGUF repos")
            loadingPhase = .idle
            return false
        }

        // Phase 2: Enrich with real file sizes via parallel /tree/main calls
        loadingPhase = .enrichingSizes
        let enrichedMap: [String: HFModel] = await {
            let results = await apiClient.fetchDetails(repoIds: popular.map(\.id))
            var map: [String: HFModel] = [:]
            for model in results { map[model.id] = model }
            return map
        }()

        // Merge: prefer enriched (has sizes), fall back to original if fetch failed for that repo
        let enriched = popular.map { repo in enrichedMap[repo.id] ?? repo }

        logger.info("Enriched \(enrichedMap.count)/\(popular.count) repos with file sizes")

        saveReposToCache(enriched)
        applyRepos(enriched)
        lastUpdated = Date()
        loadingPhase = .idle

        Task { await refreshDownloadedModels() }
        return true
    }

    /// Publish the repo list and flatten to [AIModel].
    private func applyRepos(_ repos: [HFModel]) {
        topPopularRepos = repos

        let fileModels = repos.flatMap { repo in
            repo.ggufFiles.map { file in AIModel(from: repo, file: file) }
        }

        let downloaded = models.filter { $0.isDownloaded }
        models = fileModels + downloaded
    }

    // MARK: - HF Repo Cache (Documents)

    private func loadCachedRepos() -> [HFModel]? {
        guard let data = try? Data(contentsOf: hfCacheURL) else { return nil }
        return try? jsonDecoder().decode([HFModel].self, from: data)
    }

    private func saveReposToCache(_ repos: [HFModel]) {
        do {
            let dir = hfCacheURL.deletingLastPathComponent()
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            let data = try JSONEncoder().encode(repos)
            try data.write(to: hfCacheURL, options: .atomic)
        } catch {
            logger.warning("Failed to cache repos: \(error.localizedDescription)")
        }
    }

    private func jsonDecoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let string    = try container.decode(String.self)
            let iso = ISO8601DateFormatter()
            iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            if let date = iso.date(from: string) { return date }
            iso.formatOptions = [.withInternetDateTime]
            if let date = iso.date(from: string) { return date }
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Cannot decode date: \(string)")
        }
        return decoder
    }
}
