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
