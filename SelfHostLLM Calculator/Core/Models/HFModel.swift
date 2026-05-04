//
//  HFModel.swift
//  LLM Calculator
//
//  Data models for Hugging Face API responses.
//  Represents a HF model repository and its downloadable GGUF files.
//
//  Created by m.b.kaufman on 06/04/2026.
//

import Foundation

// MARK: - HF Model (Repository)

/// A Hugging Face model repository returned by the HF API.
/// A single repo can contain multiple GGUF files at different quantization levels.
struct HFModel: Identifiable, Codable, Sendable {
    let id: String          // e.g. "TheBloke/Llama-2-7B-GGUF"
    let author: String?
    let lastModified: Date?
    let downloads: Int
    let likes: Int
    let tags: [String]
    let siblings: [HFSibling]

    enum CodingKeys: String, CodingKey {
        case id = "modelId"
        case author
        case lastModified
        case downloads
        case likes
        case tags
        case siblings
    }

    /// Direct init for constructing/copying without going through Codable.
    init(id: String, author: String?, lastModified: Date?, downloads: Int, likes: Int, tags: [String], siblings: [HFSibling]) {
        self.id = id
        self.author = author
        self.lastModified = lastModified
        self.downloads = downloads
        self.likes = likes
        self.tags = tags
        self.siblings = siblings
    }

    // MARK: - Computed

    /// Human-readable name (last path component of the repo id)
    var displayName: String {
        id.components(separatedBy: "/").last ?? id
    }

    /// GGUF files available in this repo (filtering out non-.gguf siblings, mmproj files, and shards)
    var ggufFiles: [HFGGUFFile] {
        siblings
            .filter { sibling in
                let name = sibling.rfilename.lowercased()
                guard name.hasSuffix(".gguf") else { return false }
                // Exclude multimodal projection files (not runnable LLMs)
                let base = (name as NSString).lastPathComponent
                if base.hasPrefix("mmproj") { return false }
                // Exclude split/shard files (pattern: -00001-of-00010.gguf)
                let shardPattern = #"-\d{5}-of-\d{5}\.gguf$"#
                if name.range(of: shardPattern, options: .regularExpression) != nil { return false }
                return true
            }
            .map { HFGGUFFile(sibling: $0, repoId: id) }
            .sorted { ($0.sizeBytes ?? 0) < ($1.sizeBytes ?? 0) }
    }

    /// True if this repo has at least one GGUF file
    var hasGGUFFiles: Bool { !ggufFiles.isEmpty }

    /// Smallest GGUF file size in GB (for card display)
    var smallestFileSizeGB: Double? {
        ggufFiles.compactMap(\.sizeGB).min()
    }

    /// Largest GGUF file size in GB (for card display)
    var largestFileSizeGB: Double? {
        ggufFiles.compactMap(\.sizeGB).max()
    }

    /// Inferred model family from repo display name (for grouping/filtering in UI).
    var inferredFamily: String {
        let name = displayName.lowercased()
        if name.contains("llama") { return "Llama" }
        if name.contains("qwen") { return "Qwen" }
        if name.contains("mixtral") || name.contains("mistral") { return "Mistral" }
        if name.contains("phi") { return "Phi" }
        if name.contains("gemma") { return "Gemma" }
        if name.contains("deepseek") { return "DeepSeek" }
        if name.contains("falcon") { return "Falcon" }
        if name.contains("command") { return "Command" }
        if name.contains("gpt") { return "GPT" }
        return author ?? id.components(separatedBy: "/").first ?? "Other"
    }

    // MARK: - Previews / Samples

    static let preview = HFModel(
        id: "bartowski/Llama-3.2-3B-Instruct-GGUF",
        author: "bartowski",
        lastModified: nil,
        downloads: 150_000,
        likes: 820,
        tags: ["gguf", "llama"],
        siblings: [
            HFSibling(rfilename: "Llama-3.2-3B-Instruct-Q4_K_M.gguf", size: 1_879_048_192),
            HFSibling(rfilename: "Llama-3.2-3B-Instruct-Q8_0.gguf",   size: 3_489_660_928),
            HFSibling(rfilename: "Llama-3.2-3B-Instruct-F16.gguf",     size: 6_442_450_944),
        ]
    )

    /// Downloads formatted for display (e.g. "1.2M", "45.6K")
    var downloadsFormatted: String {
        if downloads >= 1_000_000 {
            return String(format: "%.1fM", Double(downloads) / 1_000_000)
        } else if downloads >= 1_000 {
            return String(format: "%.1fK", Double(downloads) / 1_000)
        }
        return "\(downloads)"
    }
}

// MARK: - HF Sibling (File Entry)

/// A single file entry in a HF repository.
struct HFSibling: Codable, Sendable {
    let rfilename: String   // relative filename, e.g. "model.Q4_K_M.gguf"
    let size: Int64?        // file size in bytes (may be nil in search results)
}

// MARK: - HF GGUF File (Parsed)

/// A parsed GGUF file from a HF repo with download metadata and RAM estimates.
struct HFGGUFFile: Identifiable, Sendable {
    let id: String          // rfilename (unique within a repo)
    let filename: String    // same as rfilename
    let repoId: String
    let sizeBytes: Int64?
    let quantLabel: String  // e.g. "Q4_K_M", "Q8_0", "F16"

    init(sibling: HFSibling, repoId: String) {
        self.id = sibling.rfilename
        self.filename = sibling.rfilename
        self.repoId = repoId
        self.sizeBytes = sibling.size
        self.quantLabel = GGUFQuantizationMapper.extractQuantLabel(from: sibling.rfilename)
    }

    // MARK: - URLs

    var downloadURL: URL {
        // URL-encode the filename to handle spaces and special chars
        let encoded = filename.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? filename
        return URL(string: "https://huggingface.co/\(repoId)/resolve/main/\(encoded)?download=true")!
    }

    // MARK: - Size & RAM

    var sizeGB: Double? {
        guard let bytes = sizeBytes, bytes > 0 else { return nil }
        return Double(bytes) / 1_073_741_824.0
    }

    /// For GGUF models, file size ≈ RAM required (weights ARE the file)
    var estimatedRAMGB: Double? { sizeGB }

    var sizeFormatted: String? {
        guard let gb = sizeGB else { return nil }
        if gb >= 1.0 {
            return String(format: "%.1f GB", gb)
        } else {
            return String(format: "%.0f MB", gb * 1024)
        }
    }

    // MARK: - Quantization

    var mappedQuantization: Quantization {
        GGUFQuantizationMapper.mapToQuantization(quantLabel)
    }
}
