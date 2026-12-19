import SwiftUI

@main
struct SitBreakiOSApp: App {
    @StateObject private var session = SessionController(role: .phone)

    var body: some Scene {
        WindowGroup {
            PhoneRootView()
                .environmentObject(session)
        }
    }
}
