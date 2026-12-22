import AppKit
import SwiftUI

@MainActor
/// 在所有屏幕上盖住全屏提醒或休息倒计时，直到阶段结束。
final class MacReminderPresenter {
    static let shared = MacReminderPresenter()

    private enum Overlay {
        case reminder
        case rest
    }

    private var windows: [NSWindow] = []
    private var overlay: Overlay?

    func update(session: SessionController) {
        if session.snapshot.isMutedToday {
            hide()
            return
        }
        if session.snapshot.phase == .reminding && session.settings.reminderStyle == .fullscreen {
            show(session: session, overlay: .reminder)
        } else if session.snapshot.phase == .resting {
            show(session: session, overlay: .rest)
        } else {
            hide()
        }
    }

    private func show(session: SessionController, overlay: Overlay) {
        if !windows.isEmpty, self.overlay == overlay {
            return
        }
        hide()
        self.overlay = overlay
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
            window.contentView = NSHostingView(rootView: overlayView(session: session, overlay: overlay))
            window.setFrame(screen.frame, display: true)
            window.makeKeyAndOrderFront(nil)
            windows.append(window)
        }
        NSApp.activate(ignoringOtherApps: true)
    }

    @ViewBuilder
    private func overlayView(session: SessionController, overlay: Overlay) -> some View {
        switch overlay {
        case .reminder:
            ReminderScreen()
                .environmentObject(session)
        case .rest:
            RestCountdownScreen()
                .environmentObject(session)
        }
    }

    func hide() {
        windows.forEach { $0.orderOut(nil) }
        windows.removeAll()
        overlay = nil
    }
}
