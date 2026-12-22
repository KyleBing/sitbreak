import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var session: SessionController
    @Environment(\.dismiss) private var dismiss

    @State private var sitMinutes: Double = 30
    @State private var restMinutes: Double = 3
    @State private var style: ReminderStyle = .fullscreen
    @State private var styleBounce = 0
    @State private var previewBounce = 0

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    settingCard(title: "坐多久提醒", value: "\(Int(sitMinutes)) 分钟") {
                        Slider(value: $sitMinutes, in: 5...90, step: 5)
                            .tint(Theme.amber)
                    }

                    settingCard(title: "休息多久", value: "\(Int(restMinutes)) 分钟") {
                        Slider(value: $restMinutes, in: 1...20, step: 1)
                            .tint(Theme.go)
                    }

                    VStack(alignment: .leading, spacing: 12) {
                        Text("提醒方式")
                            .font(.headline)
                        HStack(spacing: 12) {
                            ForEach(ReminderStyle.allCases) { item in
                                Button {
                                    style = item
                                    styleBounce += 1
                                } label: {
                                    VStack(spacing: 8) {
                                        Image(systemName: item.symbol)
                                            .font(.system(size: 26, weight: .bold))
                                            .symbolEffect(.bounce, value: style == item ? styleBounce : 0)
                                        Text(item.title)
                                            .font(.system(size: 16, weight: .bold))
                                    }
                                    .foregroundStyle(style == item ? Color.black : Theme.text)
                                    .frame(maxWidth: .infinity, minHeight: 92)
                                    .background(style == item ? Theme.amber : Theme.cardRaised)
                                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }

                    Button {
                        previewBounce += 1
                        apply()
                        session.previewReminder()
                        dismiss()
                    } label: {
                        HStack {
                            Image(systemName: "bell.and.waves.left.and.right.fill")
                                .symbolEffect(.bounce, value: previewBounce)
                            Text("试一下提醒")
                                .font(.system(size: 18, weight: .bold))
                        }
                        .foregroundStyle(.white)
                        .frame(maxWidth: .infinity, minHeight: 56)
                        .background(Theme.later)
                        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    }
                    .buttonStyle(.plain)

                    Text("同步：\(session.sync.statusText)")
                        .font(.footnote)
                        .foregroundStyle(Theme.secondary)
                    Text(session.notificationStatus)
                        .font(.footnote)
                        .foregroundStyle(Theme.secondary)
                }
                .padding(20)
            }
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("设置")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") {
                        apply()
                        dismiss()
                    }
                    .fontWeight(.bold)
                }
            }
            .onAppear {
                sitMinutes = Self.snappedSitMinutes(session.settings.sitMinutes)
                restMinutes = Double(session.settings.restMinutes)
                style = session.settings.reminderStyle
                if style == .notification {
                    NotificationScheduler.shared.requestPermission()
                }
                session.refreshNotificationStatus()
            }
        }
        .preferredColorScheme(.dark)
    }

    private func settingCard<Content: View>(title: String, value: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(title)
                    .font(.headline)
                Spacer()
                Text(value)
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                    .foregroundStyle(Theme.amber)
            }
            content()
        }
        .padding(16)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private static func snappedSitMinutes(_ minutes: Int) -> Double {
        let stepped = (minutes / 5) * 5
        return Double(min(90, max(5, stepped == 0 ? 5 : stepped)))
    }

    private func apply() {
        var next = session.settings
        next.sitMinutes = Int(Self.snappedSitMinutes(Int(sitMinutes)))
        next.restMinutes = Int(restMinutes)
        next.reminderStyle = style
        session.updateSettings(next)
    }
}
