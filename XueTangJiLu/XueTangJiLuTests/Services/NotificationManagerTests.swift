//
//  NotificationManagerTests.swift
//  XueTangJiLuTests
//
//  Created by AI Assistant on 2026/2/23.
//

import Testing
import UserNotifications
@testable import XueTangJiLu

private final class MockNotificationCenterClient: NotificationCenterClient {
    var status: UNAuthorizationStatus
    var authorizationResult: Bool
    var addedRequests: [UNNotificationRequest] = []
    var didRemoveAllRequests = false
    var requestedAuthorizationOptions: UNAuthorizationOptions?

    init(
        status: UNAuthorizationStatus = .notDetermined,
        authorizationResult: Bool = true
    ) {
        self.status = status
        self.authorizationResult = authorizationResult
    }

    func authorizationStatus() async -> UNAuthorizationStatus {
        status
    }

    func requestAuthorization(options: UNAuthorizationOptions) async throws -> Bool {
        requestedAuthorizationOptions = options
        if authorizationResult {
            status = .authorized
        }
        return authorizationResult
    }

    func add(_ request: UNNotificationRequest) async throws {
        addedRequests.append(request)
    }

    func removeAllPendingNotificationRequests() {
        didRemoveAllRequests = true
        addedRequests.removeAll()
    }

    func pendingNotificationRequests() async -> [UNNotificationRequest] {
        addedRequests
    }
}

struct NotificationManagerTests {
    
    // MARK: - 初始状态测试
    
    @Test("初始状态 - 未授权")
    @MainActor
    func testInitialState() {
        let manager = NotificationManager()
        
        #expect(manager.isAuthorized == false)
    }
    
    // MARK: - 权限检查测试
    
    @Test("检查授权状态")
    @MainActor
    func testCheckAuthorizationStatus() async {
        let center = MockNotificationCenterClient(status: .authorized)
        let manager = NotificationManager(notificationCenter: center)
        
        await manager.checkAuthorizationStatus()
        
        #expect(manager.isAuthorized)
    }

    @Test("请求授权 - 同意")
    @MainActor
    func testRequestAuthorizationGranted() async {
        let center = MockNotificationCenterClient(authorizationResult: true)
        let manager = NotificationManager(notificationCenter: center)

        let granted = await manager.requestAuthorization()

        #expect(granted)
        #expect(manager.isAuthorized)
        #expect(center.requestedAuthorizationOptions?.contains(.alert) == true)
        #expect(center.requestedAuthorizationOptions?.contains(.sound) == true)
        #expect(center.requestedAuthorizationOptions?.contains(.badge) == true)
    }

    @Test("请求授权 - 拒绝")
    @MainActor
    func testRequestAuthorizationDenied() async {
        let center = MockNotificationCenterClient(authorizationResult: false)
        let manager = NotificationManager(notificationCenter: center)

        let granted = await manager.requestAuthorization()

        #expect(!granted)
        #expect(!manager.isAuthorized)
    }
    
    // MARK: - 提醒调度测试（使用Mock验证调用）
    
    @Test("调度每日提醒")
    @MainActor
    func testScheduleReminders() async {
        let center = MockNotificationCenterClient(
            status: .notDetermined,
            authorizationResult: true
        )
        let manager = NotificationManager(notificationCenter: center)
        
        let sceneTags = [
            SceneTag(
                id: MealContext.beforeBreakfast.rawValue,
                label: "早餐前",
                icon: "sunrise",
                thresholdGroupRawValue: ThresholdGroup.fasting.rawValue,
                isBuiltIn: true,
                isVisible: true,
                sortOrder: 0
            ),
            SceneTag(
                id: MealContext.beforeLunch.rawValue,
                label: "午餐前",
                icon: "sun.max",
                thresholdGroupRawValue: ThresholdGroup.fasting.rawValue,
                isBuiltIn: true,
                isVisible: true,
                sortOrder: 1
            )
        ]
        
        let reminders = [
            ReminderConfig(
                id: UUID().uuidString,
                sceneTagId: MealContext.beforeBreakfast.rawValue,
                hour: 8,
                minute: 0,
                isEnabled: true
            ),
            ReminderConfig(
                id: UUID().uuidString,
                sceneTagId: MealContext.beforeLunch.rawValue,
                hour: 12,
                minute: 0,
                isEnabled: true
            )
        ]
        
        await manager.scheduleReminders(reminders, sceneTags: sceneTags)
        
        #expect(center.didRemoveAllRequests)
        #expect(center.requestedAuthorizationOptions != nil)
        #expect(manager.isAuthorized)
        #expect(center.addedRequests.count == 2)
        #expect(center.addedRequests.map(\.identifier).contains("reminder_\(reminders[0].id)"))
        #expect(center.addedRequests.map(\.identifier).contains("reminder_\(reminders[1].id)"))
        #expect(center.addedRequests.allSatisfy { $0.trigger is UNCalendarNotificationTrigger })
    }

    @Test("拒绝授权时不调度提醒")
    @MainActor
    func testScheduleRemindersWhenDenied() async {
        let center = MockNotificationCenterClient(status: .denied)
        let manager = NotificationManager(notificationCenter: center)
        let reminder = ReminderConfig(
            id: UUID().uuidString,
            sceneTagId: MealContext.beforeBreakfast.rawValue,
            hour: 8,
            minute: 0,
            isEnabled: true
        )

        await manager.scheduleReminders([reminder])

        #expect(center.didRemoveAllRequests)
        #expect(center.addedRequests.isEmpty)
        #expect(center.requestedAuthorizationOptions == nil)
    }

    @Test("测试通知可在待处理列表中读取")
    @MainActor
    func testSendAndReadPendingNotification() async {
        let center = MockNotificationCenterClient(status: .authorized)
        let manager = NotificationManager(notificationCenter: center)

        await manager.sendTestNotification(label: "早餐前")
        let requests = await manager.getPendingNotifications()

        #expect(requests.count == 1)
        #expect(requests[0].identifier.hasPrefix("test_reminder_"))
        #expect(requests[0].trigger is UNTimeIntervalNotificationTrigger)
    }
    
    @Test("移除所有提醒")
    @MainActor
    func testRemoveAllReminders() {
        let center = MockNotificationCenterClient()
        let manager = NotificationManager(notificationCenter: center)
        
        manager.removeAllReminders()
        
        #expect(center.didRemoveAllRequests)
    }
}
