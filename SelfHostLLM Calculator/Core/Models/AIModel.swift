//
//  AIModel.swift
//  LLM Calculator
//
//  Represents a single GGUF file variant from a HuggingFace repository.
//  File size IS model memory — no estimation formula needed.
//
//  Created by m.b.kaufman on 19/01/2026.
//

import Foundation

/// A single GGUF file from a HuggingFace repo, ready for compatibility calculation.
/// Each instance represents one specific quantization of a model (e.g. Q4_K_M, Q8_0).
struct AIModel: Identifiable, Hashable, Sendable {
    let id: UUID
    let name: String          // Repo display name, e.g. "Llama-3.2-3B-Instruct-GGUF"
    let family: String        // Author or model family, e.g. "bartowski"
    let hfRepoId: String      // Full HF repo ID, e.g. "bartowski/Llama-3.2-3B-Instruct-GGUF"
    let filename: String      // GGUF filename, e.g. "Llama-3.2-3B-Instruct-Q4_K_M.gguf"
    let fileSizeBytes: Int64  // Exact file size = weight memory
    let quantLabel: String    // Quant level, e.g. "Q4_K_M"
    let isDownloaded: Bool    // Whether the file exists locally
    let description: String?
    let ggufMetadata: GGUFMetadata?  // Populated for downloaded models only

    // MARK: - Computed Properties

    /// File size in GB (= RAM needed for model weights)
    var fileSizeGB: Double {
        guard fileSizeBytes > 0 else { return 0 }
        return Double(fileSizeBytes) / 1_073_741_824.0
    }

    /// Display string showing quant level and file size, e.g. "Q4_K_M · 4.1 GB"
    var parameterDisplayString: String {
        let sizeStr: String
        let gb = fileSizeGB
        if gb >= 1.0 {
            sizeStr = String(format: "%.1f GB", gb)
        } else if gb > 0 {
            sizeStr = String(format: "%.0f MB", gb * 1024)
        } else {
            sizeStr = "Unknown size"
        }
        return "\(quantLabel) · \(sizeStr)"
    }

    /// Maps the GGUF quant label to the app's Quantization enum bucket
    var mappedQuantization: Quantization {
        GGUFQuantizationMapper.mapToQuantization(quantLabel)
    }

    // MARK: - Hashable

    func hash(into hasher: inout Hasher) { hasher.combine(id) }
    static func == (lhs: AIModel, rhs: AIModel) -> Bool { lhs.id == rhs.id }
}

// MARK: - Factory Initialisers

extension AIModel {

    /// Create from a HuggingFace API model + specific GGUF file.
    init(from hfModel: HFModel, file: HFGGUFFile) {
        self.id = UUID()
        self.name = hfModel.displayName
        self.family = hfModel.author ?? hfModel.id.components(separatedBy: "/").first ?? "Unknown"
        self.hfRepoId = hfModel.id
        self.filename = file.filename
        self.fileSizeBytes = file.sizeBytes ?? 0
        self.quantLabel = file.quantLabel
        self.isDownloaded = false
        self.description = nil
        self.ggufMetadata = nil
    }

    /// Create from a downloaded model record with optional GGUF header metadata.
    init(from downloaded: DownloadedModel, metadata: GGUFMetadata? = nil) {
        self.id = downloaded.id
        self.name = downloaded.displayName
        self.family = downloaded.hfRepoId.components(separatedBy: "/").first ?? "Downloaded"
        self.hfRepoId = downloaded.hfRepoId
        self.filename = downloaded.filename
        self.fileSizeBytes = downloaded.fileSizeBytes
        self.quantLabel = downloaded.quantLabel
        self.isDownloaded = true
        self.description = nil
        self.ggufMetadata = metadata
    }
}

// MARK: - Sample Models for Previews

extension AIModel {

    static let samples: [AIModel] = [
        AIModel(
            id: UUID(),
            name: "Llama-3.2-3B-Instruct-GGUF",
            family: "bartowski",
            hfRepoId: "bartowski/Llama-3.2-3B-Instruct-GGUF",
            filename: "Llama-3.2-3B-Instruct-Q4_K_M.gguf",
            fileSizeBytes: 2_018_290_688,
            quantLabel: "Q4_K_M",
            isDownloaded: false,
            description: "Compact 3B, great for iPhones",
            ggufMetadata: nil
        ),
        AIModel(
            id: UUID(),
            name: "Qwen2.5-7B-Instruct-GGUF",
            family: "bartowski",
            hfRepoId: "bartowski/Qwen2.5-7B-Instruct-GGUF",
            filename: "Qwen2.5-7B-Instruct-Q4_K_M.gguf",
            fileSizeBytes: 4_683_137_024,
            quantLabel: "Q4_K_M",
            isDownloaded: false,
            description: "Balanced 7B model",
            ggufMetadata: nil
        ),
        AIModel(
            id: UUID(),
            name: "Llama-3.2-3B-Instruct-GGUF",
            family: "bartowski",
            hfRepoId: "bartowski/Llama-3.2-3B-Instruct-GGUF",
            filename: "Llama-3.2-3B-Instruct-Q8_0.gguf",
            fileSizeBytes: 3_419_555_840,
            quantLabel: "Q8_0",
            isDownloaded: false,
            description: "Higher quality 3B",
            ggufMetadata: nil
        ),
        AIModel(
            id: UUID(),
            name: "Llama-3.3-70B-Instruct-GGUF",
            family: "bartowski",
            hfRepoId: "bartowski/Llama-3.3-70B-Instruct-GGUF",
            filename: "Llama-3.3-70B-Instruct-Q4_K_M.gguf",
            fileSizeBytes: 42_520_375_296,
            quantLabel: "Q4_K_M",
            isDownloaded: false,
            description: nil,
            ggufMetadata: nil
        ),
        AIModel(
            id: UUID(),
            name: "Phi-4-GGUF",
            family: "bartowski",
            hfRepoId: "bartowski/Phi-4-GGUF",
            filename: "Phi-4-Q4_K_M.gguf",
            fileSizeBytes: 8_368_893_952,
            quantLabel: "Q4_K_M",
            isDownloaded: false,
            description: "Microsoft Phi-4 14B",
            ggufMetadata: nil
        )
    ]

    static var sample: AIModel { samples[0] }
}
