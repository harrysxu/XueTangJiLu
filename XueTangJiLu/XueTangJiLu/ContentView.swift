//
//  ContentView.swift
//  XueTangJiLu
//
//  Created by 徐晓龙 on 2026/2/12.
//

import SwiftUI
import SwiftData

/// 根视图：根据是否完成引导决定显示引导页或主页
struct ContentView: View {
    var isPersistentStoreAvailable = true
    @Environment(\.modelContext) private var modelContext
    @Query private var settingsArray: [UserSettings]

    private var isUITesting: Bool {
        ProcessInfo.processInfo.arguments.contains("--uitesting")
    }

    /// 获取或创建用户设置（含 iCloud 同步去重）
    private var settings: UserSettings {
        // 如果有多份设置（iCloud 同步导致），执行去重合并
        if settingsArray.count > 1 {
            let result = UserSettings.deduplicate(settingsArray)
            for dup in result.toDelete {
                modelContext.delete(dup)
            }
            // 保存去重结果
            try? modelContext.save()
            #if DEBUG
            print("⚠️ 检测到\(settingsArray.count)个UserSettings实例，已去重保留1个")
            #endif
            return result.keep
        }

        if let existing = settingsArray.first {
            if isUITesting && !existing.hasCompletedOnboarding {
                existing.hasCompletedOnboarding = true
            }
            // 初始化本地化的默认标签（仅在首次启动时执行一次）
            existing.initializeLocalizedDefaultTagsIfNeeded()
            return existing
        }
        
        // 创建新的设置实例
        let newSettings = UserSettings()
        newSettings.hasCompletedOnboarding = isUITesting
        modelContext.insert(newSettings)
        // 初始化本地化的默认标签
        newSettings.initializeLocalizedDefaultTagsIfNeeded()
        #if DEBUG
        print("✅ 创建新的UserSettings实例")
        #endif
        return newSettings
    }

    var body: some View {
        if isPersistentStoreAvailable {
            persistentContent
        } else {
            ContentUnavailableView {
                Label("persistence.unavailable.title", systemImage: "externaldrive.badge.exclamationmark")
            } description: {
                Text("persistence.unavailable.message")
            }
        }
    }

    private var persistentContent: some View {
        VStack(spacing: 0) {
            if UserDefaults.standard.bool(forKey: "persistence_recovery_active") {
                HStack(alignment: .top, spacing: AppConstants.Spacing.sm) {
                    Image(systemName: "externaldrive.badge.exclamationmark")
                    Text(String(localized: "persistence.recovery.notice", defaultValue: "当前使用本地保存，云同步暂不可用。新记录仍会保留。"))
                        .font(.footnote)
                        .multilineTextAlignment(.leading)
                    Spacer(minLength: 0)
                }
                .foregroundStyle(.primary)
                .padding(.horizontal, AppConstants.Spacing.lg)
                .padding(.vertical, AppConstants.Spacing.sm)
                .background(Color.orange.opacity(0.14))
                .accessibilityElement(children: .combine)
            }

            Group {
                if settings.hasCompletedOnboarding {
                    MainTabView()
                } else {
                    OnboardingView()
                }
            }
        }
    }
}

#Preview {
    ContentView()
        .modelContainer(for: [GlucoseRecord.self, UserSettings.self, MedicationRecord.self], inMemory: true)
        .environment(HealthKitManager())
}
