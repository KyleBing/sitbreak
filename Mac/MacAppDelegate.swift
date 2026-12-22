import AppKit

/// Mac 关闭主窗口后继续在状态栏常驻，并收起 Dock 图标。
/// 只有状态栏里的「退出起身」才会真正结束进程。
final class MacAppDelegate: NSObject, NSApplicationDelegate {
    static var allowQuit = false

    private var closeProxies: [ObjectIdentifier: MainWindowCloseProxy] = [:]

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        attachMainWindowCloseHandlers()
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(windowDidBecomeKey(_:)),
            name: NSWindow.didBecomeKeyNotification,
            object: nil
        )
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        if Self.allowQuit {
            return .terminateNow
        }
        Self.hideMainWindows()
        return .terminateCancel
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        Self.showMainWindow()
        return true
    }

    static func quitForReal() {
        allowQuit = true
        NSApp.terminate(nil)
    }

    static func showMainWindow() {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
        DispatchQueue.main.async {
            NSApp.activate(ignoringOtherApps: true)
            if let window = mainWindow() {
                window.makeKeyAndOrderFront(nil)
            }
            (NSApp.delegate as? MacAppDelegate)?.attachMainWindowCloseHandlers()
        }
    }

    static func hideMainWindows() {
        for window in NSApp.windows where isMainWindow(window) {
            window.orderOut(nil)
        }
        hideDockIconIfMainWindowHidden()
    }

    static func hideMainWindow(_ window: NSWindow) {
        window.orderOut(nil)
        hideDockIconIfMainWindowHidden()
    }

    @objc private func windowDidBecomeKey(_ notification: Notification) {
        guard let window = notification.object as? NSWindow, Self.isMainWindow(window) else { return }
        attachCloseHandler(to: window)
        NSApp.setActivationPolicy(.regular)
    }

    private func attachMainWindowCloseHandlers() {
        for window in NSApp.windows where Self.isMainWindow(window) {
            attachCloseHandler(to: window)
        }
    }

    private func attachCloseHandler(to window: NSWindow) {
        window.isReleasedWhenClosed = false
        let key = ObjectIdentifier(window)
        if closeProxies[key] != nil, window.delegate is MainWindowCloseProxy {
            return
        }
        let proxy = MainWindowCloseProxy(forwarded: window.delegate)
        closeProxies[key] = proxy
        window.delegate = proxy
    }

    private static func hideDockIconIfMainWindowHidden() {
        let mainVisible = NSApp.windows.contains { isMainWindow($0) && $0.isVisible }
        if !mainVisible {
            NSApp.setActivationPolicy(.accessory)
        }
    }

    private static func mainWindow() -> NSWindow? {
        NSApp.windows.first { isMainWindow($0) }
    }

    private static func isMainWindow(_ window: NSWindow) -> Bool {
        window.title == "起身"
    }
}

/// 点关闭按钮时只隐藏主窗口，让程序继续留在状态栏。
private final class MainWindowCloseProxy: NSObject, NSWindowDelegate {
    private let forwarded: NSWindowDelegate?

    init(forwarded: NSWindowDelegate?) {
        self.forwarded = forwarded
    }

    func windowShouldClose(_ sender: NSWindow) -> Bool {
        MacAppDelegate.hideMainWindow(sender)
        return false
    }

    override func responds(to aSelector: Selector!) -> Bool {
        super.responds(to: aSelector) || (forwarded?.responds(to: aSelector) ?? false)
    }

    override func forwardingTarget(for aSelector: Selector!) -> Any? {
        forwarded
    }
}
