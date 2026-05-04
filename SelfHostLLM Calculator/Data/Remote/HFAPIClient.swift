//
//  HFAPIClient.swift
//  LLM Calculator
//
//  Hugging Face API client for searching and fetching GGUF model metadata.
//  Actor-isolated for thread-safe use. Follows the ModelUpdater pattern.
//
//  Endpoints:
//    Search:  GET https://huggingface.co/api/models?search={q}&filter=gguf&sort=downloads&direction=-1&limit=20
//    Detail:  GET https://huggingface.co/api/models/{repo_id}  (for file sizes)
//
//  Created by m.b.kaufman on 06/04/2026.
//

import Foundation
import os.log

actor HFAPIClient {

    // MARK: - Configuration

    static let shared = HFAPIClient()
    private init() {}

    private static let baseURL = "https://huggingface.co/api/models"
    static let timeoutSeconds: TimeInterval = 10

    private let logger = Logger(subsystem: "com.mbk.llm-calculator", category: "HFAPIClient")

    // MARK: - Search

    /// Search Hugging Face for GGUF models matching `query`.
    /// Returns repos sorted by downloads (most popular first).
    /// Results are filtered to repos that contain at least one GGUF file.
    func search(query: String, limit: Int = 20) async throws -> [HFModel] {
        var components = URLComponents(string: Self.baseURL)!
        components.queryItems = [
            URLQueryItem(name: "search", value: query),
            URLQueryItem(name: "filter", value: "gguf"),
            URLQueryItem(name: "sort", value: "downloads"),
            URLQueryItem(name: "direction", value: "-1"),
            URLQueryItem(name: "limit", value: "\(limit)"),
            URLQueryItem(name: "full", value: "true"),   // includes siblings
        ]

        guard let url = components.url else {
            throw HFAPIError.invalidURL
        }

        let data = try await fetch(url: url)
        let models = try decode([HFModel].self, from: data)

        // Filter to repos that have at least one GGUF file
        return models.filter { $0.hasGGUFFiles }
    }

    /// Fetch the top-N most-downloaded GGUF repos without a search query.
    /// File sizes from the list endpoint may be null — detail view calls fetchDetail(repoId:) to get real sizes.
    func fetchTopGGUF(limit: Int = 20) async throws -> [HFModel] {
        var components = URLComponents(string: Self.baseURL)!
        components.queryItems = [
            URLQueryItem(name: "filter",    value: "gguf"),
            URLQueryItem(name: "sort",      value: "downloads"),
            URLQueryItem(name: "direction", value: "-1"),
            URLQueryItem(name: "limit",     value: "\(limit)"),
            URLQueryItem(name: "full",      value: "true"),
        ]
        guard let url = components.url else { throw HFAPIError.invalidURL }
        let data   = try await fetch(url: url)
        let models = try decode([HFModel].self, from: data)
        return models.filter { $0.hasGGUFFiles }
    }

    /// Fetch full model detail including file sizes for all siblings.
    /// Makes a second call to the tree endpoint (which always returns real sizes) and merges.
    func fetchDetail(repoId: String) async throws -> HFModel {
        let encoded = repoId.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? repoId
        guard let modelURL = URL(string: "\(Self.baseURL)/\(encoded)"),
              let treeURL  = URL(string: "https://huggingface.co/api/models/\(encoded)/tree/main") else {
            throw HFAPIError.invalidURL
        }

        // Fetch model metadata and file tree in parallel
        async let modelData = fetch(url: modelURL)
        async let treeData  = fetchTreeRaw(url: treeURL)

        let model = try decode(HFModel.self, from: try await modelData)
        let treeSizes = (try? await treeData).flatMap { parseTreeSizes($0) } ?? [:]

        guard !treeSizes.isEmpty else { return model }

        // Merge real sizes from tree into siblings
        let updatedSiblings = model.siblings.map { sibling -> HFSibling in
            if let treeSize = treeSizes[sibling.rfilename], treeSize > 0 {
                return HFSibling(rfilename: sibling.rfilename, size: treeSize)
            }
            return sibling
        }
        return HFModel(
            id: model.id,
            author: model.author,
            lastModified: model.lastModified,
            downloads: model.downloads,
            likes: model.likes,
            tags: model.tags,
            siblings: updatedSiblings
        )
    }

    // MARK: - Batch Detail Fetch

    /// Fetch full model details for multiple repos in parallel.
    /// Skips repos that fail (partial results are fine).
    func fetchDetails(repoIds: [String]) async -> [HFModel] {
        await withTaskGroup(of: HFModel?.self) { group in
            for repoId in repoIds {
                group.addTask {
                    try? await self.fetchDetail(repoId: repoId)
                }
            }
            var results: [HFModel] = []
            for await model in group {
                if let model { results.append(model) }
            }
            return results
        }
    }

    // MARK: - Raw Data Fetch

    /// Returns the raw response `Data` for caching purposes.
    func searchRawData(query: String, limit: Int = 20) async throws -> Data {
        var components = URLComponents(string: Self.baseURL)!
        components.queryItems = [
            URLQueryItem(name: "search", value: query),
            URLQueryItem(name: "filter", value: "gguf"),
            URLQueryItem(name: "sort", value: "downloads"),
            URLQueryItem(name: "direction", value: "-1"),
            URLQueryItem(name: "limit", value: "\(limit)"),
            URLQueryItem(name: "full", value: "true"),
        ]

        guard let url = components.url else {
            throw HFAPIError.invalidURL
        }

        return try await fetch(url: url)
    }

    // MARK: - Tree Endpoint

    private struct HFTreeEntry: Decodable {
        let path: String
        let size: Int64
        struct LFS: Decodable { let size: Int64 }
        let lfs: LFS?

        /// For LFS-backed files (all large GGUF files), the real size lives in lfs.size.
        var actualSize: Int64 { lfs?.size ?? size }
    }

    private func fetchTreeRaw(url: URL) async throws -> Data {
        try await fetch(url: url)
    }

    private func parseTreeSizes(_ data: Data) -> [String: Int64] {
        guard let entries = try? JSONDecoder().decode([HFTreeEntry].self, from: data) else {
            return [:]
        }
        var result: [String: Int64] = [:]
        for entry in entries where entry.actualSize > 0 {
            result[entry.path] = entry.actualSize
        }
        return result
    }

    // MARK: - Private

    private func fetch(url: URL) async throws -> Data {
        var request = URLRequest(url: url)
        request.timeoutInterval = Self.timeoutSeconds
        request.cachePolicy = .reloadIgnoringLocalCacheData
        request.setValue("LLMCalculator/1.0", forHTTPHeaderField: "User-Agent")

        logger.info("HF API request: \(url.absoluteString)")

        let (data, response) = try await URLSession.shared.data(for: request)

        guard let http = response as? HTTPURLResponse else {
            throw HFAPIError.invalidResponse
        }

        guard (200...299).contains(http.statusCode) else {
            logger.warning("HF API HTTP \(http.statusCode) for \(url.absoluteString)")
            throw HFAPIError.httpError(http.statusCode)
        }

        return data
    }

    private func decode<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
        let decoder = JSONDecoder()
        // HF API uses ISO8601 for lastModified
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let string = try container.decode(String.self)

            // Try full ISO8601 with fractional seconds first
            let isoFormatter = ISO8601DateFormatter()
            isoFormatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            if let date = isoFormatter.date(from: string) { return date }

            isoFormatter.formatOptions = [.withInternetDateTime]
            if let date = isoFormatter.date(from: string) { return date }

            // Fallback
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "Cannot decode date: \(string)"
            )
        }
        return try decoder.decode(type, from: data)
    }
}

// MARK: - Errors

enum HFAPIError: LocalizedError {
    case invalidURL
    case invalidResponse
    case httpError(Int)

    var errorDescription: String? {
        switch self {
        case .invalidURL: return "Invalid request URL"
        case .invalidResponse: return "Invalid server response"
        case .httpError(let code): return "Server returned HTTP \(code)"
        }
    }
}
