//
//  GGUFHeaderReader.swift
//  LLM Calculator
//
//  Reads GGUF binary headers from locally downloaded model files to extract
//  architecture metadata for exact KV-cache calculation.
//
//  GGUF spec: https://github.com/ggerganov/ggml/blob/master/docs/gguf.md
//
//  Created by m.b.kaufman on 09/04/2026.
//

import Foundation
import os.log

// MARK: - Metadata

/// Architecture metadata extracted from a GGUF file header.
struct GGUFMetadata: Sendable {
    var architecture: String?      // general.architecture  (e.g. "llama")
    var modelName: String?         // general.name
    var contextLength: UInt64?     // {arch}.context_length
    var blockCount: UInt64?        // {arch}.block_count     (transformer layers)
    var embeddingLength: UInt64?   // {arch}.embedding_length (hidden size)
    var headCount: UInt64?         // {arch}.attention.head_count
    var headCountKV: UInt64?       // {arch}.attention.head_count_kv  (GQA/MQA)

    /// Effective KV heads — falls back to headCount for non-GQA models.
    var effectiveHeadCountKV: UInt64? { headCountKV ?? headCount }

    /// Exact KV-cache size in GB for a given context window.
    /// Formula: 2 (K+V) × layers × kvHeads × headDim × 2 bytes (FP16) × contextTokens
    func kvCacheGB(contextWindow: Int) -> Double? {
        guard let layers = blockCount,
              let kvHeads = effectiveHeadCountKV,
              let embedding = embeddingLength,
              let heads = headCount,
              heads > 0
        else { return nil }

        let headDim = Double(embedding) / Double(heads)
        let bytes = 2.0 * Double(layers) * Double(kvHeads) * headDim * 2.0 * Double(contextWindow)
        return bytes / 1_073_741_824.0
    }
}

// MARK: - Reader

/// Parses GGUF v2/v3 binary headers without loading the full file into memory.
enum GGUFHeaderReader {

    private static let logger = Logger(subsystem: "com.mbk.llm-calculator", category: "GGUFHeaderReader")
    private static let maxKVEntries: UInt64 = 1024
    private static let maxStringLength: UInt64 = 65_536

    // GGUF magic bytes: 'G' 'G' 'U' 'F'
    private static let magic: [UInt8] = [0x47, 0x47, 0x55, 0x46]

    /// Parse header metadata from a local GGUF file.
    /// Only reads the header — does not load model weights.
    static func readMetadata(from url: URL) -> GGUFMetadata? {
        guard let handle = try? FileHandle(forReadingFrom: url) else {
            logger.warning("Cannot open GGUF file: \(url.lastPathComponent)")
            return nil
        }
        defer { try? handle.close() }
        return parse(handle: handle, filename: url.lastPathComponent)
    }

    // MARK: - Parsing

    private static func parse(handle: FileHandle, filename: String) -> GGUFMetadata? {
        // Magic (4 bytes)
        guard let magicData = read(handle, count: 4), magicData.count == 4,
              magicData[0] == magic[0], magicData[1] == magic[1],
              magicData[2] == magic[2], magicData[3] == magic[3]
        else {
            logger.warning("Invalid GGUF magic in \(filename)")
            return nil
        }

        // Version (uint32 LE) — must be 2 or 3
        guard let verData = read(handle, count: 4), verData.count == 4 else { return nil }
        let version = u32(verData)
        guard version >= 2 else {
            logger.warning("Unsupported GGUF version \(version) in \(filename)")
            return nil
        }

        // Tensor count (uint64 LE) — skip
        guard read(handle, count: 8)?.count == 8 else { return nil }

        // Metadata KV count (uint64 LE)
        guard let kvCountData = read(handle, count: 8), kvCountData.count == 8 else { return nil }
        let kvCount = u64(kvCountData)

        var meta = GGUFMetadata()

        for _ in 0..<min(kvCount, maxKVEntries) {
            guard let key = readString(handle) else { break }
            guard let typeData = read(handle, count: 4), typeData.count == 4 else { break }
            let valueType = u32(typeData)
            guard let value = readValue(type: valueType, handle: handle) else { break }

            applyKV(key: key, value: value, to: &meta)

            // Early exit once we have all needed fields
            if meta.architecture != nil && meta.contextLength != nil &&
               meta.blockCount != nil && meta.embeddingLength != nil &&
               meta.headCount != nil {
                break
            }
        }

        return meta
    }

    private static func applyKV(key: String, value: GGUFValue, to meta: inout GGUFMetadata) {
        switch key {
        case "general.architecture":
            if case .string(let s) = value { meta.architecture = s }
        case "general.name":
            if case .string(let s) = value { meta.modelName = s }
        default:
            // Arch-specific fields matched by suffix
            if key.hasSuffix(".context_length") {
                meta.contextLength = value.asUInt64
            } else if key.hasSuffix(".block_count") {
                meta.blockCount = value.asUInt64
            } else if key.hasSuffix(".embedding_length") {
                meta.embeddingLength = value.asUInt64
            } else if key.hasSuffix(".attention.head_count") && !key.hasSuffix(".head_count_kv") {
                meta.headCount = value.asUInt64
            } else if key.hasSuffix(".attention.head_count_kv") {
                meta.headCountKV = value.asUInt64
            }
        }
    }

