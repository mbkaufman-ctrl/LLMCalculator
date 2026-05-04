// MARK: - DISABLED FOR V1.0 — CloudKit/Sync parked for future release. Re-enable when ready.
/*
//
//  CloudKitService.swift
//  LLM Calculator
//
//  CloudKit integration for syncing AI model database
//
//  Created by m.b.kaufman on 19/01/2026.
//

import Foundation
import CloudKit
import Combine

// MARK: - CloudKit Record Types

extension CKRecord.RecordType {
    static let aiModel = "AIModel"
}

// MARK: - CloudKit Field Keys

enum AIModelRecordKeys: String {
    case modelID
    case name
    case family
    case totalParametersBillions
    case activeParametersBillions
    case architecture
    case supportedQuantizations
    case defaultContextWindow
    case maxContextWindow
    case releaseDate
    case sourceURL
    case description
    case lastModified
}

// MARK: - CloudKit Service

/// Service for syncing AI models with CloudKit public database
@MainActor
final class CloudKitService: ObservableObject {
    
    // MARK: - Published State
    
    @Published private(set) var isSyncing = false
    @Published private(set) var lastSyncDate: Date?
    @Published private(set) var syncError: String?
    @Published private(set) var isCloudAvailable = false
    
    // MARK: - Private Properties
    
    private let container: CKContainer
    private let publicDatabase: CKDatabase
    
    // MARK: - Singleton
    
    static let shared = CloudKitService()
    
    private init() {
        // Use default container - configure in Xcode with your container ID
        self.container = CKContainer.default()
        self.publicDatabase = container.publicCloudDatabase
    }
    
    // MARK: - Account Status
    
    /// Check if CloudKit is available
    func checkAccountStatus() async {
        do {
            let status = try await container.accountStatus()
            isCloudAvailable = (status == .available)
        } catch {
            isCloudAvailable = false
            syncError = "CloudKit unavailable: \(error.localizedDescription)"
        }
    }
    
    // MARK: - Fetch Models
    
    /// Fetch all AI models from CloudKit public database
    func fetchModels() async throws -> [AIModel] {
        guard isCloudAvailable else {
            throw CloudKitError.notAvailable
        }
        
        isSyncing = true
        syncError = nil
        
        defer { isSyncing = false }
        
        let query = CKQuery(
            recordType: .aiModel,
            predicate: NSPredicate(value: true)
        )
        query.sortDescriptors = [
            NSSortDescriptor(key: AIModelRecordKeys.name.rawValue, ascending: true)
        ]
        
        var allModels: [AIModel] = []
        var cursor: CKQueryOperation.Cursor?
        
        repeat {
            let result: (matchResults: [(CKRecord.ID, Result<CKRecord, any Error>)], queryCursor: CKQueryOperation.Cursor?)
            
            if let existingCursor = cursor {
                result = try await publicDatabase.records(continuingMatchFrom: existingCursor)
            } else {
                result = try await publicDatabase.records(matching: query)
            }
            
            for (_, recordResult) in result.matchResults {
                if case .success(let record) = recordResult,
                   let model = AIModel(from: record) {
                    allModels.append(model)
                }
            }
            
            cursor = result.queryCursor
            
        } while cursor != nil
        
        lastSyncDate = Date()
        return allModels
    }
    
    /// Fetch models modified since a specific date
    func fetchModelsModifiedSince(_ date: Date) async throws -> [AIModel] {
        guard isCloudAvailable else {
            throw CloudKitError.notAvailable
        }
        
        isSyncing = true
        defer { isSyncing = false }
        
        let predicate = NSPredicate(
            format: "%K > %@",
            AIModelRecordKeys.lastModified.rawValue,
            date as CVarArg
        )
        
        let query = CKQuery(recordType: .aiModel, predicate: predicate)
        
        let (matchResults, _) = try await publicDatabase.records(matching: query)
        
        var models: [AIModel] = []
        for (_, recordResult) in matchResults {
            if case .success(let record) = recordResult,
               let model = AIModel(from: record) {
                models.append(model)
            }
        }
        
        lastSyncDate = Date()
        return models
    }
    
    // MARK: - Subscription (for future push updates)
    
    /// Subscribe to model changes (for future real-time updates)
    func subscribeToModelChanges() async throws {
        guard isCloudAvailable else { return }
        
        let subscription = CKQuerySubscription(
            recordType: .aiModel,
            predicate: NSPredicate(value: true),
            subscriptionID: "model-changes",
            options: [.firesOnRecordCreation, .firesOnRecordUpdate]
        )
        
        let notification = CKSubscription.NotificationInfo()
        notification.shouldSendContentAvailable = true
        subscription.notificationInfo = notification
        
        try await publicDatabase.save(subscription)
    }
}

// MARK: - CloudKit Errors

enum CloudKitError: LocalizedError {
    case notAvailable
    case recordConversionFailed
    case fetchFailed(Error)
    
    var errorDescription: String? {
        switch self {
        case .notAvailable:
            return "CloudKit is not available. Please sign in to iCloud."
        case .recordConversionFailed:
            return "Failed to convert CloudKit record to model."
        case .fetchFailed(let error):
            return "Failed to fetch from CloudKit: \(error.localizedDescription)"
        }
    }
}

// MARK: - AIModel CloudKit Extension

extension AIModel {
    
    /// Initialize from CloudKit record
    init?(from record: CKRecord) {
        guard
            let modelID = record[AIModelRecordKeys.modelID.rawValue] as? String,
            let name = record[AIModelRecordKeys.name.rawValue] as? String,
            let family = record[AIModelRecordKeys.family.rawValue] as? String,
            let totalParams = record[AIModelRecordKeys.totalParametersBillions.rawValue] as? Double,
            let archString = record[AIModelRecordKeys.architecture.rawValue] as? String,
            let quantStrings = record[AIModelRecordKeys.supportedQuantizations.rawValue] as? [String],
            let defaultContext = record[AIModelRecordKeys.defaultContextWindow.rawValue] as? Int,
            let maxContext = record[AIModelRecordKeys.maxContextWindow.rawValue] as? Int
        else {
            return nil
        }
        
        let activeParams = record[AIModelRecordKeys.activeParametersBillions.rawValue] as? Double
        let architecture = ModelArchitecture(rawValue: archString) ?? .dense
        let quantizations = quantStrings.compactMap { Quantization(rawValue: $0) }
        let releaseDate = record[AIModelRecordKeys.releaseDate.rawValue] as? Date
        let sourceURLString = record[AIModelRecordKeys.sourceURL.rawValue] as? String
        let description = record[AIModelRecordKeys.description.rawValue] as? String
        
        self.init(
            id: UUID(uuidString: modelID) ?? UUID(),
            name: name,
            family: family,
            totalParametersBillions: totalParams,
            activeParametersBillions: activeParams,
            architecture: architecture,
            supportedQuantizations: quantizations.isEmpty ? Quantization.allCases : quantizations,
            defaultContextWindow: defaultContext,
            maxContextWindow: maxContext,
            releaseDate: releaseDate,
            sourceURL: sourceURLString.flatMap { URL(string: $0) },
            description: description
        )
    }
    
    /// Convert to CloudKit record
    func toRecord() -> CKRecord {
        let recordID = CKRecord.ID(recordName: id.uuidString)
        let record = CKRecord(recordType: .aiModel, recordID: recordID)
        
        record[AIModelRecordKeys.modelID.rawValue] = id.uuidString
        record[AIModelRecordKeys.name.rawValue] = name
        record[AIModelRecordKeys.family.rawValue] = family
        record[AIModelRecordKeys.totalParametersBillions.rawValue] = totalParametersBillions
        record[AIModelRecordKeys.activeParametersBillions.rawValue] = activeParametersBillions
        record[AIModelRecordKeys.architecture.rawValue] = architecture.rawValue
        record[AIModelRecordKeys.supportedQuantizations.rawValue] = supportedQuantizations.map(\.rawValue)
        record[AIModelRecordKeys.defaultContextWindow.rawValue] = defaultContextWindow
        record[AIModelRecordKeys.maxContextWindow.rawValue] = maxContextWindow
        record[AIModelRecordKeys.releaseDate.rawValue] = releaseDate
        record[AIModelRecordKeys.sourceURL.rawValue] = sourceURL?.absoluteString
        record[AIModelRecordKeys.description.rawValue] = description
        record[AIModelRecordKeys.lastModified.rawValue] = Date()
        
        return record
    }
}

// MARK: - Sync Strategy

/// Manages the sync strategy between local cache and CloudKit
@MainActor
final class SyncManager: ObservableObject {
    
    @Published private(set) var syncStatus: SyncStatus = .idle
    
    enum SyncStatus {
        case idle
        case syncing
        case completed(Date)
        case failed(String)
    }
    
    private let cloudKit = CloudKitService.shared
    private let cache = ModelCacheService.shared
    private let repository = ModelRepository.shared
    
    static let shared = SyncManager()
    
    private init() {}
    
    /// Perform full sync: load from cache first, then fetch from CloudKit
    func performSync() async {
        syncStatus = .syncing
        
        // Step 1: Check CloudKit availability
        await cloudKit.checkAccountStatus()
        
        guard cloudKit.isCloudAvailable else {
            // Offline mode - just use cached/bundled data
            syncStatus = .completed(Date())
            return
        }
        
        // Step 2: Try to fetch from CloudKit
        do {
            let cloudModels = try await cloudKit.fetchModels()
            
            if !cloudModels.isEmpty {
                // Step 3: Update local cache
                try await cache.cacheModels(cloudModels)
                
                // Step 4: Reload repository
                await repository.loadModels()
            }
            
            syncStatus = .completed(Date())
            
        } catch {
            // Sync failed - app will use cached/bundled data
            syncStatus = .failed(error.localizedDescription)
        }
    }
    
    /// Perform incremental sync (only fetch changes)
    func performIncrementalSync() async {
        guard cloudKit.isCloudAvailable else { return }
        
        let lastSync = await cache.cacheAge() ?? Date.distantPast
        
        do {
            let updatedModels = try await cloudKit.fetchModelsModifiedSince(lastSync)
            
            if !updatedModels.isEmpty {
                try await cache.cacheModels(updatedModels)
                await repository.loadModels()
            }
        } catch {
            // Silent failure for incremental sync
            print("Incremental sync failed: \(error)")
        }
    }
}
*/
