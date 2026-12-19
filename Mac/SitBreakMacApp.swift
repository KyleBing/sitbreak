import SwiftUI

@main
struct SitBreakMacApp: App {
    @NSApplicationDelegateAdaptor(MacAppDelegate.self) private var appDelegate
    @StateObject private var session = SessionController(role: .mac)

    var body: some Scene {
        WindowGroup("起身") {
            MacRootView()
                .environmentObject(session)
        }
        .defaultSize(width: 420, height: 680)
        .windowResizability(.contentSize)

        MenuBarExtra {
            MacMenuView()
                .environmentObject(session)
        } label: {
            Label(session.menuTitle, systemImage: session.snapshot.phase == .reminding ? "figure.walk" : "timer")
        }
    }
}
