//
//  GGUFHeaderReaderTests.swift
//  SelfHostLLM CalculatorTests
//
//  Verifies the exact KV-cache formula in GGUFMetadata.kvCacheGB(contextWindow:).
//  Reference values cross-checked against published llama.cpp / Hugging Face configs.
//

import Testing
@testable import SelfHostLLM_Calculator

@Suite("GGUFMetadata.kvCacheGB — exact KV-cache formula")
struct GGUFHeaderReaderTests {

    // MARK: - Test Fixtures (real-world configs)

    /// Llama-3-8B: 32 layers, hidden 4096, 32 attn heads, 8 KV heads (GQA), headDim 128.
    static func llama3_8B() -> GGUFMetadata {
        GGUFMetadata(
            architecture: "llama",
            modelName: "Llama-3-8B",
            contextLength: 8192,
            blockCount: 32,
            embeddingLength: 4096,
            headCount: 32,
            headCountKV: 8
        )
    }

    /// Llama-2-7B: 32 layers, hidden 4096, 32 attn heads, 32 KV heads (MHA), headDim 128.
    static func llama2_7B() -> GGUFMetadata {
        GGUFMetadata(
            architecture: "llama",
            modelName: "Llama-2-7B",
            contextLength: 4096,
            blockCount: 32,
            embeddingLength: 4096,
            headCount: 32,
            headCountKV: 32
        )
    }

    /// Qwen2.5-7B: 28 layers, hidden 3584, 28 attn heads, 4 KV heads (GQA), headDim 128.
    static func qwen2_5_7B() -> GGUFMetadata {
        GGUFMetadata(
            architecture: "qwen2",
            modelName: "Qwen2.5-7B",
            contextLength: 32768,
            blockCount: 28,
            embeddingLength: 3584,
            headCount: 28,
            headCountKV: 4
        )
    }

    // MARK: - Reference values

    /// Hand-computed values for Llama-3-8B match the published 1 GB @ 8K KV-cache figure.
    /// Formula: 2 (K+V) × 32 layers × 8 kvHeads × 128 headDim × 2 bytes (FP16) × ctx
    @Test("Llama-3-8B reference: 1 GB @ 8K, 4 GB @ 32K, 16 GB @ 128K")
    func llama3_8B_referenceValues() {
        let m = Self.llama3_8B()
        #expect(m.kvCacheGB(contextWindow: 8192) == 1.0)
        #expect(m.kvCacheGB(contextWindow: 32768) == 4.0)
        #expect(m.kvCacheGB(contextWindow: 131072) == 16.0)
    }

    /// Llama-2-7B (MHA, 32 KV heads) is exactly 4× the Llama-3-8B (GQA, 8 KV heads) memory.
    @Test("Llama-2-7B reference: 4 GB @ 8K, 16 GB @ 32K, 64 GB @ 128K")
    func llama2_7B_referenceValues() {
        let m = Self.llama2_7B()
        #expect(m.kvCacheGB(contextWindow: 8192) == 4.0)
        #expect(m.kvCacheGB(contextWindow: 32768) == 16.0)
        #expect(m.kvCacheGB(contextWindow: 131072) == 64.0)
    }

    /// Qwen2.5-7B with GQA(28→4) — narrowest-KV config. Sub-GB at 8K, 7 GB at 128K.
    @Test("Qwen2.5-7B reference: 0.4375 GB @ 8K, 1.75 GB @ 32K, 7 GB @ 128K")
    func qwen2_5_7B_referenceValues() {
        let m = Self.qwen2_5_7B()
        #expect(m.kvCacheGB(contextWindow: 8192) == 0.4375)
        #expect(m.kvCacheGB(contextWindow: 32768) == 1.75)
        #expect(m.kvCacheGB(contextWindow: 131072) == 7.0)
    }

    // MARK: - Linear scaling

    /// KV-cache must be linear in context window — doubling ctx must double memory exactly.
    /// Locks the linearity guarantee that the estimate path also relies on.
    @Test("KV scales linearly with context window", arguments: [
        (1024, 0.125), (2048, 0.25), (4096, 0.5), (8192, 1.0),
        (16384, 2.0), (32768, 4.0), (65536, 8.0), (131072, 16.0)
    ])
    func linearScaling(context: Int, expectedGB: Double) {
        let m = Self.llama3_8B()
        #expect(m.kvCacheGB(contextWindow: context) == expectedGB)
    }

    /// Switching from MHA (32 KV heads) to GQA(8) must reduce KV exactly 4×.
    @Test("GQA reduces KV proportionally to KV-head ratio")
    func gqaReductionRatio() {
        let mha = Self.llama2_7B()
        let gqa = Self.llama3_8B()
        let ratio = mha.kvCacheGB(contextWindow: 8192)! / gqa.kvCacheGB(contextWindow: 8192)!
        #expect(ratio == 4.0)
    }

    // MARK: - effectiveHeadCountKV fallback

    /// Old GGUF files often omit head_count_kv; the formula must fall back to head_count
    /// (MHA-style) so we don't return nil and force the estimate path unnecessarily.
    @Test("effectiveHeadCountKV falls back to headCount when headCountKV is nil")
    func effectiveHeadCountKVFallback() {
        let mhaExplicit = Self.llama2_7B()                       // headCountKV = 32
        var mhaImplicit = mhaExplicit
        mhaImplicit.headCountKV = nil                             // not set on disk

        #expect(mhaImplicit.effectiveHeadCountKV == 32)
        #expect(mhaImplicit.kvCacheGB(contextWindow: 8192) ==
                mhaExplicit.kvCacheGB(contextWindow: 8192))
    }

    // MARK: - Missing metadata → nil

    @Test("kvCacheGB returns nil when blockCount is missing")
    func missingBlockCount() {
        var m = Self.llama3_8B()
        m.blockCount = nil
        #expect(m.kvCacheGB(contextWindow: 8192) == nil)
    }

    @Test("kvCacheGB returns nil when embeddingLength is missing")
    func missingEmbedding() {
        var m = Self.llama3_8B()
        m.embeddingLength = nil
        #expect(m.kvCacheGB(contextWindow: 8192) == nil)
    }

    @Test("kvCacheGB returns nil when both head counts are missing")
    func missingAllHeads() {
        var m = Self.llama3_8B()
        m.headCount = nil
        m.headCountKV = nil
        #expect(m.kvCacheGB(contextWindow: 8192) == nil)
    }

    @Test("kvCacheGB returns nil when headCount is zero (divide-by-zero guard)")
    func zeroHeads() {
        var m = Self.llama3_8B()
        m.headCount = 0
        #expect(m.kvCacheGB(contextWindow: 8192) == nil)
    }

    // MARK: - Edge cases

    /// Zero-token context is a legitimate value (empty cache), not an error.
    @Test("Zero context window returns 0 GB, not nil")
    func zeroContext() {
        let m = Self.llama3_8B()
        #expect(m.kvCacheGB(contextWindow: 0) == 0.0)
    }
}
