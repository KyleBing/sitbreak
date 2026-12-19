import AppKit
import SwiftUI

struct MacRootView: View {
    @EnvironmentObject private var session: SessionController
    @State private var settingsBounce = 0

    var body: some View {
        VStack(spacing: 22) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("起身")
                        .font(.system(size: 28, weight: .bold))
                    Text(session.sync.statusText)
                        .font(.footnote)
                        .foregroundStyle(Theme.secondary)
                }
                Spacer()
                Button {
                    settingsBounce += 1
                    session.showSettings = true
                } label: {
                    Image(systemName: "gearshape.fill")
                        .font(.system(size: 18, weight: .bold))
                        .symbolEffect(.bounce, value: settingsBounce)
                        .frame(width: 40, height: 40)
                        .background(Theme.cardRaised)
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
            }

            StatusHero(large: false)
            ActionButtons(prominent: false)

            Text("键鼠停满 3 分钟，会当作你已经起来过")
                .font(.footnote)
                .foregroundStyle(Theme.secondary)
        }
        .padding(24)
        .frame(minWidth: 380, minHeight: 620)
        .background(Theme.bg)
        .preferredColorScheme(.dark)
        .sheet(isPresented: $session.showSettings) {
            SettingsView()
                .environmentObject(session)
                .frame(width: 420, height: 560)
        }
        .onAppear {
            session.start()
        }
        .onChange(of: session.snapshot.phase) { _, _ in
            MacReminderPresenter.shared.update(session: session)
        }
        .onChange(of: session.settings.reminderStyle) { _, _ in
            MacReminderPresenter.shared.update(session: session)
        }
        .onReceive(session.$snapshot) { _ in
            MacReminderPresenter.shared.update(session: session)
        }
    }
}

struct MacMenuView: View {
    @EnvironmentObject private var session: SessionController

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(session.phaseTitle)
                .font(.headline)
            Text(session.snapshot.phase == .reminding ? "该起来了" : session.clockText(session.remainingSeconds))
                .font(.system(size: 22, weight: .bold, design: .rounded))
            Divider()
            Button("已活动") { session.handle(.done, fromRemote: false) }
            Button("稍后") { session.handle(.snooze, fromRemote: false) }
            if session.snapshot.isMutedToday {
                Button("恢复提醒") { session.handle(.resume, fromRemote: false) }
            } else {
                Button("今天先不用") { session.handle(.muteToday, fromRemote: false) }
            }
            Divider()
            Button("打开起身") {
                NSApp.activate(ignoringOtherApps: true)
                NSApp.windows.first { $0.title == "起身" }?.makeKeyAndOrderFront(nil)
            }
            Divider()
            Button("退出起身") {
                MacAppDelegate.quitForReal()
            }
        }
        .padding(8)
    }
}
