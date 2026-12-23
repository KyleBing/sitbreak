import Combine
import Foundation
import SwiftUI

#if os(macOS)
import AppKit
#endif

/// 久坐计时的核心状态。Mac 负责按键鼠活动推进，iPhone 负责显示和确认，两边通过同步保持一致。
@MainActor
final class SessionController: ObservableObject {
    static private(set) var shared: SessionController?

    @Published private(set) var snapshot: SessionSnapshot
    @Published var now = Date()
    @Published var showSettings = false
    @Published var showStats = false
    @Published private(set) var idleSeconds: TimeInterval = 0
    @Published private(set) var workResumeSeconds: TimeInterval = 0
    @Published private(set) var notificationStatus = "通知权限检查中"

    let role: DeviceRole
    let sync: SyncEngine
    let activity = ActivityStore()

    private var timer: Timer?
    private var lastPublishedAt = Date.distantPast
    private var cancellables = Set<AnyCancellable>()
    private let storageKey = "sitbreak.snapshot"

    init(role: DeviceRole) {
        self.role = role
        self.sync = SyncEngine(role: role)
        if let data = UserDefaults.standard.data(forKey: storageKey),
           let saved = try? JSONDecoder().decode(SessionSnapshot.self, from: data) {
            self.snapshot = saved
        } else {
            self.snapshot = .fresh(role: role)
        }
        SessionController.shared = self
        activity.reconcile(with: snapshot, now: Date())
        activity.objectWillChange
            .sink { [weak self] _ in
                self?.objectWillChange.send()
            }
            .store(in: &cancellables)
        activity.onChange = { [weak self] in
            guard let self else { return }
            self.sync.publish(history: self.activity.payload)
        }

        sync.onSnapshot = { [weak self] remote in
            self?.applyRemote(remote)
        }
        sync.onCommand = { [weak self] command, _ in
            self?.handle(command, fromRemote: true)
        }
        sync.onHistory = { [weak self] remote in
            self?.applyRemoteHistory(remote)
        }
        sync.onPeerConnected = { [weak self] in
            guard let self else { return }
            self.sync.publish(history: self.activity.payload)
        }
        NotificationScheduler.shared.onCommand = { [weak self] command in
            self?.handle(command, fromRemote: false)
        }
    }

    var settings: SitSettings { snapshot.settings }

    var phaseTitle: String {
        if snapshot.isMutedToday { return "今天已暂停" }
        switch snapshot.phase {
        case .waiting: return role == .mac ? "等待你开始用电脑" : "等待开始"
        case .sitting: return "正在计时"
        case .reminding: return "该起来了"
        case .resting: return "休息中"
        case .snoozed: return "已稍后"
        }
    }

    var remainingSeconds: TimeInterval {
        if snapshot.isMutedToday { return 0 }
        switch snapshot.phase {
        case .sitting:
            guard let start = snapshot.sitStartedAt else { return settings.sitSeconds }
            return max(0, settings.sitSeconds - now.timeIntervalSince(start))
        case .resting:
            guard let start = snapshot.restStartedAt else { return settings.restSeconds }
            return max(0, settings.restSeconds - now.timeIntervalSince(start))
        case .snoozed:
            guard let until = snapshot.snoozeUntil else { return 0 }
            return max(0, until.timeIntervalSince(now))
        case .reminding:
            return 0
        case .waiting:
            return settings.sitSeconds
        }
    }

    var progress: Double {
        switch snapshot.phase {
        case .sitting:
            return 1 - remainingSeconds / max(settings.sitSeconds, 1)
        case .resting:
            return 1 - remainingSeconds / max(settings.restSeconds, 1)
        case .snoozed:
            return 1 - remainingSeconds / max(settings.snoozeSeconds, 1)
        case .reminding:
            return 1
        case .waiting:
            return 0
        }
    }

    var menuTitle: String {
        if snapshot.isMutedToday { return "暂停" }
        switch snapshot.phase {
        case .reminding: return "起来"
        case .resting: return clockText(remainingSeconds)
        case .sitting, .snoozed: return clockText(remainingSeconds)
        case .waiting: return "起身"
        }
    }

