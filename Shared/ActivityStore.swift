import Combine
import Foundation

/// 记录工作和休息时段，供统计页按天展示。
@MainActor
final class ActivityStore: ObservableObject {
    @Published private(set) var spans: [ActivitySpan] = []

    var onChange: (() -> Void)?

    private let storageKey = "sitbreak.activity"
    private let keepDays = 30

    init() {
        if let data = UserDefaults.standard.data(forKey: storageKey),
           let saved = try? JSONDecoder().decode([ActivitySpan].self, from: data) {
            spans = Self.coalesce(saved)
        }
        prune(now: Date())
    }

    var payload: ActivityLogPayload {
        ActivityLogPayload(spans: spans, updatedAt: Date())
    }

    func track(from previous: SessionSnapshot, to next: SessionSnapshot, now: Date) {
        let oldKind = previous.isMutedToday ? nil : previous.phase.activityKind
        let newKind = next.isMutedToday ? nil : next.phase.activityKind
        guard oldKind != newKind else { return }

        if oldKind != nil {
            closeOpen(at: now)
        }
        if let newKind {
            let start: Date
            switch newKind {
            case .work:
                start = next.sitStartedAt ?? now
            case .rest:
                start = next.restStartedAt ?? now
            }
            open(kind: newKind, at: min(start, now))
        }
        commit()
    }

    func reconcile(with snapshot: SessionSnapshot, now: Date) {
        let before = spans
        prune(now: now)
        let kind = snapshot.isMutedToday ? nil : snapshot.phase.activityKind
        if let open = openSpan {
            if kind == open.kind {
                if spans != before {
                    persist()
                }
                return
            }
            closeOpen(at: snapshot.updatedAt == .distantPast ? now : min(snapshot.updatedAt, now))
        }
        if let kind {
            let start: Date
            switch kind {
            case .work:
                start = snapshot.sitStartedAt ?? now
            case .rest:
                start = snapshot.restStartedAt ?? now
            }
            open(kind: kind, at: min(start, now))
        }
        commit(notify: spans != before && onChange != nil)
    }

    @discardableResult
    func merge(_ remote: [ActivitySpan]) -> Bool {
        let next = Self.coalesce(spans + remote)
        guard next != spans else { return false }
        spans = next
        prune(now: Date())
        persist()
        onChange?()
        return true
    }

