//
//  CKError+Extensions.swift
//  XueTangJiLu
//
//  Created by AI Assistant on 2026/2/22.
//

import Foundation
import CloudKit

extension CKError {
    
    /// 用户友好的错误描述
    var userFriendlyMessage: String {
        switch self.code {
        case .notAuthenticated:
            return String(localized: "sync.error.not_signed_in")
            
        case .networkUnavailable, .networkFailure:
            return String(localized: "sync.error.network")
            
        case .quotaExceeded:
            return String(localized: "sync.error.quota_exceeded")
            
        case .limitExceeded:
            return String(localized: "sync.error.default.step1")
            
        case .serverResponseLost, .serviceUnavailable:
            return String(localized: "sync.temporarily_unavailable")
            
        case .requestRateLimited:
            return String(localized: "sync.error.default.step1")
            
        case .partialFailure:
            return String(localized: "sync.error.partial")
            
        case .incompatibleVersion:
            return String(localized: "sync.error.version")
            
        case .constraintViolation:
            return String(localized: "sync.error.conflict")
            
        case .permissionFailure:
            return String(localized: "sync.error.permission")
            
        case .zoneNotFound:
            return String(localized: "sync.error.zone")
            
        case .serverRecordChanged:
            return String(localized: "sync.error.changed")
            
        default:
            return String(format: String(localized: "sync.status.failed_detail"), self.localizedDescription)
        }
    }
    
    /// 是否可以自动重试
    var shouldRetry: Bool {
        switch self.code {
        case .networkUnavailable, .networkFailure, .serviceUnavailable, 
             .serverResponseLost, .zoneBusy, .requestRateLimited:
            return true
        default:
            return false
        }
    }
    
    /// 是否需要用户操作
    var requiresUserAction: Bool {
        switch self.code {
        case .notAuthenticated, .quotaExceeded, .permissionFailure, .incompatibleVersion:
            return true
        default:
            return false
        }
    }
}
