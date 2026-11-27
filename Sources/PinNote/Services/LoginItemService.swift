import Foundation
import ServiceManagement

/// 开机自启动能力抽象，便于界面层注入与替换实现。
protocol LaunchAtLoginServing {
    func isEnabled() -> Bool
    func setEnabled(_ enabled: Bool) throws
}

/// 使用 macOS 13+ 的 SMAppService 管理登录项，无需额外的 helper app。
final class LoginItemService: LaunchAtLoginServing {
    static let shared = LoginItemService()

    private init() {}

    func isEnabled() -> Bool {
        SMAppService.mainApp.status == .enabled
    }

    func setEnabled(_ enabled: Bool) throws {
        if enabled {
            try SMAppService.mainApp.register()
        } else {
            try SMAppService.mainApp.unregister()
        }
    }
}
