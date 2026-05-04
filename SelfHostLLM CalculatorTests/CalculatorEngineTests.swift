//
//  CalculatorEngineTests.swift
//  SelfHostLLM CalculatorTests
//
//  End-to-end tests for CalculatorEngine.calculate(model:device:contextWindow:).
//  Covers both the exact (GGUF-metadata) and estimate (file-size fraction) paths,
//  plus compatibility thresholds and maxConcurrentRequests scaling.
//

import Foundation
import Testing
@testable import SelfHostLLM_Calculator

@Suite("CalculatorEngine — end-to-end calculation")
struct CalculatorEngineTests {

    // MARK: - Helpers

    /// Bytes for an exact-GB file size (avoids rounding when verifying GB math).
    static func gbBytes(_ gb: Double) -> Int64 {
        Int64(gb * 1_073_741_824.0)
    }

    /// Build an AIModel without GGUF metadata (forces estimate path).
    static func estimateModel(
        fileSizeGB: Double,
        quantLabel: String = "F16"
    ) -> AIModel {
        AIModel(
            id: UUID(),
            name: "Test-Model",
            family: "test",
            hfRepoId: "test/Test-Model",
            filename: "test.gguf",
            fileSizeBytes: gbBytes(fileSizeGB),
            quantLabel: quantLabel,
            isDownloaded: false,
            description: nil,
            ggufMetadata: nil
        )
    }

    /// Build an AIModel with GGUF metadata (forces exact path).
    static func exactModel(
        fileSizeGB: Double,
        metadata: GGUFMetadata
    ) -> AIModel {
        AIModel(
            id: UUID(),
            name: metadata.modelName ?? "Test-Model",
            family: "test",
            hfRepoId: "test/Test-Model",
            filename: "test.gguf",
            fileSizeBytes: gbBytes(fileSizeGB),
            quantLabel: "Q4_K_M",
            isDownloaded: true,
            description: nil,
            ggufMetadata: metadata
        )
    }

    static func macDevice(memoryGB: Int) -> AppleDevice {
        AppleDevice(
            id: "test_mac_\(memoryGB)",
            displayName: "Mac",
            unifiedMemoryGB: memoryGB,
            category: .mac
        )
    }

    static func iPhoneDevice(memoryGB: Int) -> AppleDevice {
        AppleDevice(
            id: "test_iphone_\(memoryGB)",
            displayName: "iPhone",
            unifiedMemoryGB: memoryGB,
            category: .iPhone
        )
    }

    // MARK: - Path selection

    /// When GGUF metadata is present, calculate must use the exact formula
    /// (not the estimate). Verified by matching the standalone formula output.
    @Test("Exact path is used when GGUFMetadata is present")
    func exactPathUsedWithMetadata() {
        let meta = GGUFHeaderReaderTests.llama3_8B()
        let model = Self.exactModel(fileSizeGB: 4.5, metadata: meta)
        let device = Self.macDevice(memoryGB: 64)

        let result = CalculatorEngine.calculate(model: model, device: device, contextWindow: 8192)

        // Llama-3-8B @ 8K = exactly 1 GB; the estimate (4.5 × 0.20 × 1) would give 0.9.
        #expect(result.kvCachePerRequestGB == 1.0)
    }

    /// When no metadata, the estimate uses the file-size fraction at 8K.
    @Test("Estimate path: kv = fileSize × fraction × (ctx / 8192)")
    func estimatePathFormula() {
        let model = Self.estimateModel(fileSizeGB: 4.0, quantLabel: "F16")  // → fp16, fraction 0.25
        let device = Self.macDevice(memoryGB: 64)

        let result = CalculatorEngine.calculate(model: model, device: device, contextWindow: 8192)

        // 4.0 × 0.25 × (8192/8192) = 1.0
        #expect(result.kvCachePerRequestGB == 1.0)
    }

    /// Estimate path must scale linearly in context — the same property we lock for
    /// the exact path. Doubling context doubles KV exactly.
    @Test("Estimate path is linear in context window")
    func estimateLinearScaling() {
        let model = Self.estimateModel(fileSizeGB: 4.0, quantLabel: "F16")
        let device = Self.macDevice(memoryGB: 64)

        let kv8k = CalculatorEngine.calculate(model: model, device: device, contextWindow: 8192).kvCachePerRequestGB
        let kv16k = CalculatorEngine.calculate(model: model, device: device, contextWindow: 16384).kvCachePerRequestGB
        let kv32k = CalculatorEngine.calculate(model: model, device: device, contextWindow: 32768).kvCachePerRequestGB

        #expect(kv16k == kv8k * 2.0)
        #expect(kv32k == kv8k * 4.0)
    }

