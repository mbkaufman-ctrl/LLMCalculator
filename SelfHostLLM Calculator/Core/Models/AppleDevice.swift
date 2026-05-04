//
//  AppleDevice.swift
//  LLM Calculator
//
//  Created by m.b.kaufman on 19/01/2026.
//

import Foundation

/// Device category for UI grouping and memory calculations
enum DeviceCategory: String, Codable, Sendable, CaseIterable {
    case mac = "Mac"
    case iPad = "iPad"
    case iPhone = "iPhone"

    /// System memory reserved ratio (OS, display, background apps)
    var systemReserveRatio: Double {
        switch self {
        case .mac: return 0.20      // 20% reserved on Mac
        case .iPad: return 0.35     // 35% reserved on iPad
        case .iPhone: return 0.40   // 40% reserved on iPhone
        }
    }

    /// SF Symbol for this category
    var symbolName: String {
        switch self {
        case .mac: return "desktopcomputer"
        case .iPad: return "ipad"
        case .iPhone: return "iphone"
        }
    }
}

/// Represents the current device with OS-reported hardware specifications.
/// No chip identification or lookup tables — just device name, RAM, and category.
struct AppleDevice: Identifiable, Hashable, Sendable {
    let id: String
    let displayName: String             // OS-reported name, e.g. "MacBook Pro", "iPhone"
    let unifiedMemoryGB: Int            // Total unified memory from OS
    let category: DeviceCategory

    // MARK: - Computed Properties

    /// Memory available for ML inference after system reservation
    var availableForInferenceGB: Double {
        Double(unifiedMemoryGB) * (1.0 - category.systemReserveRatio)
    }

    /// Framework overhead (llama.cpp, MLX, etc.)
    var frameworkOverheadGB: Double {
        switch category {
        case .mac: return 2.0
        case .iPad: return 1.5
        case .iPhone: return 1.0
        }
    }

    /// Net memory available after system + framework overhead
    var netAvailableMemoryGB: Double {
        max(0, availableForInferenceGB - frameworkOverheadGB)
    }

    /// Compact label: "iPhone (8GB)" or "MacBook Pro (64GB)"
    var shortName: String {
        "\(displayName) (\(unifiedMemoryGB)GB)"
    }

    // MARK: - Hashable

    func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }

    static func == (lhs: AppleDevice, rhs: AppleDevice) -> Bool {
        lhs.id == rhs.id
    }

    // MARK: - Fallback

    /// Fallback device when detection fails — uses RAM only
    static func fallback(memoryGB: Int, category: DeviceCategory) -> AppleDevice {
        AppleDevice(
            id: "detected_\(category.rawValue.lowercased())_\(memoryGB)",
            displayName: "This Device",
            unifiedMemoryGB: memoryGB,
            category: category
        )
    }

    /// Sample device for SwiftUI previews
    static let sample = AppleDevice(
        id: "sample_mac_64",
        displayName: "Mac",
        unifiedMemoryGB: 64,
        category: .mac
    )
}
