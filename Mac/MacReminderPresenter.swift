import AppKit
import SwiftUI

@MainActor
/// 在所有屏幕上盖住全屏提醒，直到用户确认、稍后或暂停。
final class MacReminderPresenter {
    static let shared = MacReminderPresenter()

    private var windows: [NSWindow] = []

    func update(session: SessionController) {
        let shouldShow = session.snapshot.phase == .reminding
            && !session.snapshot.isMutedToday
            && session.settings.reminderStyle == .fullscreen
        if shouldShow {
            show(session: session)
        } else {
            hide()
        }
    }

    private func show(session: SessionController) {
        guard windows.isEmpty else { return }
        for screen in NSScreen.screens {
            let window = NSWindow(
                contentRect: screen.frame,
                styleMask: [.borderless],
                backing: .buffered,
                defer: false,
                screen: screen
            )
            window.level = .screenSaver
            window.isOpaque = true
            window.backgroundColor = .black
            window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
            window.ignoresMouseEvents = false
            window.contentView = NSHostingView(
                rootView: ReminderScreen()
                    .environmentObject(session)
            )
            window.setFrame(screen.frame, display: true)
            window.makeKeyAndOrderFront(nil)
            windows.append(window)
        }
        NSApp.activate(ignoringOtherApps: true)
    }

    func hide() {
        windows.forEach { $0.orderOut(nil) }
        windows.removeAll()
    }
}
