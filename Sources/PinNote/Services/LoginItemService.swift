import Foundation
import ServiceManagement

/// 开机自启动能力抽象，便于界面层注入与替换实现。
protocol LaunchAtLoginServing {
    func isEnabled() -> Bool
    func setEnabled(_ enabled: Bool) throws
}

/// 开机自启动的当前状态。
enum LoginItemState: Equatable {
    /// 未注册。
    case disabled
    /// 已注册并会随系统启动。
    case enabled
    /// 已登记但还需要用户在系统设置里批准。
    case requiresApproval
}

/// 使用 macOS 13+ 的 SMAppService 管理登录项，无需额外的 helper app。
final class LoginItemService: LaunchAtLoginServing {
    static let shared = LoginItemService()

    private init() {}

    /// 登录项状态：已登记但待批准的也算开启，避免开关显示为关闭造成误解。
    var state: LoginItemState {
        switch SMAppService.mainApp.status {
        case .enabled:
            return .enabled
        case .requiresApproval:
            return .requiresApproval
        default:
            return .disabled
        }
    }

    func isEnabled() -> Bool {
        state != .disabled
    }

    func setEnabled(_ enabled: Bool) throws {
        if enabled {
            try SMAppService.mainApp.register()
        } else {
            try SMAppService.mainApp.unregister()
        }
    }
}