    // MARK: - GGUF Value Types

    private indirect enum GGUFValue {
        case uint8(UInt8), int8(Int8)
        case uint16(UInt16), int16(Int16)
        case uint32(UInt32), int32(Int32)
        case uint64(UInt64), int64(Int64)
        case float32(Float), float64(Double)
        case bool_(Bool)
        case string(String)
        case array // contents skipped

        var asUInt64: UInt64? {
            switch self {
            case .uint8(let v): return UInt64(v)
            case .uint16(let v): return UInt64(v)
            case .uint32(let v): return UInt64(v)
            case .uint64(let v): return v
            case .int32(let v) where v >= 0: return UInt64(v)
            case .int64(let v) where v >= 0: return UInt64(v)
            default: return nil
            }
        }
    }

    private static func readValue(type: UInt32, handle: FileHandle) -> GGUFValue? {
        switch type {
        case 0:  // UINT8
            guard let d = read(handle, count: 1), d.count == 1 else { return nil }
            return .uint8(d[0])
        case 1:  // INT8
            guard let d = read(handle, count: 1), d.count == 1 else { return nil }
            return .int8(Int8(bitPattern: d[0]))
        case 2:  // UINT16
            guard let d = read(handle, count: 2), d.count == 2 else { return nil }
            return .uint16(u16(d))
        case 3:  // INT16
            guard let d = read(handle, count: 2), d.count == 2 else { return nil }
            return .int16(Int16(bitPattern: u16(d)))
        case 4:  // UINT32
            guard let d = read(handle, count: 4), d.count == 4 else { return nil }
            return .uint32(u32(d))
        case 5:  // INT32
            guard let d = read(handle, count: 4), d.count == 4 else { return nil }
            return .int32(Int32(bitPattern: u32(d)))
        case 6:  // FLOAT32
            guard let d = read(handle, count: 4), d.count == 4 else { return nil }
            return .float32(Float(bitPattern: u32(d)))
        case 7:  // BOOL
            guard let d = read(handle, count: 1), d.count == 1 else { return nil }
            return .bool_(d[0] != 0)
        case 8:  // STRING
            guard let s = readString(handle) else { return nil }
            return .string(s)
        case 9:  // ARRAY — skip all elements
            return skipArray(handle) ? .array : nil
        case 10: // UINT64
            guard let d = read(handle, count: 8), d.count == 8 else { return nil }
            return .uint64(u64(d))
        case 11: // INT64
            guard let d = read(handle, count: 8), d.count == 8 else { return nil }
            return .int64(Int64(bitPattern: u64(d)))
        case 12: // FLOAT64
            guard let d = read(handle, count: 8), d.count == 8 else { return nil }
            return .float64(Double(bitPattern: u64(d)))
        default:
            logger.warning("Unknown GGUF value type: \(type)")
            return nil
        }
    }

    private static func readString(_ handle: FileHandle) -> String? {
        guard let lenData = read(handle, count: 8), lenData.count == 8 else { return nil }
        let len = u64(lenData)
        guard len <= maxStringLength else { return nil }
        guard len > 0 else { return "" }
        guard let strData = read(handle, count: Int(len)), strData.count == Int(len) else { return nil }
        return String(bytes: strData, encoding: .utf8)
    }

    private static func skipArray(_ handle: FileHandle) -> Bool {
        guard let typeData = read(handle, count: 4), typeData.count == 4 else { return false }
        let elemType = u32(typeData)
        guard let countData = read(handle, count: 8), countData.count == 8 else { return false }
        let count = u64(countData)
        guard count < 1_000_000 else { return false }
        for _ in 0..<count {
            guard readValue(type: elemType, handle: handle) != nil else { return false }
        }
        return true
    }

    // MARK: - I/O Helper

    private static func read(_ handle: FileHandle, count: Int) -> Data? {
        try? handle.read(upToCount: count)
    }

    // MARK: - Little-Endian Byte Helpers

    private static func u16(_ d: Data) -> UInt16 {
        UInt16(d[0]) | (UInt16(d[1]) << 8)
    }

    private static func u32(_ d: Data) -> UInt32 {
        UInt32(d[0]) | (UInt32(d[1]) << 8) | (UInt32(d[2]) << 16) | (UInt32(d[3]) << 24)
    }

    private static func u64(_ d: Data) -> UInt64 {
        UInt64(d[0]) | (UInt64(d[1]) << 8) | (UInt64(d[2]) << 16) | (UInt64(d[3]) << 24) |
        (UInt64(d[4]) << 32) | (UInt64(d[5]) << 40) | (UInt64(d[6]) << 48) | (UInt64(d[7]) << 56)
    }
}
