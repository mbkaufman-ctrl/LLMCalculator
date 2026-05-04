//
//  HardwareDetector.swift
//  LLM Calculator
//
//  Detects hardware specifications using OS-reported values only.
//  No chip identification, no lookup tables — just device name, RAM, and category.
//
//  Created by m.b.kaufman on 19/01/2026.
//

import Foundation
import Combine

#if os(macOS)
import IOKit
#endif

#if os(iOS)
import UIKit
#endif

/// Service for detecting current device hardware specifications
@MainActor
final class HardwareDetector: ObservableObject {

    // MARK: - Published Properties

    @Published private(set) var detectedDevice: AppleDevice?
    @Published private(set) var isDetecting = false
    @Published private(set) var detectionError: String?

    // MARK: - Singleton

    static let shared = HardwareDetector()

    private init() {}

    // MARK: - Detection

    /// Detect the current device's hardware
    func detect() async {
        isDetecting = true
        detectionError = nil

        let memoryGB = systemMemoryGB
        let category = detectCategory()
        let name = detectDeviceName()

        detectedDevice = AppleDevice(
            id: "detected_\(category.rawValue.lowercased())_\(memoryGB)",
            displayName: name,
            unifiedMemoryGB: memoryGB,
            category: category
        )

        isDetecting = false
    }

    /// Get system memory in gigabytes
    var systemMemoryGB: Int {
        let bytes = ProcessInfo.processInfo.physicalMemory
        return Int(bytes / 1_073_741_824)
    }

    // MARK: - Private Detection Logic

    private func detectCategory() -> DeviceCategory {
        #if os(macOS)
        return .mac
        #elseif os(iOS)
        if UIDevice.current.userInterfaceIdiom == .pad {
            return .iPad
        }
        return .iPhone
        #else
        return .mac
        #endif
    }

    /// Returns the OS-reported device name.
    /// macOS: Host.current().localizedName (e.g., "MacBook Pro")
    /// iOS: UIDevice.current.model (e.g., "iPhone", "iPad")
    private func detectDeviceName() -> String {
        #if os(macOS)
        let name = Host.current().localizedName
        // localizedName can be nil or return the user's custom computer name (e.g., "John's MacBook Pro").
        // That's fine for display — it's what the user expects to see.
        if let name, !name.isEmpty {
            return name
        }
        return "Mac"
        #elseif os(iOS)
        let model = UIDevice.current.model  // "iPhone", "iPad", "iPod touch"
        return model.isEmpty ? detectCategory().rawValue : model
        #else
        return "Mac"
        #endif
    }
}

// MARK: - System Information Helpers

extension HardwareDetector {

    /// Get detailed system info for debugging
    var systemInfo: [String: String] {
        var info: [String: String] = [:]

        info["Physical Memory"] = "\(systemMemoryGB) GB"

        #if os(macOS)
        info["OS"] = "macOS \(ProcessInfo.processInfo.operatingSystemVersionString)"
        #elseif os(iOS)
        info["OS"] = "iOS \(ProcessInfo.processInfo.operatingSystemVersionString)"
        #endif

        info["Processor Count"] = "\(ProcessInfo.processInfo.processorCount)"
        info["Active Processor Count"] = "\(ProcessInfo.processInfo.activeProcessorCount)"

        return info
    }

    /// Check if the device has enough memory for any LLM
    var hasMinimumMemoryForLLM: Bool {
        systemMemoryGB >= 8
    }
}

// MARK: - Thermal State Monitoring

#if os(macOS) || os(iOS)
extension HardwareDetector {

    /// Current thermal state of the device
    var thermalState: ProcessInfo.ThermalState {
        ProcessInfo.processInfo.thermalState
    }

    /// Human-readable thermal state description
    var thermalStateDescription: String {
        switch thermalState {
        case .nominal:
            return "Normal"
        case .fair:
            return "Slightly Elevated"
        case .serious:
            return "High (Performance may be reduced)"
        case .critical:
            return "Critical (Performance limited)"
        @unknown default:
            return "Unknown"
        }
    }

    /// Whether thermal conditions may affect LLM performance
    var isThermallyThrottled: Bool {
        thermalState == .serious || thermalState == .critical
    }
}
#endif