    /// Each quant maps to its expected fraction. Locks the table at
    /// CalculatorEngine.kvCacheFraction(for:) — fp16 0.25, int8 0.22, int4 0.20, mxfp4 0.15.
    @Test("Estimate fraction matches table for each quant", arguments: [
        ("F16",    0.25),  // fp16
        ("Q8_0",   0.22),  // int8
        ("Q4_K_M", 0.20),  // int4 bucket
        ("IQ1_S",  0.15)   // mxfp4 bucket
    ])
    func estimateFractionPerQuant(quantLabel: String, expectedFraction: Double) {
        let model = Self.estimateModel(fileSizeGB: 4.0, quantLabel: quantLabel)
        let device = Self.macDevice(memoryGB: 64)

        let result = CalculatorEngine.calculate(model: model, device: device, contextWindow: 8192)

        // 4.0 × fraction × (8192/8192)
        #expect(result.kvCachePerRequestGB == 4.0 * expectedFraction)
    }

    // MARK: - Edge cases

    /// File size 0 → unknownSize status, all memory fields zeroed.
    @Test("Unknown file size returns unknownSize status")
    func unknownFileSize() {
        let model = AIModel(
            id: UUID(), name: "x", family: "x", hfRepoId: "x/x", filename: "x.gguf",
            fileSizeBytes: 0, quantLabel: "Q4_K_M", isDownloaded: false,
            description: nil, ggufMetadata: nil
        )
        let device = Self.macDevice(memoryGB: 64)
        let result = CalculatorEngine.calculate(model: model, device: device, contextWindow: 8192)

        #expect(result.status == .unknownSize)
        #expect(result.modelMemoryGB == 0)
        #expect(result.kvCachePerRequestGB == 0)
        #expect(result.maxConcurrentRequests == 0)
    }

    /// Context window of 0 yields zero KV → maxConcurrent guards correctly to 0
    /// rather than dividing by zero.
    @Test("Zero context window → kv=0, maxConcurrent=0 (no divide-by-zero)")
    func zeroContextDoesNotDivideByZero() {
        let model = Self.estimateModel(fileSizeGB: 4.0)
        let device = Self.macDevice(memoryGB: 64)
        let result = CalculatorEngine.calculate(model: model, device: device, contextWindow: 0)

        #expect(result.kvCachePerRequestGB == 0)
        #expect(result.maxConcurrentRequests == 0)
        #expect(result.status == .optimal)  // model fits with no kv overhead
    }

    // MARK: - Compatibility thresholds

    /// Usage < 80% of inference budget → optimal.
    @Test("Optimal status when usage < 80%")
    func optimalThreshold() {
        // Mac 64 GB: availableForInference = 51.2, framework overhead = 2.0.
        // Pick model + kv such that (model + kv + overhead) / 51.2 = ~0.50
        let model = Self.estimateModel(fileSizeGB: 20.0, quantLabel: "F16")  // kv = 5.0 @ 8K
        let device = Self.macDevice(memoryGB: 64)
        let result = CalculatorEngine.calculate(model: model, device: device, contextWindow: 8192)

        // total = 20 + 5 + 2 = 27; 27 / 51.2 = 0.527 → optimal
        #expect(result.status == .optimal)
    }

    /// Usage in [80%, 100%) → marginal.
    @Test("Marginal status when 80% ≤ usage < 100%")
    func marginalThreshold() {
        // Mac 64 GB: availableForInference = 51.2.
        // Target 90%: total ≈ 46.08; with overhead 2 → model+kv ≈ 44.08.
        // Estimate model with fp16, kv = 0.25 × file. Pick file = 35 GB → kv = 8.75. total = 35+8.75+2 = 45.75.
        // 45.75 / 51.2 = 0.894 → marginal.
        let model = Self.estimateModel(fileSizeGB: 35.0, quantLabel: "F16")
        let device = Self.macDevice(memoryGB: 64)
        let result = CalculatorEngine.calculate(model: model, device: device, contextWindow: 8192)

        #expect(result.status == .marginal)
    }

