import SwiftUI

struct PhoneRootView: View {
    @EnvironmentObject private var session: SessionController
    @State private var settingsBounce = 0
    @State private var statsBounce = 0

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 22) {
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("起身")
                                .font(.system(size: 32, weight: .bold))
                            Text(session.sync.statusText)
                                .font(.subheadline)
                                .foregroundStyle(Theme.secondary)
                        }
                        Spacer()
                        Button {
                            statsBounce += 1
                            session.showStats = true
                        } label: {
                            Image(systemName: "chart.bar.fill")
                                .font(.system(size: 18, weight: .bold))
                                .symbolEffect(.bounce, value: statsBounce)
                                .foregroundStyle(.white)
                                .frame(width: 48, height: 48)
                                .background(Theme.cardRaised)
                                .clipShape(Circle())
                        }
                        .buttonStyle(.plain)
                        Button {
                            settingsBounce += 1
                            session.showSettings = true
                        } label: {
                            Image(systemName: "gearshape.fill")
                                .font(.system(size: 20, weight: .bold))
                                .symbolEffect(.bounce, value: settingsBounce)
                                .foregroundStyle(.white)
                                .frame(width: 48, height: 48)
                                .background(Theme.cardRaised)
                                .clipShape(Circle())
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(.horizontal, 22)
                    .padding(.top, 8)

                    StatusHero(large: true)
                        .padding(.top, 8)

                    ActionButtons(prominent: true)
                        .padding(.horizontal, 20)

                    StatsSummaryCard()
                        .padding(.horizontal, 24)
                        .padding(.bottom, 24)
                }
            }

            if session.snapshot.phase == .reminding
                && !session.snapshot.isMutedToday
                && session.settings.reminderStyle == .fullscreen {
                ReminderScreen()
                    .transition(.opacity)
            } else if session.snapshot.phase == .resting && !session.snapshot.isMutedToday {
                RestCountdownScreen()
                    .transition(.opacity)
            }
        }
        .preferredColorScheme(.dark)
        .sheet(isPresented: $session.showSettings) {
            SettingsView()
                .environmentObject(session)
        }
        .sheet(isPresented: $session.showStats) {
            StatsView()
                .environmentObject(session)
        }
        .onAppear {
            session.start()
        }
    }
}
