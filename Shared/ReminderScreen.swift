import SwiftUI

/// 全屏提醒。Mac 上按钮使用固定宽度，避免拉满整屏。
struct ReminderScreen: View {
    @EnvironmentObject private var session: SessionController

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            VStack(spacing: 28) {
                Spacer()
                Image(systemName: "figure.walk")
                    .font(.system(size: 72, weight: .bold))
                    .foregroundStyle(Theme.amber)
                    .symbolEffect(.pulse, options: .repeating, isActive: true)
                Text("该起来走走了")
                    .font(.system(size: 40, weight: .bold))
                Text("离开座位，活动 \(session.settings.restMinutes) 分钟")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(Theme.secondary)
                ActionButtons(prominent: true)
                    #if os(macOS)
                    .frame(width: 360)
                    #else
                    .padding(.horizontal, 24)
                    #endif
                Spacer()
            }
            .padding(.bottom, 24)
        }
        .preferredColorScheme(.dark)
        .focusEffectDisabled()
    }
}

/// 开始休息后的全屏倒计时。
struct RestCountdownScreen: View {
    @EnvironmentObject private var session: SessionController

    var body: some View {
        ZStack {
            Theme.bg.ignoresSafeArea()
            VStack(spacing: 28) {
                Spacer()
                Image(systemName: "figure.walk.motion")
                    .font(.system(size: 72, weight: .bold))
                    .foregroundStyle(Theme.go)
                    .symbolEffect(.variableColor.iterative, options: .repeating, isActive: true)
                Text("休息中")
                    .font(.system(size: 40, weight: .bold))
                Text(session.clockText(session.remainingSeconds))
                    .font(.system(size: 96, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(Theme.go)
                Text("离开座位，活动一下。倒计时结束后再回来。")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(Theme.secondary)
                ActionButtons(prominent: true)
                    #if os(macOS)
                    .frame(width: 360)
                    #else
                    .padding(.horizontal, 24)
                    #endif
                Spacer()
            }
            .padding(.bottom, 24)
        }
        .preferredColorScheme(.dark)
        .focusEffectDisabled()
    }
}
