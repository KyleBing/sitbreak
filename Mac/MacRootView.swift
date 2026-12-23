import AppKit
import SwiftUI

struct MacRootView: View {
    @EnvironmentObject private var session: SessionController
    @State private var settingsBounce = 0
    @State private var statsBounce = 0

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
                    statsBounce += 1
                    session.showStats = true
                } label: {
                    Image(systemName: "chart.bar.fill")
                        .font(.system(size: 16, weight: .bold))
                        .symbolEffect(.bounce, value: statsBounce)
                        .frame(width: 40, height: 40)
                        .background(Theme.cardRaised)
                        .clipShape(Circle())
                }
                .buttonStyle(.plain)
                .focusable(false)
                .focusEffectDisabled()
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
                .focusable(false)
                .focusEffectDisabled()
            }

            StatusHero(large: false)
            ActionButtons(prominent: false)

            Text("键鼠停满 3 分钟，会当作你已经起来过")
                .font(.footnote)
                .foregroundStyle(Theme.secondary)

            StatsSummaryCard()
        }
        .padding(24)
        .frame(minWidth: 380, minHeight: 640)
        .background(Theme.bg)
        .preferredColorScheme(.dark)
        .focusEffectDisabled()
        .sheet(isPresented: $session.showSettings) {
            SettingsView()
                .environmentObject(session)
                .frame(width: 420, height: 560)
        }
        .sheet(isPresented: $session.showStats) {
            StatsView()
                .environmentObject(session)
                .frame(width: 420, height: 640)
        }
        .onAppear {
            session.start()
            MacReminderPresenter.shared.update(session: session)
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
        VStack(alignment: .leading, spacing: 10) {
            Text(session.phaseTitle)
                .font(.headline)
            Text(session.snapshot.phase == .reminding ? "该起来了" : session.clockText(session.remainingSeconds))
                .font(.system(size: 22, weight: .bold, design: .rounded))

            HStack(spacing: 8) {
                menuButton(doneTitle, symbol: doneSymbol, fill: Theme.go) {
                    if session.snapshot.phase == .resting {
                        session.handle(.startSitting, fromRemote: false)
                    } else {
                        session.handle(.done, fromRemote: false)
                    }
                }
                menuButton("稍后", symbol: "clock.arrow.circlepath", fill: Theme.later) {
                    session.handle(.snooze, fromRemote: false)
                }
                if session.snapshot.isMutedToday {
                    menuButton("恢复提醒", symbol: "bell.fill", fill: Theme.amber, text: .black) {
                        session.handle(.resume, fromRemote: false)
                    }
                } else {
                    menuButton("今天先不用", symbol: "moon.zzz.fill", fill: Theme.mute) {
                        session.handle(.muteToday, fromRemote: false)
                    }
                }
            }

            Divider()
            HStack(spacing: 20) {
                Button("打开起身") {
                    MacAppDelegate.showMainWindow()
                }
                Button("退出起身") {
                    MacAppDelegate.quitForReal()
                }
            }
            .buttonStyle(.plain)
            .font(.body)
            .frame(maxWidth: .infinity)
        }
        .padding(12)
        .frame(width: 340)
        .focusEffectDisabled()
    }

    private var doneTitle: String {
        switch session.snapshot.phase {
        case .resting: return "继续"
        case .reminding: return "这就去"
        default: return "已活动"
        }
    }

    private var doneSymbol: String {
        session.snapshot.phase == .resting ? "play.fill" : "figure.walk"
    }

    private func menuButton(
        _ title: String,
        symbol: String,
        fill: Color,
        text: Color = .white,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: symbol)
                    .font(.system(size: 15, weight: .bold))
                Text(title)
                    .font(.system(size: 12, weight: .bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .foregroundStyle(text)
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(fill)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}
