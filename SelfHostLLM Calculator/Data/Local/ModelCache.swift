// MARK: - DISABLED FOR V1.0 — SwiftData cache/preferences parked for future release. Re-enable when ready.
/*
//
//  ModelCache.swift
//  LLM Calculator
//
//  SwiftData cache for AI models (offline-first storage)
//
//  Created by m.b.kaufman on 19/01/2026.
//

import Foundation
import SwiftData
import Combine

// MARK: - Cached Model (SwiftData)

/// SwiftData model for caching AI model data locally
@Model
final class CachedAIModel {
    @Attribute(.unique) var modelID: String
    var name: String
    var family: String
    var totalParametersBillions: Double
    var activeParametersBillions: Double?
    var architectureRaw: String
    var supportedQuantizationsRaw: [String]
    var defaultContextWindow: Int
    var maxContextWindow: Int
    var releaseDate: Date?
    var sourceURLString: String?
    var modelDescription: String?
    var lastUpdated: Date
    
    init(from model: AIModel) {
        self.modelID = model.id.uuidString
        self.name = model.name
        self.family = model.family
        self.totalParametersBillions = model.totalParametersBillions
        self.activeParametersBillions = model.activeParametersBillions
        self.architectureRaw = model.architecture.rawValue
        self.supportedQuantizationsRaw = model.supportedQuantizations.map(\.rawValue)
        self.defaultContextWindow = model.defaultContextWindow
        self.maxContextWindow = model.maxContextWindow
        self.releaseDate = model.releaseDate
        self.sourceURLString = model.sourceURL?.absoluteString
        self.modelDescription = model.description
        self.lastUpdated = Date()
    }
    
    /// Convert back to AIModel
    func toAIModel() -> AIModel {
        let architecture = ModelArchitecture(rawValue: architectureRaw) ?? .dense
        let quantizations = supportedQuantizationsRaw.compactMap { Quantization(rawValue: $0) }
        
        return AIModel(
            id: UUID(uuidString: modelID) ?? UUID(),
            name: name,
            family: family,
            totalParametersBillions: totalParametersBillions,
            activeParametersBillions: activeParametersBillions,
            architecture: architecture,
            supportedQuantizations: quantizations.isEmpty ? Quantization.allCases : quantizations,
            defaultContextWindow: defaultContextWindow,
            maxContextWindow: maxContextWindow,
            releaseDate: releaseDate,
            sourceURL: sourceURLString.flatMap { URL(string: $0) },
            description: modelDescription
        )
    }
    
    /// Update from AIModel
    func update(from model: AIModel) {
        self.name = model.name
        self.family = model.family
        self.totalParametersBillions = model.totalParametersBillions
        self.activeParametersBillions = model.activeParametersBillions
        self.architectureRaw = model.architecture.rawValue
        self.supportedQuantizationsRaw = model.supportedQuantizations.map(\.rawValue)
        self.defaultContextWindow = model.defaultContextWindow
        self.maxContextWindow = model.maxContextWindow
        self.releaseDate = model.releaseDate
        self.sourceURLString = model.sourceURL?.absoluteString
        self.modelDescription = model.description
        self.lastUpdated = Date()
    }
}

// MARK: - Model Cache Service

/// Service for managing local model cache using SwiftData
@MainActor
final class ModelCacheService: ObservableObject {
    
    private var modelContext: ModelContext?
    
    static let shared = ModelCacheService()
    
    private init() {}
    
    /// Initialize with a model container
    func configure(with container: ModelContainer) {
        self.modelContext = container.mainContext
    }
    
    /// Save models to cache
    func cacheModels(_ models: [AIModel]) async throws {
        guard let context = modelContext else { return }
        
        for model in models {
            // Check if model already exists
            let descriptor = FetchDescriptor<CachedAIModel>(
                predicate: #Predicate { $0.modelID == model.id.uuidString }
            )
            
            let existing = try context.fetch(descriptor)
            
            if let cached = existing.first {
                // Update existing
                cached.update(from: model)
            } else {
                // Insert new
                let cached = CachedAIModel(from: model)
                context.insert(cached)
            }
        }
        
        try context.save()
    }
    
    /// Load all cached models
    func loadCachedModels() async throws -> [AIModel] {
        guard let context = modelContext else { return [] }
        
        let descriptor = FetchDescriptor<CachedAIModel>(
            sortBy: [SortDescriptor(\.name)]
        )
        
        let cached = try context.fetch(descriptor)
        return cached.map { $0.toAIModel() }
    }
    
    /// Check if cache has data
    func hasCachedData() async -> Bool {
        guard let context = modelContext else { return false }
        
        let descriptor = FetchDescriptor<CachedAIModel>()
        let count = (try? context.fetchCount(descriptor)) ?? 0
        return count > 0
    }
    
    /// Clear all cached models
    func clearCache() async throws {
        guard let context = modelContext else { return }
        
        try context.delete(model: CachedAIModel.self)
        try context.save()
    }
    
    /// Get cache age (last update time)
    func cacheAge() async -> Date? {
        guard let context = modelContext else { return nil }
        
        let descriptor = FetchDescriptor<CachedAIModel>(
            sortBy: [SortDescriptor(\.lastUpdated, order: .reverse)]
        )
        
        guard let newest = try? context.fetch(descriptor).first else { return nil }
        return newest.lastUpdated
    }
}

// MARK: - User Preferences Cache

/// SwiftData model for user preferences
@Model
final class UserPreferences {
    @Attribute(.unique) var id: String = "default"
    var lastSelectedDeviceID: String?
    var lastSelectedModelID: String?
    var defaultQuantizationRaw: String
    var defaultContextWindow: Int
    var lastUpdated: Date
    
    init() {
        self.defaultQuantizationRaw = Quantization.int4.rawValue
        self.defaultContextWindow = 8192
        self.lastUpdated = Date()
    }
}

// MARK: - Preferences Service

@MainActor
final class PreferencesService: ObservableObject {
    
    private var modelContext: ModelContext?
    
    static let shared = PreferencesService()
    
    private init() {}
    
    func configure(with container: ModelContainer) {
        self.modelContext = container.mainContext
    }
    
    func loadPreferences() async -> UserPreferences {
        guard let context = modelContext else { return UserPreferences() }
        
        let descriptor = FetchDescriptor<UserPreferences>()
        
        if let existing = try? context.fetch(descriptor).first {
            return existing
        }
        
        // Create default preferences
        let prefs = UserPreferences()
        context.insert(prefs)
        try? context.save()
        return prefs
    }
    
    func savePreferences(_ prefs: UserPreferences) async {
        guard let context = modelContext else { return }
        prefs.lastUpdated = Date()
        try? context.save()
    }
}
*/
