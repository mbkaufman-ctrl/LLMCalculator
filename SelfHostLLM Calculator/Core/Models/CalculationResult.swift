//
//  CalculationResult.swift
//  LLM Calculator
//
//  Created by m.b.kaufman on 19/01/2026.
//

import Foundation
import SwiftUI

/// Traffic-light compatibility status for a model on a device
enum CompatibilityStatus: String, Sendable {
    case optimal      // Green: Plenty of RAM headroom
    case marginal     // Yellow: Works, but tight
    case impossible   // Red: Model exceeds total RAM
    case unknownSize  // Gray: File size not yet available from HF API

    var displayName: String {
        switch self {
        case .optimal:     return "Optimal"
        case .marginal:    return "Marginal"
        case .impossible:  return "Impossible"
        case .unknownSize: return "Unknown"
        }
    }

    var description: String {
        switch self {
        case .optimal:
            return "This model runs well on your device with headroom to spare"
        case .marginal:
            return "This model fits, but memory is tight — expect limited context"
        case .impossible:
            return "This model requires more memory than your device has"
        case .unknownSize:
            return "File size unavailable — download this model for an accurate calculation"
        }
    }

    /// SF Symbol for status indication (traffic-light style)
    var symbolName: String {
        switch self {
        case .optimal:     return "checkmark.circle.fill"
        case .marginal:    return "exclamationmark.triangle.fill"
        case .impossible:  return "xmark.octagon.fill"
        case .unknownSize: return "questionmark.circle.fill"
        }
    }

    /// Large traffic-light symbol for hero displays
    var trafficLightSymbol: String {
        switch self {
        case .optimal:     return "checkmark.circle.fill"
        case .marginal:    return "exclamationmark.triangle.fill"
        case .impossible:  return "hand.raised.fill"
        case .unknownSize: return "questionmark.circle.fill"
        }
    }

    /// Short actionable label
    var actionLabel: String {
        switch self {
        case .optimal:     return "Good to Go"
        case .marginal:    return "Tight Fit"
        case .impossible:  return "Won't Fit"
        case .unknownSize: return "Size Unknown"
        }
    }

    /// Primary color for status
    var color: Color {
        switch self {
        case .optimal:     return .mint
        case .marginal:    return .orange
        case .impossible:  return .red
        case .unknownSize: return .gray
        }
    }

    /// Whether the model can run at all
    var canRun: Bool {
        self == .optimal || self == .marginal
    }
}

/// Complete result of a memory calculation
struct CalculationResult: Sendable {
    // Status
    let status: CompatibilityStatus
    
    // Memory breakdown (all in GB)
    let modelMemoryGB: Double           // Memory for model weights
    let kvCachePerRequestGB: Double     // Memory per concurrent request context
    let availableAfterModelGB: Double   // Memory left after loading model
    let systemOverheadGB: Double        // Reserved for OS/framework
    
    // Capacity
    let maxConcurrentRequests: Int      // How many parallel requests possible
    
    // Input parameters (for display)
    let contextWindow: Int
    let quantLabel: String   // e.g. "Q4_K_M" — inherent to the selected GGUF file
    
    // MARK: - Computed Properties
    
    /// Total device memory used in calculation
    var totalDeviceMemoryGB: Double {
        modelMemoryGB + availableAfterModelGB + systemOverheadGB
    }
    
    /// Percentage of memory used by model weights
    var modelMemoryPercentage: Double {
        modelMemoryGB / totalDeviceMemoryGB * 100
    }
    
    /// Percentage of memory available for inference
    var availablePercentage: Double {
        availableAfterModelGB / totalDeviceMemoryGB * 100
    }
    
    /// Memory used for context at max concurrent requests
    var maxContextMemoryGB: Double {
        kvCachePerRequestGB * Double(max(1, maxConcurrentRequests))
    }
    
    /// Formatted string for model memory
    var modelMemoryFormatted: String {
        formatMemory(modelMemoryGB)
    }
    
    /// Formatted string for available memory
    var availableMemoryFormatted: String {
        formatMemory(availableAfterModelGB)
    }
    
    /// Formatted string for KV cache per request
    var kvCacheFormatted: String {
        formatMemory(kvCachePerRequestGB)
    }
    
    // MARK: - Helpers
    
    private func formatMemory(_ gb: Double) -> String {
        if gb >= 1 {
            return String(format: "%.1f GB", gb)
        } else {
            return String(format: "%.0f MB", gb * 1024)
        }
    }
}

// MARK: - Sample Results for Previews

extension CalculationResult {
    
    static let sampleCompatible = CalculationResult(
        status: .optimal,
        modelMemoryGB: 4.0,
        kvCachePerRequestGB: 0.5,
        availableAfterModelGB: 24.0,
        systemOverheadGB: 2.0,
        maxConcurrentRequests: 48,
        contextWindow: 8192,
        quantLabel: "Q4_K_M"
    )

    static let sampleMarginal = CalculationResult(
        status: .marginal,
        modelMemoryGB: 35.0,
        kvCachePerRequestGB: 1.2,
        availableAfterModelGB: 5.0,
        systemOverheadGB: 2.0,
        maxConcurrentRequests: 4,
        contextWindow: 32768,
        quantLabel: "Q8_0"
    )

    static let sampleTooLarge = CalculationResult(
        status: .impossible,
        modelMemoryGB: 140.0,
        kvCachePerRequestGB: 2.5,
        availableAfterModelGB: 0,
        systemOverheadGB: 2.0,
        maxConcurrentRequests: 0,
        contextWindow: 8192,
        quantLabel: "F16"
    )

    static let sampleUnknownSize = CalculationResult(
        status: .unknownSize,
        modelMemoryGB: 0,
        kvCachePerRequestGB: 0,
        availableAfterModelGB: 16.0,
        systemOverheadGB: 2.0,
        maxConcurrentRequests: 0,
        contextWindow: 8192,
        quantLabel: "Q4_K_M"
    )
}
