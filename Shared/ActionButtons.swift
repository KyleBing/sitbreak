import SwiftUI

struct ActionButtons: View {
    @EnvironmentObject private var session: SessionController
    var prominent: Bool

    @State private var doneBounce = 0
    @State private var laterBounce = 0
    @State private var muteBounce = 0
    @State private var resumeBounce = 0
    @State private var startBounce = 0

    var body: some View {
        VStack(spacing: prominent ? 14 : 10) {
            if session.snapshot.phase == .waiting && !session.snapshot.isMutedToday && session.role == .phone {
                symbolButton(
                    title: "开始久坐计时",
                    symbol: "play.fill",
                    bounce: startBounce,
                    fill: Theme.amber,
                    text: .black
                ) {
                    startBounce += 1
                    session.handle(.startSitting, fromRemote: false)
                }
            }

            if session.snapshot.phase == .reminding || session.snapshot.phase == .sitting || session.snapshot.phase == .snoozed || session.snapshot.phase == .resting {
                symbolButton(
                    title: doneTitle,
                    symbol: "figure.walk",
                    bounce: doneBounce,
                    fill: Theme.go,
                    text: .white,
                    walk: true
                ) {
                    doneBounce += 1
                    if session.snapshot.phase == .resting {
                        session.handle(.startSitting, fromRemote: false)
                    } else {
                        session.handle(.done, fromRemote: false)
                    }
                }
            }

            if session.snapshot.phase == .reminding || session.snapshot.phase == .snoozed {
                symbolButton(
                    title: "稍后 \(session.settings.snoozeMinutes) 分钟",
                    symbol: "clock.arrow.circlepath",
                    bounce: laterBounce,
                    fill: Theme.later,
                    text: .white
                ) {
                    laterBounce += 1
                    session.handle(.snooze, fromRemote: false)
                }
            }

            if session.snapshot.isMutedToday {
                symbolButton(
                    title: "恢复提醒",
                    symbol: "bell.fill",
                    bounce: resumeBounce,
                    fill: Theme.amber,
                    text: .black
                ) {
                    resumeBounce += 1
                    session.handle(.resume, fromRemote: false)
                }
            } else {
                symbolButton(
                    title: "今天先不用",
                    symbol: "moon.zzz.fill",
                    bounce: muteBounce,
                    fill: Theme.mute,
                    text: .white
                ) {
                    muteBounce += 1
                    session.handle(.muteToday, fromRemote: false)
                }
            }
        }
    }

    private var doneTitle: String {
        switch session.snapshot.phase {
        case .resting: return "休息结束，继续"
        case .reminding: return "这就去"
        default: return "已活动"
        }
    }

    private func symbolButton(
        title: String,
        symbol: String,
        bounce: Int,
        fill: Color,
        text: Color,
        walk: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: symbol)
                    .font(.system(size: prominent ? 28 : 20, weight: .bold))
                    .symbolEffect(.bounce, value: bounce)
                    .symbolEffect(.variableColor.iterative, isActive: walk && session.snapshot.phase == .resting)
                    .symbolEffect(.pulse, options: .repeating, isActive: session.snapshot.phase == .reminding)
                Text(title)
                    .font(.system(size: prominent ? 24 : 17, weight: .bold))
            }
            .foregroundStyle(text)
            .frame(maxWidth: .infinity, minHeight: prominent ? 72 : 52)
            .background(fill)
            .clipShape(RoundedRectangle(cornerRadius: prominent ? 22 : 16, style: .continuous))
        }
        .buttonStyle(.plain)
    }
}
