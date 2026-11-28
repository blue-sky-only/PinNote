import AppKit

let application = NSApplication.shared
// delegate 是弱引用，必须用全局强引用持有，否则会被立即释放。
let delegate = AppDelegate()
application.delegate = delegate
application.setActivationPolicy(.regular)
application.run()
