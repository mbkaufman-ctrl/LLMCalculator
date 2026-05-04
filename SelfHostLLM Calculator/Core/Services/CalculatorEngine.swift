//
//  CalculatorEngine.swift
//  LLM Calculator
//
//  File-size-based LLM memory calculator.
//  Model memory = GGUF file size (no parameter formula needed).
//
//  Created by m.b.kaufman on 19/01/2026.
//

import Foundation

/// Core calculation engine — model memory IS the GGUF file size.
struct CalculatorEngine: Sendable {

    // MARK: - Main Calculation

    /// Calculate memory requirements and compatibility for a specific GGUF file on a device.
    ///
    /// - modelMemoryGB  = file size (weights are fully loaded into unified memory)
    /// - kvCacheGB      = exact from GGUF header metadata (if downloaded), otherwise estimated
    /// - systemOverhead = device.frameworkOverheadGB (OS + inference framework)
    /// - status         = percentage-based traffic-light (green <80%, orange 80-100%, red >100%)
    static func calculate(
        model: AIModel,
        device: AppleDevice,
        contextWindow: Int
    ) -> CalculationResult {

        // Guard: if file size is unknown, we can't calculate compatibility
        if model.fileSizeBytes <= 0 {
            return CalculationResult(
                status: .unknownSize,
                modelMemoryGB: 0,
                kvCachePerRequestGB: 0,
                availableAfterModelGB: device.availableForInferenceGB,
                systemOverheadGB: device.frameworkOverheadGB,
                maxConcurrentRequests: 0,
                contextWindow: contextWindow,
                quantLabel: model.quantLabel
            )
        }

        // Step 1: Model weights memory = file size
        let modelMemoryGB = model.fileSizeGB

        // Step 2: KV cache
        let kvCacheGB: Double
        if let exact = model.ggufMetadata?.kvCacheGB(contextWindow: contextWindow) {
            kvCacheGB = exact
        } else {
            // Estimate: fraction of file size scaled to context window at 8K baseline
            let fraction = kvCacheFraction(for: model.mappedQuantization)
            kvCacheGB = modelMemoryGB * fraction * (Double(contextWindow) / 8192.0)
        }

        // Step 3: System overhead (OS + inference framework reserved by device category)
        let systemOverhead = device.frameworkOverheadGB

        // Step 4: Available memory after loading the model
        let totalAvailable = device.availableForInferenceGB
        let afterModelLoaded = totalAvailable - modelMemoryGB - systemOverhead

        // Step 5: Max concurrent requests that fit in remaining memory
        let maxConcurrent: Int
        if afterModelLoaded <= 0 || kvCacheGB <= 0 {
            maxConcurrent = 0
        } else {
            maxConcurrent = Int(afterModelLoaded / kvCacheGB)
        }

        // Step 6: Traffic-light status based on total memory usage percentage
        let totalUsed = modelMemoryGB + kvCacheGB + systemOverhead
        let usageRatio = totalAvailable > 0 ? totalUsed / totalAvailable : 1.0
        let status: CompatibilityStatus
        if modelMemoryGB > totalAvailable {
            status = .impossible
        } else if usageRatio >= 1.0 {
            status = .impossible
        } else if usageRatio >= 0.80 {
            status = .marginal
        } else {
            status = .optimal
        }

        return CalculationResult(
            status: status,
            modelMemoryGB: modelMemoryGB,
            kvCachePerRequestGB: max(0, kvCacheGB),
            availableAfterModelGB: max(0, afterModelLoaded),
            systemOverheadGB: systemOverhead,
            maxConcurrentRequests: maxConcurrent,
            contextWindow: contextWindow,
            quantLabel: model.quantLabel
        )
    }

    // MARK: - File Selection

    /// Find the best GGUF file that fits on the device (highest quality = largest file that runs).
    static func findBestFile(
        from files: [AIModel],
        device: AppleDevice,
        contextWindow: Int
    ) -> AIModel? {
        // Sort largest file first (largest = highest quality)
        let sorted = files.sorted { $0.fileSizeGB > $1.fileSizeGB }
        return sorted.first { file in
            let status = calculate(model: file, device: device, contextWindow: contextWindow).status
            return status == .optimal || status == .marginal
        }
    }

    /// Filter models to those compatible (optimal or marginal) with a device.
    static func compatibleModels(
        from models: [AIModel],
        device: AppleDevice,
        contextWindow: Int = 8192
    ) -> [AIModel] {
        models.filter { model in
            calculate(model: model, device: device, contextWindow: contextWindow).status.canRun
        }
    }

    // MARK: - KV Cache Estimation

    /// KV cache as fraction of model file size at 8 K context (conservative estimates).
    /// Scales linearly with context window. Used only when GGUF header metadata unavailable.
    private static func kvCacheFraction(for quantization: Quantization) -> Double {
        switch quantization {
        case .fp16:  return 0.25  // Larger fraction — FP16 weights imply larger architectures
        case .int8:  return 0.22
        case .int4:  return 0.20
        case .mxfp4: return 0.15
        }
    }
}

// MARK: - Context Window Presets

extension CalculatorEngine {

    enum ContextPreset: Int, CaseIterable, Identifiable {
        case tokens2k  = 2048
        case tokens4k  = 4096
        case tokens8k  = 8192
        case tokens16k = 16384
        case tokens32k = 32768
        case tokens64k = 65536
        case tokens128k = 131072

        var id: Int { rawValue }

        var displayName: String {
            let k = rawValue / 1024
            return "\(k)K"
        }

        var tokenCount: Int { rawValue }
    }
}
