import SwiftUI

struct StatsSummaryCard: View {
    @EnvironmentObject private var session: SessionController

    var body: some View {
        Button {
            session.showStats = true
        } label: {
            DayTimeline(spans: today.spans, day: today.day, now: session.now)
                .padding(.horizontal, 4)
                .padding(.vertical, 8)
        }
        .buttonStyle(.plain)
        .focusable(false)
        .focusEffectDisabled()
        .accessibilityLabel("今天的工作和休息进度")
    }

    private var today: DayActivitySummary {
        session.activity.summary(on: session.now, now: session.now)
    }
}

struct StatsView: View {
    @EnvironmentObject private var session: SessionController
    @Environment(\.dismiss) private var dismiss
    @State private var selectedDay = Calendar.current.startOfDay(for: Date())

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack(spacing: 10) {
                        dayCard(title: "今天", summary: today)
                        dayCard(title: "昨天", summary: yesterday)
                    }

                    VStack(alignment: .leading, spacing: 10) {
                        Text("每天")
                            .font(.headline)
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                ForEach(days, id: \.self) { day in
                                    Button {
                                        selectedDay = day
                                    } label: {
                                        Text(ActivityFormat.dayTitle(day, now: session.now))
                                            .font(.system(size: 14, weight: .bold))
                                            .foregroundStyle(selectedDay == day ? Color.black : Theme.text)
                                            .padding(.horizontal, 12)
                                            .padding(.vertical, 8)
                                            .background(selectedDay == day ? Theme.amber : Theme.cardRaised)
                                            .clipShape(Capsule())
                                    }
                                    .buttonStyle(.plain)
                                    .focusable(false)
                                    .focusEffectDisabled()
                                }
                            }
                            .padding(.horizontal, 2)
                        }
                    }

                    dayDetail(selectedSummary)
                }
                .padding(20)
            }
            .background(Theme.bg.ignoresSafeArea())
            .navigationTitle("统计")
            #if os(iOS)
            .navigationBarTitleDisplayMode(.inline)
            #endif
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("完成") { dismiss() }
                        .fontWeight(.bold)
                }
            }
            .onAppear {
                selectedDay = Calendar.current.startOfDay(for: session.now)
            }
        }
        .preferredColorScheme(.dark)
        .focusEffectDisabled()
    }

    private var today: DayActivitySummary {
        session.activity.summary(on: session.now, now: session.now)
    }

    private var yesterday: DayActivitySummary {
        let day = Calendar.current.date(byAdding: .day, value: -1, to: session.now) ?? session.now
        return session.activity.summary(on: day, now: session.now)
    }

    private var days: [Date] {
        session.activity.visibleDays(now: session.now)
    }

    private var selectedSummary: DayActivitySummary {
        session.activity.summary(on: selectedDay, now: session.now)
    }

    private func dayCard(title: String, summary: DayActivitySummary) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Theme.secondary)
            Text("\(summary.restCount) 次休息")
                .font(.system(size: 22, weight: .bold, design: .rounded))
            Text("休息 \(ActivityFormat.duration(summary.restSeconds))")
                .foregroundStyle(Theme.go)
            Text("工作 \(ActivityFormat.duration(summary.workSeconds))")
                .foregroundStyle(Theme.amber)
        }
        .font(.system(size: 14, weight: .semibold))
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func dayDetail(_ summary: DayActivitySummary) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(ActivityFormat.dayTitle(summary.day, now: session.now))
                    .font(.headline)
                Spacer()
                Text("休息 \(summary.restCount) 次 · \(ActivityFormat.duration(summary.restSeconds))")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Theme.secondary)
            }

            DayTimeline(spans: summary.spans, day: summary.day, now: session.now, labeled: true)

            HStack(spacing: 14) {
                legend(color: Theme.amber, title: "工作")
                legend(color: Theme.go, title: "休息")
            }

            if summary.spans.isEmpty {
                Text("这一天还没有工作和休息记录")
                    .font(.subheadline)
                    .foregroundStyle(Theme.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 8)
            } else {
                VStack(spacing: 8) {
                    ForEach(summary.spans) { span in
                        HStack(spacing: 12) {
                            RoundedRectangle(cornerRadius: 4, style: .continuous)
                                .fill(span.kind == .rest ? Theme.go : Theme.amber)
                                .frame(width: 8, height: 36)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(span.kind.title)
                                    .font(.system(size: 16, weight: .bold))
                                Text(ActivityFormat.range(span))
                                    .font(.footnote)
                                    .foregroundStyle(Theme.secondary)
                            }
                            Spacer()
                            Text(ActivityFormat.duration(span.duration))
                                .font(.system(size: 14, weight: .semibold, design: .rounded))
                                .foregroundStyle(span.kind == .rest ? Theme.go : Theme.amber)
                        }
                        .padding(12)
                        .background(Theme.cardRaised)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                }
            }
        }
        .padding(16)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private func legend(color: Color, title: String) -> some View {
        HStack(spacing: 6) {
            Circle().fill(color).frame(width: 8, height: 8)
            Text(title)
                .font(.caption)
                .foregroundStyle(Theme.secondary)
        }
    }
}

struct DayTimeline: View {
    var spans: [ClippedActivitySpan]
    var day: Date
    var now: Date
    var labeled: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Theme.cardRaised)
                    ForEach(spans) { span in
                        Capsule()
                            .fill(span.kind == .rest ? Theme.go : Theme.amber)
                            .frame(width: barWidth(span, total: geo.size.width), height: labeled ? 18 : 14)
                            .offset(x: barOffset(span, total: geo.size.width))
                    }
                    if Calendar.current.isDate(day, inSameDayAs: now) {
                        Rectangle()
                            .fill(Color.white.opacity(0.85))
                            .frame(width: 2, height: labeled ? 22 : 18)
                            .offset(x: nowOffset(total: geo.size.width))
                    }
                }
            }
            .frame(height: labeled ? 24 : 18)

            if labeled {
                HStack {
                    Text("00:00")
                    Spacer()
                    Text("06:00")
                    Spacer()
                    Text("12:00")
                    Spacer()
                    Text("18:00")
                    Spacer()
                    Text("24:00")
                }
                .font(.caption2)
                .foregroundStyle(Theme.secondary)
            }
        }
    }

    private func barOffset(_ span: ClippedActivitySpan, total: CGFloat) -> CGFloat {
        CGFloat(fraction(span.startedAt)) * total
    }

    private func barWidth(_ span: ClippedActivitySpan, total: CGFloat) -> CGFloat {
        max(8, CGFloat(span.duration / dayLength) * total)
    }

    private func nowOffset(total: CGFloat) -> CGFloat {
        min(max(0, CGFloat(fraction(now)) * total - 1), max(0, total - 2))
    }

    private func fraction(_ date: Date) -> Double {
        let start = Calendar.current.startOfDay(for: day)
        return min(1, max(0, date.timeIntervalSince(start) / dayLength))
    }

    private var dayLength: TimeInterval { 24 * 60 * 60 }
}