    /// Usage ≥ 100% → impossible. Model still fits in raw RAM (so the short-circuit
    /// "model > totalAvailable" doesn't trigger), but the total exceeds budget.
    @Test("Impossible status when total exceeds inference budget")
    func impossibleByTotalUsage() {
        // Mac 64 GB: availableForInference = 51.2.
        // Need total > 51.2 with model ≤ 51.2.
        // model = 45 GB (fp16 → kv = 11.25). total = 45+11.25+2 = 58.25 > 51.2 → impossible.
        let model = Self.estimateModel(fileSizeGB: 45.0, quantLabel: "F16")
        let device = Self.macDevice(memoryGB: 64)
        let result = CalculatorEngine.calculate(model: model, device: device, contextWindow: 8192)

        #expect(result.status == .impossible)
    }

    /// Model alone exceeds inference budget → impossible (short-circuit path).
    @Test("Impossible status when model alone exceeds device budget")
    func impossibleByModelAlone() {
        // iPhone 8 GB: availableForInference = 4.8. Model = 100 GB.
        let model = Self.estimateModel(fileSizeGB: 100.0)
        let device = Self.iPhoneDevice(memoryGB: 8)
        let result = CalculatorEngine.calculate(model: model, device: device, contextWindow: 8192)

        #expect(result.status == .impossible)
        #expect(result.maxConcurrentRequests == 0)
    }

    // MARK: - maxConcurrentRequests

    /// maxConcurrent = floor((availableForInference − model − overhead) / kv).
    /// Verifies Int truncation behavior locks the floor semantics.
    @Test("maxConcurrent floors fractional capacity")
    func maxConcurrentFloors() {
        // Mac 36 GB: avail = 28.8, overhead = 2.0.
        // Model 4 GB (fp16 → kv = 1.0 @ 8K). afterModel = 28.8 − 4 − 2 = 22.8.
        // 22.8 / 1.0 = 22.8 → floor → 22.
        let model = Self.estimateModel(fileSizeGB: 4.0, quantLabel: "F16")
        let device = Self.macDevice(memoryGB: 36)
        let result = CalculatorEngine.calculate(model: model, device: device, contextWindow: 8192)

        #expect(result.maxConcurrentRequests == 22)
    }

    /// Scaling check: doubling context halves max-concurrent (linear KV → inverse maxConcurrent).
    @Test("Doubling context approximately halves maxConcurrent")
    func maxConcurrentScalesInverseWithContext() {
        let model = Self.estimateModel(fileSizeGB: 4.0, quantLabel: "F16")
        let device = Self.macDevice(memoryGB: 36)

        let r8k = CalculatorEngine.calculate(model: model, device: device, contextWindow: 8192)
        let r16k = CalculatorEngine.calculate(model: model, device: device, contextWindow: 16384)

        // afterModel = 22.8 (constant); kv scales 1.0 → 2.0.
        // 22.8 / 1.0 = 22; 22.8 / 2.0 = 11.4 → 11.
        #expect(r8k.maxConcurrentRequests == 22)
        #expect(r16k.maxConcurrentRequests == 11)
    }

    /// When model alone overflows, the `afterModelLoaded ≤ 0` guard zeros maxConcurrent
    /// rather than producing a negative or nonsensical count.
    @Test("Negative remainder → maxConcurrent = 0 (guard)")
    func maxConcurrentGuardOnNegativeRemainder() {
        let model = Self.estimateModel(fileSizeGB: 100.0)
        let device = Self.iPhoneDevice(memoryGB: 8)
        let result = CalculatorEngine.calculate(model: model, device: device, contextWindow: 8192)

        #expect(result.maxConcurrentRequests == 0)
    }

    // MARK: - Memory accounting

    /// kvCachePerRequestGB ≥ 0 invariant (the result clamps with max(0, kv)).
    @Test("kvCachePerRequestGB never negative")
    func kvNeverNegative() {
        // Estimate at ctx=0 produces 0; locking the clamp behavior anyway.
        let model = Self.estimateModel(fileSizeGB: 4.0)
        let device = Self.macDevice(memoryGB: 64)
        let result = CalculatorEngine.calculate(model: model, device: device, contextWindow: 0)
        #expect(result.kvCachePerRequestGB >= 0)
    }

    /// availableAfterModelGB is clamped to ≥ 0 even when the model alone overflows.
    @Test("availableAfterModelGB clamps to ≥ 0 when model overflows")
    func availableAfterModelClampsToZero() {
        let model = Self.estimateModel(fileSizeGB: 100.0)
        let device = Self.iPhoneDevice(memoryGB: 8)
        let result = CalculatorEngine.calculate(model: model, device: device, contextWindow: 8192)

        #expect(result.availableAfterModelGB >= 0)
    }
}
