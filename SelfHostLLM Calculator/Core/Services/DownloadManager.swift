//
//  DownloadManager.swift
//  LLM Calculator
//
//  Manages GGUF model downloads from Hugging Face.
//  Tracks per-file download state, stores files in Documents/SelfHostLLM/Models/,
//  and maintains a downloaded_models.json registry.
//
//  Created by m.b.kaufman on 06/04/2026.
//

import Combine
import Foundation
import os.log

// MARK: - Download State

enum DownloadState: Equatable {
    case idle
    case downloading(progress: Double)  // 0.0 – 1.0
    case completed(localURL: URL)
    case failed(String)                 // error message

    static func == (lhs: DownloadState, rhs: DownloadState) -> Bool {
        switch (lhs, rhs) {
        case (.idle, .idle): return true
        case (.downloading(let a), .downloading(let b)): return a == b
        case (.completed(let a), .completed(let b)): return a == b
        case (.failed(let a), .failed(let b)): return a == b
        default: return false
        }
    }
}

// MARK: - DownloadManager

@MainActor
final class DownloadManager: ObservableObject {

    // MARK: - Singleton

    static let shared = DownloadManager()
    private init() {
        loadRegistry()
    }

    // MARK: - Published State

    /// Per-file download state, keyed by HFGGUFFile.id (rfilename + repoId)
    @Published private(set) var states: [String: DownloadState] = [:]

    /// All successfully downloaded models
    @Published private(set) var downloadedModels: [DownloadedModel] = []

    // MARK: - Private

    private let logger = Logger(subsystem: "com.mbk.llm-calculator", category: "DownloadManager")

    private var activeTasks: [String: Task<Void, Never>] = [:]

    private static let modelsSubdirectory = "SelfHostLLM/Models"
    private static let registryFilename = "SelfHostLLM/downloaded_models.json"

    // MARK: - State Queries

    func state(for file: HFGGUFFile) -> DownloadState {
        let key = fileKey(file)
        if let state = states[key] { return state }
        // Check if already downloaded
        let url = localURL(for: file)
        if FileManager.default.fileExists(atPath: url.path) {
            return .completed(localURL: url)
        }
        return .idle
    }

    func isDownloaded(_ file: HFGGUFFile) -> Bool {
        if case .completed = state(for: file) { return true }
        return false
    }

    // MARK: - Download

    func download(_ file: HFGGUFFile) {
        let key = fileKey(file)

        // Duplicate guard
        if isDownloaded(file) {
            logger.info("Already downloaded: \(file.filename)")
            return
        }

        // Cancel any existing task for this file
        activeTasks[key]?.cancel()

        states[key] = .downloading(progress: 0)

        let task = Task {
            await performDownload(file: file, key: key)
        }
        activeTasks[key] = task
    }

    func cancel(_ file: HFGGUFFile) {
        let key = fileKey(file)
        activeTasks[key]?.cancel()
        activeTasks.removeValue(forKey: key)
        states[key] = .idle
    }

    // MARK: - Delete

    func delete(_ model: DownloadedModel) {
        // Remove file from disk
        try? FileManager.default.removeItem(at: model.localURL)

        // Remove from registry
        downloadedModels.removeAll { $0.id == model.id }
        saveRegistry()

        // Update state
        let key = "\(model.hfRepoId)/\(model.filename)"
        states.removeValue(forKey: key)

        logger.info("Deleted downloaded model: \(model.displayName)")

        // Notify ModelRepository to refresh
        Task { await ModelRepository.shared.refreshDownloadedModels() }
    }

    // MARK: - Private: Download Execution

