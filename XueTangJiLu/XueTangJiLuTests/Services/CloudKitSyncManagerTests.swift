//
//  CloudKitSyncManagerTests.swift
//  XueTangJiLuTests
//
//  Created by AI Assistant on 2026/2/23.
//

import Testing
import Foundation
import CloudKit
@testable import XueTangJiLu

private final class SyncDefaultsFixture {
    let suiteName = "CloudKitSyncManagerTests.\(UUID().uuidString)"
    let defaults: UserDefaults

    init() {
        defaults = UserDefaults(suiteName: suiteName)!
    }

    deinit {
        defaults.removePersistentDomain(forName: suiteName)
    }
}

@Suite(.serialized)
@MainActor
struct CloudKitSyncManagerTests {

    private let fixture = SyncDefaultsFixture()

    private func makeManager() -> CloudKitSyncManager {
        CloudKitSyncManager(defaults: fixture.defaults, observeSystemEvents: false)
    }
    
    // MARK: - 同步状态测试
    
    @Test("初始状态空闲且同步默认关闭")
    func testInitialState() {
        let manager = makeManager()
        
        #expect(manager.currentState == .idle)
        #expect(manager.lastSyncDate == nil)
        #expect(!manager.isSyncEnabled)
    }
    
    @Test("同步状态转换 - 成功")
    func testSyncStateTransitionSuccess() {
        let manager = makeManager()
        
        manager.currentState = .syncing
        #expect(manager.currentState == .syncing)
        
        let successDate = Date.now
        manager.currentState = .success(successDate)
        
        if case .success(let date) = manager.currentState {
            #expect(date == successDate)
        } else {
            Issue.record("状态应该是success")
        }
    }
    
    @Test("同步状态转换 - 失败")
    func testSyncStateTransitionFailure() {
        let manager = makeManager()
        let error = MockError.simulatedError
        
        manager.currentState = .failed(error)
        
        if case .failed = manager.currentState {
            // 成功
        } else {
            Issue.record("状态应该是failed")
        }
    }
    
    // MARK: - iCloud账户状态测试
    
    @Test("重新创建管理器后恢复同步偏好")
    func testRestoreSyncPreferences() {
        let manager = makeManager()
        manager.isSyncEnabled = false
        manager.wifiOnlySync = true
        let date = Date(timeIntervalSince1970: 1_700_000_000)
        manager.lastSyncDate = date

        let restored = makeManager()
        #expect(!restored.isSyncEnabled)
        #expect(restored.wifiOnlySync)
        #expect(restored.lastSyncDate == date)
    }
    
    // MARK: - 同步设置测试
    
    @Test("同步开关设置")
    func testSyncEnabledSetting() {
        let manager = makeManager()
        
        manager.isSyncEnabled = true
        #expect(manager.isSyncEnabled == true)
        
        manager.isSyncEnabled = false
        #expect(manager.isSyncEnabled == false)
    }
    
    @Test("WiFi限制设置")
    func testWiFiOnlySetting() {
        let manager = makeManager()
        
        manager.wifiOnlySync = true
        #expect(manager.wifiOnlySync == true)
        
        manager.wifiOnlySync = false
        #expect(manager.wifiOnlySync == false)
    }
    
    // MARK: - 同步历史测试
    
    @Test("同步历史记录")
    func testSyncHistory() {
        let manager = makeManager()
        
        let event = CloudKitSyncManager.SyncEvent(
            type: .downloadFromCloud,
            isSuccess: true
        )
        
        manager.syncHistory.append(event)
        
        #expect(manager.syncHistory.count == 1)
        #expect(manager.syncHistory.first?.isSuccess == true)
    }
    
    @Test("清空同步历史")
    func testClearSyncHistory() {
        let manager = makeManager()
        
        manager.syncHistory.append(CloudKitSyncManager.SyncEvent(type: .downloadFromCloud, isSuccess: true))
        manager.syncHistory.append(CloudKitSyncManager.SyncEvent(type: .uploadToCloud, isSuccess: true))
        manager.lastSyncDate = Date.now
        
        #expect(manager.syncHistory.count == 2)
        #expect(manager.lastSyncDate != nil)
        
        manager.clearSyncHistory()
        
        #expect(manager.syncHistory.isEmpty)
        #expect(manager.lastSyncDate == nil)
    }
    
    @Test("账户不可用时清除同步数据")
    func testClearSyncDataWhenAccountUnavailable() {
        let manager = makeManager()
        
        // 添加同步数据
        manager.syncHistory.append(CloudKitSyncManager.SyncEvent(type: .downloadFromCloud, isSuccess: true))
        manager.lastSyncDate = Date.now
        
        #expect(manager.syncHistory.count == 1)
        #expect(manager.lastSyncDate != nil)
        
        // 设置账户状态为不可用
        manager.iCloudAccountStatus = .noAccount
        
        // 验证数据被清除
        #expect(manager.syncHistory.isEmpty)
        #expect(manager.lastSyncDate == nil)
    }
    
    @Test("账户受限时清除同步数据")
    func testClearSyncDataWhenAccountRestricted() {
        let manager = makeManager()
        
        // 添加同步数据
        manager.syncHistory.append(CloudKitSyncManager.SyncEvent(type: .downloadFromCloud, isSuccess: true))
        manager.lastSyncDate = Date.now
        
        // 设置账户状态为受限
        manager.iCloudAccountStatus = .restricted
        
        // 验证数据被清除
        #expect(manager.syncHistory.isEmpty)
        #expect(manager.lastSyncDate == nil)
    }
    
    @Test("账户状态不确定时不清除数据")
    func testKeepSyncDataWhenStatusUndetermined() {
        let manager = makeManager()
        
        // 添加同步数据
        manager.syncHistory.append(CloudKitSyncManager.SyncEvent(type: .downloadFromCloud, isSuccess: true))
        manager.lastSyncDate = Date.now
        
        // 设置账户状态为不确定
        manager.iCloudAccountStatus = .couldNotDetermine
        
        // 验证数据未被清除
        #expect(manager.syncHistory.count == 1)
        #expect(manager.lastSyncDate != nil)
    }
    
    // MARK: - 最后同步时间测试
    
    @Test("最后同步时间字符串")
    func testLastSyncTimeString() {
        let manager = makeManager()
        
        #expect(manager.lastSyncTimeString == String(localized: "sync.never_synced"))
        
        manager.lastSyncDate = Date.now
        
        #expect(manager.lastSyncTimeString != String(localized: "sync.never_synced"))
    }
}
