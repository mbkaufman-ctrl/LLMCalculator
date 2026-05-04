//
//  DownloadedModel.swift
//  LLM Calculator
//
//  Persistent record of a downloaded GGUF model file.
//  Stored in downloaded_models.json in the app's Documents directory.
//
//  Created by m.b.kaufman on 06/04/2026.
//

import Foundation

struct DownloadedModel: Identifiable, Codable, Sendable {
    let id: UUID
    let hfRepoId: String            // e.g. "bartowski/Llama-3.2-3B-Instruct-GGUF"
    let filename: String            // e.g. "Llama-3.2-3B-Instruct-Q4_K_M.gguf"
    let fileSizeBytes: Int64
    let quantLabel: String          // e.g. "Q4_K_M"
    let downloadDate: Date
    let localRelativePath: String   // relative to Documents, e.g. "SelfHostLLM/Models/..."
    let displayName: String         // e.g. "Llama-3.2-3B-Instruct-GGUF (Q4_K_M)"

    // MARK: - Computed

    var localURL: URL {
        FileManager.default
            .urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent(localRelativePath)
    }

    var fileSizeGB: Double {
        Double(fileSizeBytes) / 1_073_741_824.0
    }

    // MARK: - Calculator Integration

    /// Convert to AIModel, reading GGUF header for exact architecture metadata.
    func toAIModel() -> AIModel {
        let metadata = GGUFHeaderReader.readMetadata(from: localURL)
        return AIModel(from: self, metadata: metadata)
    }

    // MARK: - Factory

    static func make(
        from file: HFGGUFFile,
        localRelativePath: String,
        fileSizeBytes: Int64
    ) -> DownloadedModel {
        let repoShortName = file.repoId.components(separatedBy: "/").last ?? file.repoId
        let displayName = "\(repoShortName) (\(file.quantLabel))"

        return DownloadedModel(
            id: UUID(),
            hfRepoId: file.repoId,
            filename: file.filename,
            fileSizeBytes: fileSizeBytes,
            quantLabel: file.quantLabel,
            downloadDate: Date(),
            localRelativePath: localRelativePath,
            displayName: displayName
        )
    }
}
