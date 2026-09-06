//
//  SchemaVersions.swift
//  XueTangJiLu
//
//  Schema 版本管理 - 用于 SwiftData 迁移
//  当前仅有一个版本，未来需要变更 schema 时在此添加新版本
//

import Foundation
import SwiftData

// MARK: - V3: 饮食照片之前的线上版本

/// Keep the pre-photo model available so an installed V3 store can migrate
/// instead of being treated as an unknown schema.
enum SchemaVersionsV3: VersionedSchema {
    static var versionIdentifier: Schema.Version = .init(3, 0, 0)

    static var models: [any PersistentModel.Type] {
        [
            UserSettings.self,
            GlucoseRecord.self,
            MedicationRecord.self,
            SchemaVersionsV3.MealRecord.self
        ]
    }

    @Model
    final class MealRecord {
        var carbLevelRawValue: String = CarbLevel.medium.rawValue
        var mealDescription: String = ""
        var timestamp: Date = Date.now
        var note: String?
        var createdAt: Date = Date.now
        var deviceIdentifier: String?

        init() {}
    }
}

// MARK: - V4: 当前版本

enum SchemaVersionsV4: VersionedSchema {
    static var versionIdentifier: Schema.Version = .init(4, 0, 0)
    
    static var models: [any PersistentModel.Type] {
        [
            UserSettings.self,
            GlucoseRecord.self,
            MedicationRecord.self,
            MealRecord.self
        ]
    }
}
