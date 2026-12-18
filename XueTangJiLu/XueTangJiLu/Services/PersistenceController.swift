//
//  PersistenceController.swift
//  XueTangJiLu
//

import Foundation
import SwiftData

/// Centralizes the schema and keeps startup recovery non-destructive.
enum PersistenceController {
    static let schema = Schema(versionedSchema: SchemaVersionsV4.self)

    static func makeContainer(syncEnabled: Bool) throws -> ModelContainer {
        let configuration = makeConfiguration(syncEnabled: syncEnabled)

        do {
            return try ModelContainer(
                for: schema,
                migrationPlan: XueTangJiLuMigrationPlan.self,
                configurations: configuration
            )
        } catch {
            // Stores created before the migration plan was wired in may still
            // be opened by SwiftData's compatible schema matching.
            return try ModelContainer(for: schema, configurations: configuration)
        }
    }

    private static func makeConfiguration(syncEnabled: Bool) -> ModelConfiguration {
        #if targetEnvironment(simulator)
        // Unsigned simulator builds do not have the production App Group entitlement.
        // Use the simulator app's local container and disable CloudKit there.
        return ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: false,
            groupContainer: .none,
            cloudKitDatabase: .none
        )
        #else
        let groupContainer: ModelConfiguration.GroupContainer = .identifier(AppConstants.appGroupID)
        return ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: false,
            groupContainer: groupContainer,
            cloudKitDatabase: syncEnabled
                ? .private(AppConstants.cloudKitContainerID)
                : .none
        )
        #endif

    }

    /// Last-resort container used only when both persistent configurations fail.
    /// Existing files are intentionally left untouched for later recovery.
    static func makeInMemoryContainer() throws -> ModelContainer {
        let configuration = ModelConfiguration(
            schema: schema,
            isStoredInMemoryOnly: true,
            groupContainer: .none,
            cloudKitDatabase: .none
        )
        return try ModelContainer(for: schema, configurations: configuration)
    }
}
