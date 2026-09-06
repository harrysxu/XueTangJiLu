//
//  MigrationPlan.swift
//  XueTangJiLu
//
//  SwiftData 迁移计划
//  保留线上 V3 -> V4 的照片字段迁移路径。
//

import Foundation
import SwiftData

enum XueTangJiLuMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] {
        [
            SchemaVersionsV3.self,
            SchemaVersionsV4.self
        ]
    }
    
    static var stages: [MigrationStage] {
        [
            .lightweight(fromVersion: SchemaVersionsV3.self, toVersion: SchemaVersionsV4.self)
        ]
    }
}