    private func performDownload(file: HFGGUFFile, key: String) async {
        let destURL = localURL(for: file)

        // Ensure directory exists
        let dir = destURL.deletingLastPathComponent()
        do {
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        } catch {
            states[key] = .failed("Cannot create directory: \(error.localizedDescription)")
            return
        }

        do {
            let (tempURL, response) = try await URLSession.shared.download(
                from: file.downloadURL,
                delegate: ProgressDelegate(key: key, manager: self)
            )

            guard let http = response as? HTTPURLResponse,
                  (200...299).contains(http.statusCode) else {
                states[key] = .failed("Server error")
                return
            }

            // Move temp file to final location
            if FileManager.default.fileExists(atPath: destURL.path) {
                try FileManager.default.removeItem(at: destURL)
            }
            try FileManager.default.moveItem(at: tempURL, to: destURL)

            // Build the downloaded model record
            let attrs = try FileManager.default.attributesOfItem(atPath: destURL.path)
            let fileSize = (attrs[.size] as? Int64) ?? file.sizeBytes ?? 0
            let relativePath = relativePathComponents(for: file)

            let downloaded = DownloadedModel.make(
                from: file,
                localRelativePath: relativePath,
                fileSizeBytes: fileSize
            )

            // Persist
            downloadedModels.append(downloaded)
            saveRegistry()
            states[key] = .completed(localURL: destURL)

            logger.info("Downloaded: \(file.filename) → \(destURL.path)")

            // Notify ModelRepository
            await ModelRepository.shared.refreshDownloadedModels()

        } catch is CancellationError {
            states[key] = .idle
            logger.info("Download cancelled: \(file.filename)")
        } catch {
            states[key] = .failed(error.localizedDescription)
            logger.error("Download failed: \(error.localizedDescription)")
        }
    }

    // MARK: - Private: Progress Delegate

    /// Bridges URLSession download delegate callbacks back to DownloadManager on MainActor.
    private final class ProgressDelegate: NSObject, URLSessionDownloadDelegate, @unchecked Sendable {
        let key: String
        weak var manager: DownloadManager?

        init(key: String, manager: DownloadManager) {
            self.key = key
            self.manager = manager
        }

        func urlSession(
            _ session: URLSession,
            downloadTask: URLSessionDownloadTask,
            didWriteData bytesWritten: Int64,
            totalBytesWritten: Int64,
            totalBytesExpectedToWrite: Int64
        ) {
            guard totalBytesExpectedToWrite > 0 else { return }
            let progress = Double(totalBytesWritten) / Double(totalBytesExpectedToWrite)
            let k = key
            Task { @MainActor [weak manager] in
                manager?.states[k] = .downloading(progress: progress)
            }
        }

        func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
            // Handled by the async/await call site
        }
    }

    // MARK: - Private: File Paths

    private func fileKey(_ file: HFGGUFFile) -> String {
        "\(file.repoId)/\(file.filename)"
    }

    private func localURL(for file: HFGGUFFile) -> URL {
        FileManager.default
            .urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent(relativePathComponents(for: file))
    }

    private func relativePathComponents(for file: HFGGUFFile) -> String {
        // Sanitize repoId: replace "/" with "--" for safe directory names
        let safeRepoId = file.repoId.replacingOccurrences(of: "/", with: "--")
        return "\(Self.modelsSubdirectory)/\(safeRepoId)/\(file.filename)"
    }

    // MARK: - Private: Registry Persistence

    private var registryURL: URL {
        FileManager.default
            .urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent(Self.registryFilename)
    }

    private func loadRegistry() {
        let dir = registryURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)

        guard let data = try? Data(contentsOf: registryURL) else { return }
        let decoded = (try? JSONDecoder().decode([DownloadedModel].self, from: data)) ?? []
        downloadedModels = decoded
        logger.info("Loaded \(decoded.count) downloaded model(s) from registry")
    }

    private func saveRegistry() {
        guard let data = try? JSONEncoder().encode(downloadedModels) else { return }
        try? data.write(to: registryURL, options: .atomic)
    }

    // MARK: - Storage Info

    var totalStorageUsedGB: Double {
        downloadedModels.reduce(0) { $0 + $1.fileSizeGB }
    }
}

// MARK: - URLSession download convenience

extension URLSession {
    /// Downloads a URL, optionally reporting progress via a delegate, then returns the (location, response).
    func download(from url: URL, delegate: (URLSessionDownloadDelegate & NSObject)?) async throws -> (URL, URLResponse) {
        if let delegate {
            let session = URLSession(configuration: .default, delegate: delegate, delegateQueue: nil)
            let (location, response) = try await session.download(from: url)
            return (location, response)
        }
        return try await download(from: url)
    }
}
