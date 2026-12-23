import Foundation

enum DeviceRole: String, Codable {
    case mac
    case phone
}

enum ReminderStyle: String, Codable, CaseIterable, Identifiable {
    case fullscreen
    case notification

    var id: String { rawValue }

    var title: String {
        switch self {
        case .fullscreen: return "全屏"
        case .notification: return "系统提醒"
        }
    }

    var symbol: String {
        switch self {
        case .fullscreen: return "rectangle.inset.filled"
        case .notification: return "bell.badge.fill"
        }
    }
}

enum SessionPhase: String, Codable {
    case waiting
    case sitting
    case reminding
    case resting
    case snoozed

    var activityKind: ActivityKind? {
        switch self {
        case .sitting, .reminding, .snoozed: return .work
        case .resting: return .rest
        case .waiting: return nil
        }
    }
}

enum ActivityKind: String, Codable {
    case work
    case rest

    var title: String {
        switch self {
        case .work: return "工作"
        case .rest: return "休息"
        }
    }
}

struct ActivitySpan: Codable, Equatable, Identifiable {
    var id: UUID
    var kind: ActivityKind
    var startedAt: Date
    var endedAt: Date?

    func endDate(now: Date) -> Date {
        endedAt ?? now
    }

    func duration(now: Date) -> TimeInterval {
        max(0, endDate(now: now).timeIntervalSince(startedAt))
    }
}

struct ActivityLogPayload: Codable, Equatable {
    var spans: [ActivitySpan]
    var updatedAt: Date
}

struct DayActivitySummary: Equatable {
    var day: Date
    var restCount: Int
    var restSeconds: TimeInterval
    var workSeconds: TimeInterval
    var spans: [ClippedActivitySpan]
}

struct ClippedActivitySpan: Equatable, Identifiable {
    var id: UUID
    var kind: ActivityKind
    var startedAt: Date
    var endedAt: Date
    var ongoing: Bool

    var duration: TimeInterval {
        max(0, endedAt.timeIntervalSince(startedAt))
    }
}

struct SitSettings: Codable, Equatable {
    var sitMinutes: Int
    var restMinutes: Int
    var reminderStyle: ReminderStyle
    var snoozeMinutes: Int
    var idleResetSeconds: Int

    static let `default` = SitSettings(
        sitMinutes: 30,
        restMinutes: 3,
        reminderStyle: .fullscreen,
        snoozeMinutes: 10,
        idleResetSeconds: 180
    )

    var sitSeconds: TimeInterval { TimeInterval(sitMinutes * 60) }
    var restSeconds: TimeInterval { TimeInterval(restMinutes * 60) }
    var snoozeSeconds: TimeInterval { TimeInterval(snoozeMinutes * 60) }
}

struct SessionSnapshot: Codable, Equatable {
    var phase: SessionPhase
    var sitStartedAt: Date?
    var restStartedAt: Date?
    var snoozeUntil: Date?
    var mutedDay: String?
    var settings: SitSettings
    var updatedAt: Date
    var updatedBy: DeviceRole
    var lastMacSeenAt: Date?

    static func fresh(role: DeviceRole, settings: SitSettings = .default) -> SessionSnapshot {
        SessionSnapshot(
            phase: .waiting,
            sitStartedAt: nil,
            restStartedAt: nil,
            snoozeUntil: nil,
            mutedDay: nil,
            settings: settings,
            updatedAt: .distantPast,
            updatedBy: role,
            lastMacSeenAt: role == .mac ? Date() : nil
        )
    }

    var isMutedToday: Bool {
        mutedDay == Self.dayStamp(Date())
    }

    static func dayStamp(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.calendar = Calendar.current
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }
}

enum SessionCommand: String, Codable {
    case done
    case snooze
    case muteToday
    case resume
    case startSitting
}

struct SyncEnvelope: Codable {
    enum Kind: String, Codable {
        case snapshot
        case command
        case history
    }

    var kind: Kind
    var snapshot: SessionSnapshot?
    var command: SessionCommand?
    var history: ActivityLogPayload?
    var sentAt: Date
    var sentBy: DeviceRole
}
