//
//  HFSearchCache.swift
//  LLM Calculator
//
//  File-based cache for Hugging Face search results.
//  24-hour TTL. Serves stale data on network failure (offline mode).
//  Stored in Documents/SelfHostLLM/SearchCache/{sha256(query)}.json
//
//  Follows the ModelUpdater caching pattern.
//
//  Created by m.b.kaufman on 06/04/2026.
//

import Foundation
import CryptoKit
import os.log

actor HFSearchCache {

    // MARK: - Configuration

    static let shared = HFSearchCache()
    private init() {}

    private static let ttl: TimeInterval = 24 * 60 * 60  // 24 hours
    private static let cacheSubdirectory = "SelfHostLLM/SearchCache"

    private let logger = Logger(subsystem: "com.mbk.llm-calculator", category: "HFSearchCache")

    // MARK: - Public API

    /// Returns cached data for `query` if it exists and is within the TTL.
    /// Returns `nil` if cache is absent or expired.
    func read(query: String) -> Data? {
        let entry = cacheEntry(for: query)
        guard
            let data = try? Data(contentsOf: entry.dataURL),
            let meta = readMeta(entry.metaURL),
            Date().timeIntervalSince(meta.cachedAt) < Self.ttl
        else { return nil }

        logger.info("Cache hit for query: \"\(query)\"")
        return data
    }

    /// Returns stale cached data for `query` regardless of TTL.
    /// Used as offline fallback when the network is unavailable.
    func readStale(query: String) -> Data? {
        let entry = cacheEntry(for: query)
        guard let data = try? Data(contentsOf: entry.dataURL) else { return nil }
        logger.info("Serving stale cache for query: \"\(query)\"")
        return data
    }

    /// Writes `data` to the cache for `query`.
    func write(data: Data, for query: String) {
        let entry = cacheEntry(for: query)
        ensureCacheDirectory()

        do {
            try data.write(to: entry.dataURL, options: .atomic)
            let meta = CacheMeta(cachedAt: Date(), query: query)
            if let metaData = try? JSONEncoder().encode(meta) {
                try metaData.write(to: entry.metaURL, options: .atomic)
            }
            logger.info("Cached search results for: \"\(query)\"")
        } catch {
            logger.error("Failed to write cache: \(error.localizedDescription)")
        }
    }

    // MARK: - Private

    private struct CacheEntry {
        let dataURL: URL
        let metaURL: URL
    }

    private struct CacheMeta: Codable {
        let cachedAt: Date
        let query: String
    }

    private func cacheEntry(for query: String) -> CacheEntry {
        let hash = sha256(query)
        let dir = cacheDirectory
        return CacheEntry(
            dataURL: dir.appendingPathComponent("\(hash).json"),
            metaURL: dir.appendingPathComponent("\(hash).meta.json")
        )
    }

    private var cacheDirectory: URL {
        FileManager.default
            .urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent(Self.cacheSubdirectory)
    }

    private func ensureCacheDirectory() {
        try? FileManager.default.createDirectory(
            at: cacheDirectory,
            withIntermediateDirectories: true
        )
    }

    private func readMeta(_ url: URL) -> CacheMeta? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(CacheMeta.self, from: data)
    }

    private func sha256(_ string: String) -> String {
        let data = Data(string.utf8)
        let digest = SHA256.hash(data: data)
        return digest.map { String(format: "%02x", $0) }.joined()
    }
}
