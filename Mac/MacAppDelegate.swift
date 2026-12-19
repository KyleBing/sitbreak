import AppKit

/// Mac 关闭窗口或从 Dock 退出时继续常驻，只有状态栏里的「退出起身」才会真正结束进程。
final class MacAppDelegate: NSObject, NSApplicationDelegate {
    static var allowQuit = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        if Self.allowQuit {
            return .terminateNow
        }
        hideMainWindows()
        return .terminateCancel
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showMainWindow()
        return true
    }

    static func quitForReal() {
        allowQuit = true
        NSApp.terminate(nil)
    }

    private func hideMainWindows() {
        for window in NSApp.windows where window.title == "起身" {
            window.orderOut(nil)
        }
    }

    private func showMainWindow() {
        NSApp.activate(ignoringOtherApps: true)
        if let window = NSApp.windows.first(where: { $0.title == "起身" }) {
            window.makeKeyAndOrderFront(nil)
        }
    }
}