    func start() {
        NotificationScheduler.shared.configure()
        NotificationScheduler.shared.requestPermission()
        refreshNotificationStatus()
        sync.start()
        sync.publish(history: activity.payload)
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.tick()
            }
        }
        tick()
    }

    func updateSettings(_ settings: SitSettings) {
        var next = snapshot
        next.settings = settings
        bump(&next)
        replaceSnapshot(next, publish: true)
        rescheduleNotification()
    }

    func handle(_ command: SessionCommand, fromRemote: Bool) {
        switch command {
        case .done:
            markDone()
        case .snooze:
            snooze()
        case .muteToday:
            muteToday()
        case .resume:
            resumeToday()
        case .startSitting:
            startSitting()
        }
        if !fromRemote {
            sync.send(command: command)
        }
    }

    func markDone() {
        var next = snapshot
        next.phase = .resting
        next.restStartedAt = Date()
        next.sitStartedAt = nil
        next.snoozeUntil = nil
        bump(&next)
        replaceSnapshot(next, publish: true)
        NotificationScheduler.shared.cancelReminder()
    }

    func snooze() {
        var next = snapshot
        next.phase = .snoozed
        next.snoozeUntil = Date().addingTimeInterval(settings.snoozeSeconds)
        bump(&next)
        replaceSnapshot(next, publish: true)
        rescheduleNotification()
    }

    func muteToday() {
        var next = snapshot
        next.mutedDay = SessionSnapshot.dayStamp(Date())
        next.phase = .waiting
        next.sitStartedAt = nil
        next.restStartedAt = nil
        next.snoozeUntil = nil
        bump(&next)
        replaceSnapshot(next, publish: true)
        NotificationScheduler.shared.cancelReminder()
    }

    func resumeToday() {
        var next = snapshot
        next.mutedDay = nil
        next.phase = .waiting
        next.sitStartedAt = nil
        next.restStartedAt = nil
        next.snoozeUntil = nil
        bump(&next)
        replaceSnapshot(next, publish: true)
    }

    func startSitting() {
        guard !snapshot.isMutedToday else { return }
        var next = snapshot
        next.phase = .sitting
        next.sitStartedAt = Date()
        next.restStartedAt = nil
        next.snoozeUntil = nil
        bump(&next)
        replaceSnapshot(next, publish: true)
        rescheduleNotification()
    }

    func previewReminder() {
        var next = snapshot
        next.phase = .reminding
        next.mutedDay = nil
        bump(&next)
        replaceSnapshot(next, publish: true)
        if settings.reminderStyle == .notification {
            NotificationScheduler.shared.deliverNow(restMinutes: settings.restMinutes)
        }
    }

    private func tick() {
        now = Date()
        #if os(macOS)
        idleSeconds = IdleMonitor.seconds()
        workResumeSeconds = IdleMonitor.secondsSinceWorkInput()
        macTick()
        #else
        phoneTick()
        #endif
    }

    #if os(macOS)
    private func macTick() {
        var next = snapshot
        next.lastMacSeenAt = now

        if next.isMutedToday {
            if next.phase != .waiting {
                next.phase = .waiting
                bump(&next)
            }
            replaceSnapshot(next, publish: false)
            publishHeartbeatIfNeeded()
            return
        }

        if next.mutedDay != nil && !next.isMutedToday {
            next.mutedDay = nil
        }

        let idleLimit = TimeInterval(next.settings.idleResetSeconds)

        switch next.phase {
        case .waiting:
            if workResumeSeconds < 2 {
                next.phase = .sitting
                next.sitStartedAt = now
                bump(&next)
            }
        case .sitting:
            if idleSeconds >= idleLimit {
                next.phase = .waiting
                next.sitStartedAt = nil
                bump(&next)
            } else if let start = next.sitStartedAt, now.timeIntervalSince(start) >= next.settings.sitSeconds {
                next.phase = .reminding
                bump(&next)
            }
        case .snoozed:
            if idleSeconds >= idleLimit {
                next.phase = .waiting
                next.snoozeUntil = nil
                bump(&next)
            } else if let until = next.snoozeUntil, now >= until {
                next.phase = .reminding
                bump(&next)
            }
        case .reminding:
            if idleSeconds >= idleLimit {
                // 人已经离开电脑，视为起来过，进入休息
                next.phase = .resting
                next.restStartedAt = now
                next.sitStartedAt = nil
                bump(&next)
            }
        case .resting:
            if let start = next.restStartedAt, now.timeIntervalSince(start) >= next.settings.restSeconds {
                next.phase = .waiting
                next.restStartedAt = nil
                bump(&next)
            }
        }

        let phaseChanged = next.phase != snapshot.phase || next.settings != snapshot.settings
        replaceSnapshot(next, publish: false)
        if phaseChanged {
            persistAndPublish()
            onPhaseChanged()
        } else {
            publishHeartbeatIfNeeded()
        }
    }
    #endif

    private func phoneTick() {
        guard role == .phone else { return }
        var next = snapshot
        let macFresh = next.lastMacSeenAt.map { now.timeIntervalSince($0) < 20 } ?? false

        if next.isMutedToday { return }

        // Mac 在线时，以 Mac 状态为准，手机只负责显示和确认。
        if macFresh { return }

        switch next.phase {
        case .sitting:
            if let start = next.sitStartedAt, now.timeIntervalSince(start) >= next.settings.sitSeconds {
                next.phase = .reminding
                bump(&next)
                replaceSnapshot(next, publish: true)
                onPhaseChanged()
            }
        case .snoozed:
            if let until = next.snoozeUntil, now >= until {
                next.phase = .reminding
                bump(&next)
                replaceSnapshot(next, publish: true)
                onPhaseChanged()
            }
        case .resting:
            if let start = next.restStartedAt, now.timeIntervalSince(start) >= next.settings.restSeconds {
                next.phase = .waiting
                next.restStartedAt = nil
                bump(&next)
                replaceSnapshot(next, publish: true)
            }
        default:
            break
        }
    }

    private func applyRemote(_ remote: SessionSnapshot) {
        guard remote.updatedAt > snapshot.updatedAt || snapshot.updatedAt == .distantPast else {
            // Mac 心跳只更新在线时间，不回滚本地操作
            if role == .phone, let macSeen = remote.lastMacSeenAt {
                snapshot.lastMacSeenAt = macSeen
            }
            return
        }
        let oldPhase = snapshot.phase
        replaceSnapshot(remote, publish: false)
        if oldPhase != remote.phase {
            onPhaseChanged()
        }
    }

    private func applyRemoteHistory(_ remote: ActivityLogPayload) {
        if activity.merge(remote.spans) {
            activity.reconcile(with: snapshot, now: Date())
        }
    }

    private func replaceSnapshot(_ next: SessionSnapshot, publish: Bool) {
        let previous = snapshot
        snapshot = next
        activity.track(from: previous, to: next, now: Date())
        if publish {
            persistAndPublish()
        } else {
            persistLocal()
        }
    }

    private func onPhaseChanged() {
        switch snapshot.phase {
        case .reminding:
            if settings.reminderStyle == .notification {
                NotificationScheduler.shared.deliverNow(restMinutes: settings.restMinutes)
            }
            #if os(macOS)
            NSSound(named: "Glass")?.play()
            #endif
        case .resting, .waiting:
            NotificationScheduler.shared.cancelReminder()
        case .sitting, .snoozed:
            rescheduleNotification()
        }
    }

    private func rescheduleNotification() {
        guard settings.reminderStyle == .notification else {
            NotificationScheduler.shared.cancelReminder()
            return
        }
        let delay: TimeInterval
        switch snapshot.phase {
        case .sitting:
            delay = remainingSeconds
        case .snoozed:
            delay = remainingSeconds
        default:
            NotificationScheduler.shared.cancelReminder()
            return
        }
        NotificationScheduler.shared.scheduleReminder(after: delay, restMinutes: settings.restMinutes)
    }

    private func bump(_ snapshot: inout SessionSnapshot) {
        snapshot.updatedAt = Date()
        snapshot.updatedBy = role
        if role == .mac {
            snapshot.lastMacSeenAt = Date()
        }
    }

    private func persistLocal() {
        if let data = try? JSONEncoder().encode(snapshot) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
    }

    private func persistAndPublish() {
        persistLocal()
        lastPublishedAt = Date()
        sync.publish(snapshot)
    }

    private func publishHeartbeatIfNeeded() {
        guard role == .mac else { return }
        if now.timeIntervalSince(lastPublishedAt) >= 8 {
            persistAndPublish()
        }
    }

    func refreshNotificationStatus() {
        NotificationScheduler.shared.refreshAuthorization()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in
            self?.notificationStatus = NotificationScheduler.shared.authorizationText
        }
    }

    func clockText(_ seconds: TimeInterval) -> String {
        let total = Int(seconds.rounded(.up))
        let m = total / 60
        let s = total % 60
        return String(format: "%02d:%02d", m, s)
    }
}
