//
//  XueTangJiLuApp.swift
//  XueTangJiLu
//
//  Created by 徐晓龙 on 2026/2/12.
//

import SwiftUI
import SwiftData
import UserNotifications

@main
struct XueTangJiLuApp: App {
    let modelContainer: ModelContainer
    let isPersistentStoreAvailable: Bool
    let healthKitManager = HealthKitManager()
    let cloudKitSyncManager = CloudKitSyncManager()
    let deduplicationService = DataDeduplicationService()
    let storeManager = StoreManager()
    let subscriptionManager = SubscriptionManager()
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    init() {
        #if DEBUG && targetEnvironment(simulator)
        if ReportUITestSupport.isEnabled {
            modelContainer = try! PersistenceController.makeInMemoryContainer()
            isPersistentStoreAvailable = true
            ReportUITestSupport.prepare(modelContainer.mainContext)
            return
        }
        #endif

        // 1. 读取用户的同步设置
        // iCloud is an opt-in premium feature. Preserve an explicit user choice,
        // but keep new installs local-only until the user enables sync.
        let syncEnabled = UserDefaults.standard.object(forKey: "cloudkit_sync_enabled") as? Bool ?? false
        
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
        
        // 3. 创建 ModelContainer。升级或同步失败时绝不删除用户数据库。
        do {
            modelContainer = try PersistenceController.makeContainer(syncEnabled: syncEnabled)
            isPersistentStoreAvailable = true
            UserDefaults.standard.set(false, forKey: "persistence_recovery_active")
        } catch {
            print("⚠️ 带 CloudKit 的数据库加载失败: \(error.localizedDescription)")
            print("🔄 保留原数据库，尝试使用本地持久化容器...")
            do {
                modelContainer = try PersistenceController.makeContainer(syncEnabled: false)
                isPersistentStoreAvailable = true
                UserDefaults.standard.set(true, forKey: "persistence_recovery_active")
                print("✅ 已切换到本地持久化，原数据库文件未修改")
            } catch {
                print("❌ 本地数据库加载也失败: \(error.localizedDescription)")
                print("🔄 使用临时内存容器，保留磁盘文件供后续诊断和恢复")
                do {
                    modelContainer = try PersistenceController.makeInMemoryContainer()
                    isPersistentStoreAvailable = false
                    UserDefaults.standard.set(true, forKey: "persistence_recovery_active")
                } catch {
                    // This should only be reachable for a broken app binary/schema.
                    fatalError("无法创建临时 ModelContainer: \(error)")
                }
            }
        }
        
        if isPersistentStoreAvailable {
            cloudKitSyncManager.modelContainer = modelContainer
        }
        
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

    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            ContentView(isPersistentStoreAvailable: isPersistentStoreAvailable)
                .environment(healthKitManager)
                .environment(cloudKitSyncManager)
                .environment(storeManager)
                .environment(subscriptionManager)
                .task {
                    guard isPersistentStoreAvailable else { return }
                    try? await Task.sleep(for: .seconds(5))
                    let context = modelContainer.mainContext
                    _ = try? deduplicationService.deduplicateUserSettings(context: context)
                    subscriptionManager.updateSubscriptionStatus(from: storeManager)
                }
                .onChange(of: scenePhase) { _, newPhase in
                    if newPhase == .active {
                        Task {
                            await storeManager.updatePurchasedProducts()
                            subscriptionManager.updateSubscriptionStatus(from: storeManager)
                        }
                    }
                }
                .onChange(of: storeManager.purchasedProductIDs) { _, _ in
                    subscriptionManager.updateSubscriptionStatus(from: storeManager)
                }
                .onChange(of: storeManager.latestExpirationDate) { _, _ in
                    subscriptionManager.updateSubscriptionStatus(from: storeManager)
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

        #if DEBUG && targetEnvironment(simulator)
        if ReportUITestSupport.isEnabled { return true }
        #endif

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
