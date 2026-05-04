//
//  Measurement+Memory.swift
//  LLM Calculator
//
//  Apple-native memory formatting utilities
//
//  Created by m.b.kaufman on 19/01/2026.
//

import Foundation

// MARK: - Memory Formatting

extension Double {
    
    /// Format as memory size (GB/MB)
    var formattedAsMemory: String {
        if self >= 1 {
            return String(format: "%.1f GB", self)
        } else if self >= 0.001 {
            return String(format: "%.0f MB", self * 1024)
        } else {
            return String(format: "%.0f KB", self * 1024 * 1024)
        }
    }
    
    /// Format as compact memory (e.g., "64GB")
    var compactMemory: String {
        if self >= 1 {
            if self.truncatingRemainder(dividingBy: 1) == 0 {
                return String(format: "%.0fGB", self)
            }
            return String(format: "%.1fGB", self)
        } else {
            return String(format: "%.0fMB", self * 1024)
        }
    }
}

// MARK: - Parameter Formatting

extension Double {
    
    /// Format as parameter count (B/M/T)
    var formattedAsParameters: String {
        if self >= 1000 {
            return String(format: "%.1fT", self / 1000)
        } else if self >= 1 {
            if self.truncatingRemainder(dividingBy: 1) == 0 {
                return String(format: "%.0fB", self)
            }
            return String(format: "%.1fB", self)
        } else {
            return String(format: "%.0fM", self * 1000)
        }
    }
}

// MARK: - Token Formatting

extension Int {
    
    /// Format as token count (K/M)
    var formattedAsTokens: String {
        if self >= 1_000_000 {
            return String(format: "%.1fM", Double(self) / 1_000_000)
        } else if self >= 1000 {
            let k = Double(self) / 1000
            if k.truncatingRemainder(dividingBy: 1) == 0 {
                return String(format: "%.0fK", k)
            }
            return String(format: "%.1fK", k)
        } else {
            return "\(self)"
        }
    }
}

// MARK: - Byte Conversion

extension UInt64 {
    
    /// Convert bytes to gigabytes
    var bytesToGB: Double {
        Double(self) / 1_073_741_824
    }
    
    /// Convert bytes to formatted string
    var formattedAsBytes: String {
        let formatter = ByteCountFormatter()
        formatter.allowedUnits = [.useGB, .useMB]
        formatter.countStyle = .memory
        return formatter.string(fromByteCount: Int64(self))
    }
}

// MARK: - Date Formatting

extension Date {
    
    /// Relative time description (e.g., "2 hours ago")
    var relativeDescription: String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .full
        return formatter.localizedString(for: self, relativeTo: Date())
    }
    
    /// Short date format
    var shortFormat: String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .none
        return formatter.string(from: self)
    }
}
