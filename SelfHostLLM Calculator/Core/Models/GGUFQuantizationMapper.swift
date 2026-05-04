//
//  GGUFQuantizationMapper.swift
//  LLM Calculator
//
//  Maps GGUF quantization labels (from filenames) to the app's Quantization enum.
//
//  GGUF filenames follow the pattern: model-name.QUANT.gguf
//  e.g. llama-2-7b.Q4_K_M.gguf, mistral-7b.Q8_0.gguf, phi-4.F16.gguf
//
//  Created by m.b.kaufman on 06/04/2026.
//

import Foundation

enum GGUFQuantizationMapper {

    // MARK: - Label Extraction

    /// Extracts the quantization label from a GGUF filename.
    /// Returns "GGUF" as a fallback if no known label is found.
    ///
    /// Examples:
    ///   "llama-2-7b.Q4_K_M.gguf"  → "Q4_K_M"
    ///   "model-F16.gguf"           → "F16"
    ///   "phi-4.IQ4_XS.gguf"        → "IQ4_XS"
    static func extractQuantLabel(from filename: String) -> String {
        // Strip the .gguf extension
        let base = filename
            .replacingOccurrences(of: ".gguf", with: "", options: .caseInsensitive)

        // Walk the dot-separated components from the right, return the first
        // component that looks like a known quant label.
        let components = base.components(separatedBy: ".")
        for component in components.reversed() {
            if looksLikeQuantLabel(component) {
                return component.uppercased()
            }
        }

        // Fallback: also try dash-separated last component
        if let last = base.components(separatedBy: "-").last,
           looksLikeQuantLabel(last) {
            return last.uppercased()
        }

        return "GGUF"
    }

    /// Returns true if the string looks like a GGUF quantization label.
    private static func looksLikeQuantLabel(_ s: String) -> Bool {
        let upper = s.uppercased()
        // Known prefixes for GGUF quant labels
        let prefixes = ["Q2", "Q3", "Q4", "Q5", "Q6", "Q8",
                        "IQ1", "IQ2", "IQ3", "IQ4",
                        "F16", "F32", "BF16", "FP16", "FP32"]
        return prefixes.contains { upper.hasPrefix($0) }
    }

    // MARK: - Quantization Mapping

    /// Maps a GGUF quant label to the closest app Quantization level.
    ///
    /// Mapping rationale:
    ///   FP precision (F16/F32/BF16)  →  .fp16  (2 bytes/param)
    ///   8-bit (Q8_*)                 →  .int8  (1 byte/param)
    ///   3–6 bit (Q2–Q6, IQ3–IQ4)    →  .int4  (0.5 bytes/param)
    ///   Sub-3 bit (IQ1, IQ2)         →  .mxfp4 (extreme compression)
    static func mapToQuantization(_ label: String) -> Quantization {
        let upper = label.uppercased()

        // Full-precision
        if upper.hasPrefix("F16") || upper.hasPrefix("FP16") ||
           upper.hasPrefix("F32") || upper.hasPrefix("FP32") ||
           upper.hasPrefix("BF16") {
            return .fp16
        }

        // 8-bit
        if upper.hasPrefix("Q8") {
            return .int8
        }

        // Extreme compression — sub-3-bit imatrix quants
        if upper.hasPrefix("IQ1") || upper.hasPrefix("IQ2") {
            return .mxfp4
        }

        // 3–6 bit and IQ3/IQ4 — map to int4 bucket
        if upper.hasPrefix("Q2") || upper.hasPrefix("Q3") ||
           upper.hasPrefix("Q4") || upper.hasPrefix("Q5") ||
           upper.hasPrefix("Q6") || upper.hasPrefix("IQ3") ||
           upper.hasPrefix("IQ4") {
            return .int4
        }

        // Default fallback for unknown labels
        return .int4
    }

    // MARK: - Parameter Count Parsing

    /// Attempts to parse the parameter count (in billions) from a HF repo id or model name.
    /// Examples: "Llama-2-7B-GGUF" → 7.0, "phi-3.5-mini-3.8b" → 3.8, "70b" → 70.0
    static func parseParameterBillions(from repoId: String) -> Double? {
        let name = repoId.components(separatedBy: "/").last ?? repoId

        // Regex: find patterns like "7B", "70B", "3.8B", "1.5b", "405b"
        let pattern = #"(\d+\.?\d*)[Bb]"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }

        let range = NSRange(name.startIndex..., in: name)
        let matches = regex.matches(in: name, range: range)

        // Return the largest match (avoids matching version numbers like "2" in "v2")
        let values: [Double] = matches.compactMap { match in
            guard let range = Range(match.range(at: 1), in: name) else { return nil }
            return Double(name[range])
        }

        return values.max()
    }
}
