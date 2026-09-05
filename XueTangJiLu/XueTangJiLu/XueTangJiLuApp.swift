//
//  XueTangJiLuApp.swift
//  XueTangJiLu
//
//  Created by 徐晓龙 on 2026/2/12.
//

import SwiftUI
import SwiftData
import UserNotifications
import CoreData

@main
struct XueTangJiLuApp: App {
    let modelContainer: ModelContainer
    let healthKitManager = HealthKitManager()
    let cloudKitSyncManager: CloudKitSyncManager
    let deduplicationService = DataDeduplicationService()
    let storeManager = StoreManager()
    let subscriptionManager = SubscriptionManager()
    let isUITesting = ProcessInfo.processInfo.arguments.contains("--uitesting")
    let isAutomatedTesting: Bool
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    init() {
        let arguments = ProcessInfo.processInfo.arguments
        let isUITesting = arguments.contains("--uitesting")
        let isUnitTesting = Self.isRunningUnitTests
        let usesIsolatedTestStore = isUITesting || isUnitTesting
        isAutomatedTesting = usesIsolatedTestStore

        // 1. 读取用户的同步设置
        let syncEnabled = usesIsolatedTestStore ? false : Self.readSyncEnabled()
        cloudKitSyncManager = CloudKitSyncManager(
            syncEnabledOverride: usesIsolatedTestStore ? false : nil
        )
        
        #if DEBUG
        print("📱 应用启动 - iCloud 同步状态: \(syncEnabled ? "已启用" : "已禁用")")
        #endif
        
        // 2. 如果启用同步，先尝试手动初始化 CloudKit
        if syncEnabled {
            Task {
                let initializer = CloudKitInitializer(
                    containerIdentifier: AppConstants.cloudKitContainerID
                )
                await initializer.initializeCloudKit()
            }
        }
        
        // 3. 创建 ModelContainer
        let modelConfiguration = ModelConfiguration(
            schema: Schema([
                UserSettings.self,
                GlucoseRecord.self,
                MedicationRecord.self,
                MealRecord.self
            ]),
            isStoredInMemoryOnly: usesIsolatedTestStore,
            groupContainer: usesIsolatedTestStore ? .none : .identifier(AppConstants.appGroupID),
            cloudKitDatabase: syncEnabled ? .private(AppConstants.cloudKitContainerID) : .none
        )

        do {
            modelContainer = try ModelContainer(
                for: UserSettings.self,
                GlucoseRecord.self,
                MedicationRecord.self,
                MealRecord.self,
                configurations: modelConfiguration
            )
        } catch {
            // 线上数据绝不能因为模型加载失败而被自动删除或重建。
            // 让启动失败暴露问题，由迁移/恢复流程处理原数据库。
            fatalError("无法加载现有数据库，未执行任何删除操作: \(error)")
        }

        if isUITesting {
            Self.prepareUITestData(
                in: modelContainer.mainContext,
                includeSeedRecords: arguments.contains("--uitesting-seeded-data")
            )
            subscriptionManager.isPremiumUser = arguments.contains("--uitesting-premium")
        }
        
        cloudKitSyncManager.modelContainer = modelContainer
        
        if syncEnabled {
            print("✅ ModelContainer 创建成功，CloudKit 同步已配置")
            print("   - Container ID: \(AppConstants.cloudKitContainerID)")
            print("   - App Group: \(AppConstants.appGroupID)")
        } else {
            print("✅ ModelContainer 创建成功，CloudKit 同步已禁用")
            print("   - 仅使用本地存储")
            print("   - App Group: \(AppConstants.appGroupID)")
        }
    }

    /// App-hosted unit tests start the production entry point before XCTest connects.
    /// Detect that launch early so tests never open the user's App Group store.
    private static var isRunningUnitTests: Bool {
        let environment = ProcessInfo.processInfo.environment
        return environment["XCTestConfigurationFilePath"] != nil
            || environment["XCTestBundlePath"] != nil
            || NSClassFromString("XCTestCase") != nil
    }

