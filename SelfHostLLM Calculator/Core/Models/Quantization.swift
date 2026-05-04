//
//  Quantization.swift
//  LLM Calculator
//
//  Created by m.b.kaufman on 19/01/2026.
//

import Foundation

/// Represents different quantization levels for LLM models
/// Lower precision = smaller memory footprint but potentially reduced quality
enum Quantization: String, CaseIterable, Identifiable, Codable, Sendable {
    case fp16 = "FP16"
    case int8 = "INT8"
    case int4 = "INT4"
    case mxfp4 = "MXFP4"
    
    var id: String { rawValue }
    
    /// Bytes required per model parameter at this quantization level
    var bytesPerParameter: Double {
        switch self {
        case .fp16: return 2.0      // 16 bits = 2 bytes
        case .int8: return 1.0      // 8 bits = 1 byte
        case .int4: return 0.5      // 4 bits = 0.5 bytes
        case .mxfp4: return 0.55    // Microscaling FP4 with slight overhead
        }
    }
    
    /// Human-readable display name
    var displayName: String {
        switch self {
        case .fp16: return "Full Precision (FP16)"
        case .int8: return "8-bit Quantized"
        case .int4: return "4-bit Quantized"
        case .mxfp4: return "Extreme (MXFP4)"
        }
    }
    
    /// Short description of the quantization trade-offs
    var description: String {
        switch self {
        case .fp16:
            return "Best quality, highest memory usage"
        case .int8:
            return "Good balance of quality and memory"
        case .int4:
            return "Reduced quality, much lower memory"
        case .mxfp4:
            return "Experimental, maximum compression"
        }
    }
    
    /// SF Symbol name for this quantization level
    var symbolName: String {
        switch self {
        case .fp16: return "gauge.with.dots.needle.100percent"
        case .int8: return "gauge.with.dots.needle.67percent"
        case .int4: return "gauge.with.dots.needle.33percent"
        case .mxfp4: return "gauge.with.dots.needle.0percent"
        }
    }
}