    func summary(on day: Date, now: Date, calendar: Calendar = .current) -> DayActivitySummary {
        let clipped = clippedSpans(on: day, now: now, calendar: calendar)
        let startOfDay = calendar.startOfDay(for: day)
        let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay) ?? startOfDay
        let restCount = spans.filter { span in
            span.kind == .rest && span.startedAt >= startOfDay && span.startedAt < endOfDay
        }.count
        return DayActivitySummary(
            day: startOfDay,
            restCount: restCount,
            restSeconds: clipped.filter { $0.kind == .rest }.reduce(0) { $0 + $1.duration },
            workSeconds: clipped.filter { $0.kind == .work }.reduce(0) { $0 + $1.duration },
            spans: clipped
        )
    }

    func visibleDays(now: Date, calendar: Calendar = .current) -> [Date] {
        let today = calendar.startOfDay(for: now)
        var days = Set<Date>([today])
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: today) {
            days.insert(yesterday)
        }
        for span in spans {
            days.insert(calendar.startOfDay(for: span.startedAt))
            days.insert(calendar.startOfDay(for: span.endDate(now: now)))
        }
        return days.sorted(by: >)
    }

    func clippedSpans(on day: Date, now: Date, calendar: Calendar = .current) -> [ClippedActivitySpan] {
        let startOfDay = calendar.startOfDay(for: day)
        guard let endOfDay = calendar.date(byAdding: .day, value: 1, to: startOfDay) else { return [] }
        return spans.compactMap { span in
            let start = max(span.startedAt, startOfDay)
            let end = min(span.endDate(now: now), endOfDay)
            guard end > start else { return nil }
            return ClippedActivitySpan(
                id: span.id,
                kind: span.kind,
                startedAt: start,
                endedAt: end,
                ongoing: span.endedAt == nil && endOfDay > now
            )
        }
        .sorted { $0.startedAt < $1.startedAt }
    }

    private var openSpan: ActivitySpan? {
        spans.last { $0.endedAt == nil }
    }

    private func open(kind: ActivityKind, at start: Date) {
        closeOpen(at: start)
        spans.append(ActivitySpan(id: UUID(), kind: kind, startedAt: start, endedAt: nil))
    }

    private func closeOpen(at date: Date) {
        for index in spans.indices where spans[index].endedAt == nil {
            spans[index].endedAt = max(date, spans[index].startedAt)
        }
    }

    private func commit(notify: Bool = true) {
        spans = Self.coalesce(spans)
        prune(now: Date())
        persist()
        if notify {
            onChange?()
        }
    }

    private func persist() {
        if let data = try? JSONEncoder().encode(spans) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
    }

    private func prune(now: Date) {
        let cutoff = Calendar.current.date(byAdding: .day, value: -keepDays, to: now) ?? now
        let kept = spans.filter { $0.endDate(now: now) >= cutoff }
        if kept != spans {
            spans = kept
            persist()
        }
    }

    static func coalesce(_ input: [ActivitySpan]) -> [ActivitySpan] {
        var byID: [UUID: ActivitySpan] = [:]
        for span in input {
            if let existing = byID[span.id] {
                byID[span.id] = preferred(existing, span)
            } else {
                byID[span.id] = span
            }
        }

        let sorted = byID.values.sorted {
            if $0.startedAt == $1.startedAt {
                return $0.id.uuidString < $1.id.uuidString
            }
            return $0.startedAt < $1.startedAt
        }

        var merged: [ActivitySpan] = []
        for span in sorted {
            guard var last = merged.last, last.kind == span.kind, overlapsOrTouches(last, span) else {
                merged.append(span)
                continue
            }
            last.startedAt = min(last.startedAt, span.startedAt)
            last.endedAt = mergedEnd(last.endedAt, span.endedAt)
            if span.id.uuidString < last.id.uuidString {
                last.id = span.id
            }
            merged[merged.count - 1] = last
        }
        return merged
    }

    private static func preferred(_ lhs: ActivitySpan, _ rhs: ActivitySpan) -> ActivitySpan {
        var result = lhs
        result.kind = rhs.kind
        result.startedAt = min(lhs.startedAt, rhs.startedAt)
        result.endedAt = mergedEnd(lhs.endedAt, rhs.endedAt)
        return result
    }

    private static func mergedEnd(_ lhs: Date?, _ rhs: Date?) -> Date? {
        switch (lhs, rhs) {
        case (nil, _), (_, nil):
            return nil
        case let (left?, right?):
            return max(left, right)
        }
    }

    private static func overlapsOrTouches(_ lhs: ActivitySpan, _ rhs: ActivitySpan) -> Bool {
        let leftEnd = lhs.endedAt ?? .distantFuture
        let rightEnd = rhs.endedAt ?? .distantFuture
        return rhs.startedAt <= leftEnd.addingTimeInterval(1) && lhs.startedAt <= rightEnd.addingTimeInterval(1)
    }
}

enum ActivityFormat {
    static func duration(_ seconds: TimeInterval) -> String {
        let total = max(0, Int(seconds.rounded()))
        if total < 60 {
            return "\(total) 秒"
        }
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        if hours > 0 {
            return minutes > 0 ? "\(hours) 小时 \(minutes) 分钟" : "\(hours) 小时"
        }
        return "\(minutes) 分钟"
    }

    static func clock(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }

    static func dayTitle(_ day: Date, now: Date, calendar: Calendar = .current) -> String {
        if calendar.isDate(day, inSameDayAs: now) { return "今天" }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now),
           calendar.isDate(day, inSameDayAs: yesterday) {
            return "昨天"
        }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        formatter.dateFormat = "M月d日 EEE"
        return formatter.string(from: day)
    }

    static func range(_ span: ClippedActivitySpan) -> String {
        let end = span.ongoing ? "现在" : clock(span.endedAt)
        return "\(clock(span.startedAt)) – \(end)"
    }
}