    /// UI tests run against an isolated in-memory store so they never mutate App Group data.
    private static func prepareUITestData(
        in context: ModelContext,
        includeSeedRecords: Bool
    ) {
        let settings = UserSettings()
        settings.hasCompletedOnboarding = true
        settings.hasSeenDisclaimer = true
        settings.preferredUnit = .mmolL
        settings.initializeLocalizedDefaultTagsIfNeeded()
        context.insert(settings)

        guard includeSeedRecords else {
            try? context.save()
            return
        }

        context.insert(GlucoseRecord(
            value: 6.2,
            timestamp: .now,
            sceneTagId: MealContext.afterBreakfast.rawValue,
            note: "UI Test"
        ))
        context.insert(MedicationRecord(
            medicationType: .oralMedicine,
            name: "UI Test",
            dosage: 1,
            timestamp: .now
        ))
        context.insert(MealRecord(
            carbLevel: .medium,
            mealDescription: "UI Test",
            timestamp: .now
        ))
        try? context.save()
    }

    /// UserDefaults 的命令行参数域会把 `NO`/`YES` 保存为字符串，不能只用 `as? Bool` 读取。
    private static func readSyncEnabled() -> Bool {
        guard let rawValue = UserDefaults.standard.object(forKey: "cloudkit_sync_enabled") else {
            return true
        }

        if let boolValue = rawValue as? Bool {
            return boolValue
        }

        if let stringValue = rawValue as? String {
            switch stringValue.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() {
            case "1", "true", "yes", "y":
                return true
            case "0", "false", "no", "n":
                return false
            default:
                break
            }
        }

        if let numberValue = rawValue as? NSNumber {
            return numberValue.boolValue
        }

        return true
    }

    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(healthKitManager)
                .environment(cloudKitSyncManager)
                .environment(storeManager)
                .environment(subscriptionManager)
                .task {
                    guard !isAutomatedTesting else { return }
                    try? await Task.sleep(for: .seconds(5))
                    let context = modelContainer.mainContext
                    _ = try? deduplicationService.deduplicateUserSettings(context: context)
                    subscriptionManager.updateSubscriptionStatus(from: storeManager)
                }
                .onChange(of: scenePhase) { _, newPhase in
                    if newPhase == .active && !isAutomatedTesting {
                        Task {
                            await storeManager.updatePurchasedProducts()
                            subscriptionManager.updateSubscriptionStatus(from: storeManager)
                        }
                    }
                }
        }
        .modelContainer(modelContainer)
    }
}

// MARK: - AppDelegate for Notification Handling

class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        
        // 注册远程通知 — CloudKit 同步依赖静默推送来感知云端数据变化
        application.registerForRemoteNotifications()
        
        return true
    }
    
    // MARK: - Remote Notification Registration
    
    func application(
        _ application: UIApplication,
        didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
    ) {
        #if DEBUG
        let token = deviceToken.map { String(format: "%02x", $0) }.joined()
        print("✅ 远程通知注册成功, token: \(token.prefix(16))...")
        #endif
    }
    
    func application(
        _ application: UIApplication,
        didFailToRegisterForRemoteNotificationsWithError error: Error
    ) {
        #if DEBUG
        print("❌ 远程通知注册失败: \(error.localizedDescription)")
        #endif
    }
    
    // MARK: - Remote Notification Handling (CloudKit Sync)
    
    func application(
        _ application: UIApplication,
        didReceiveRemoteNotification userInfo: [AnyHashable: Any],
        fetchCompletionHandler completionHandler: @escaping (UIBackgroundFetchResult) -> Void
    ) {
        #if DEBUG
        print("📬 收到 CloudKit 远程通知，将触发数据同步")
        #endif
        // NSPersistentCloudKitContainer 会自动处理 CloudKit 推送并同步数据
        completionHandler(.newData)
    }
    
    // MARK: - UNUserNotificationCenter Delegate
    
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound, .badge])
    }
    
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        completionHandler()
    }
}
