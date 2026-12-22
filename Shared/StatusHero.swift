import SwiftUI

struct StatusHero: View {
    @EnvironmentObject private var session: SessionController
    var large: Bool

    var body: some View {
        VStack(spacing: large ? 18 : 12) {
            ZStack {
                Circle()
                    .stroke(Theme.line, lineWidth: large ? 16 : 12)
                Circle()
                    .trim(from: 0, to: session.progress)
                    .stroke(
                        Theme.phaseColor(session.snapshot.phase, muted: session.snapshot.isMutedToday),
                        style: StrokeStyle(lineWidth: large ? 16 : 12, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .animation(.easeInOut(duration: 0.3), value: session.progress)

                VStack(spacing: 6) {
                    Image(systemName: heroSymbol)
                        .font(.system(size: large ? 34 : 26, weight: .semibold))
                        .foregroundStyle(Theme.phaseColor(session.snapshot.phase, muted: session.snapshot.isMutedToday))
                        .symbolEffect(.pulse, options: .repeating, isActive: session.snapshot.phase == .reminding)
                        .symbolEffect(.variableColor.iterative, isActive: session.snapshot.phase == .resting)
                    Text(session.snapshot.phase == .reminding ? "起来" : session.clockText(session.remainingSeconds))
                        .font(.system(size: large ? 52 : 40, weight: .bold, design: .rounded))
                        .monospacedDigit()
                    Text(session.phaseTitle)
                        .font(.system(size: large ? 18 : 15, weight: .semibold))
                        .foregroundStyle(Theme.secondary)
                }
            }
            .frame(width: large ? 260 : 210, height: large ? 260 : 210)

            Text(subtitle)
                .font(.system(size: large ? 17 : 14, weight: .medium))
                .foregroundStyle(Theme.secondary)
                .multilineTextAlignment(.center)
        }
    }

    private var heroSymbol: String {
        if session.snapshot.isMutedToday { return "moon.zzz.fill" }
        switch session.snapshot.phase {
        case .waiting: return "desktopcomputer"
        case .sitting: return "timer"
        case .reminding: return "figure.walk"
        case .resting: return "figure.walk.motion"
        case .snoozed: return "clock.arrow.circlepath"
        }
    }

    private var subtitle: String {
        if session.snapshot.isMutedToday {
            return "点恢复提醒，就可以继续"
        }
        switch session.snapshot.phase {
        case .waiting:
            return session.role == .mac ? "按一下键盘，或点一下鼠标，就会开始计时" : "点开始，或等 Mac 同步过来"
        case .sitting:
            return "坐满 \(session.settings.sitMinutes) 分钟后提醒你起来"
        case .reminding:
            return "起来走 \(session.settings.restMinutes) 分钟，活动一下腰"
        case .resting:
            return "休息还剩 \(session.clockText(session.remainingSeconds))"
        case .snoozed:
            return "稍后会再提醒你"
        }
    }
}
