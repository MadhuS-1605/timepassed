import WidgetKit
import SwiftUI
import ActivityKit

// Countdown, Habits and lock-screen widgets + the Focus Live Activity.
// Data comes from the App Group keys the web app mirrors:
//   widget_events  [{id, title, date(ISO)}]          (Events page)
//   widget_habits  [{id, name, streak, completedDates["YYYY-MM-DD" UTC]}]

private func parseISO(_ s: String) -> Date? {
    let f = ISO8601DateFormatter()
    f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
    return f.date(from: s) ?? ISO8601DateFormatter().date(from: s)
}

private func jsonArray(_ key: String) -> [[String: Any]] {
    guard let raw = SharedData.string(key), let data = raw.data(using: .utf8) else { return [] }
    return (try? JSONSerialization.jsonObject(with: data) as? [[String: Any]]) ?? []
}

private func daysUntil(_ d: Date, from now: Date) -> Int {
    let cal = Calendar.current
    return cal.dateComponents([.day], from: cal.startOfDay(for: now), to: cal.startOfDay(for: d)).day ?? 0
}

/// Habits store UTC day keys (JS toISOString), so match that here.
private func utcDayKey(_ d: Date) -> String {
    let f = DateFormatter()
    f.timeZone = TimeZone(identifier: "UTC")
    f.locale = Locale(identifier: "en_US_POSIX")
    f.dateFormat = "yyyy-MM-dd"
    return f.string(from: d)
}

private func yearFraction(_ now: Date) -> Double {
    let cal = Calendar.current
    guard let year = cal.dateInterval(of: .year, for: now) else { return 0 }
    return now.timeIntervalSince(year.start) / year.duration
}

// MARK: - Entry + provider (one provider feeds all three widgets)

struct MoreEntry: TimelineEntry {
    let date: Date
    let eventTitle: String?
    let eventDate: Date?
    let habitsDone: Int
    let habitsTotal: Int
    let bestStreak: Int
}

struct MoreProvider: TimelineProvider {
    func placeholder(in context: Context) -> MoreEntry {
        MoreEntry(date: Date(), eventTitle: "Trip", eventDate: Date().addingTimeInterval(86400 * 12),
                  habitsDone: 2, habitsTotal: 3, bestStreak: 12)
    }
    func getSnapshot(in context: Context, completion: @escaping (MoreEntry) -> Void) {
        completion(load(Date()))
    }
    func getTimeline(in context: Context, completion: @escaping (Timeline<MoreEntry>) -> Void) {
        let now = Date()
        // Hourly entries keep day counts and year % fresh without the app open.
        let entries = (0..<6).map { load(now.addingTimeInterval(Double($0) * 3600)) }
        completion(Timeline(entries: entries, policy: .atEnd))
    }

    private func load(_ now: Date) -> MoreEntry {
        let next = jsonArray("widget_events")
            .compactMap { e -> (String, Date)? in
                guard let t = e["title"] as? String, let s = e["date"] as? String, let d = parseISO(s) else { return nil }
                return (t, d)
            }
            .filter { $0.1 > now }
            .min { $0.1 < $1.1 }
        let habits = jsonArray("widget_habits")
        let today = utcDayKey(now)
        let done = habits.filter { (($0["completedDates"] as? [String]) ?? []).contains(today) }.count
        let best = habits.map { ($0["streak"] as? Int) ?? 0 }.max() ?? 0
        return MoreEntry(date: now, eventTitle: next?.0, eventDate: next?.1,
                         habitsDone: done, habitsTotal: habits.count, bestStreak: best)
    }
}

/// Dark brand background on the home screen; system-provided on the lock screen.
struct FamilyBackground: ViewModifier {
    @Environment(\.widgetFamily) var family
    func body(content: Content) -> some View {
        switch family {
        case .accessoryCircular, .accessoryRectangular, .accessoryInline:
            content.containerBackground(for: .widget) { Color.clear }
        default:
            content.containerBackground(for: .widget) { WidgetBackground() }
        }
    }
}

// MARK: - Countdown

struct CountdownView: View {
    @Environment(\.widgetFamily) var family
    let entry: MoreEntry

    var body: some View {
        if let title = entry.eventTitle, let date = entry.eventDate {
            let days = max(0, daysUntil(date, from: entry.date))
            switch family {
            case .accessoryInline:
                Text("\(title) in \(days)d")
            case .accessoryCircular:
                VStack(spacing: 0) {
                    Text("\(days)").font(.system(size: 20, weight: .heavy))
                    Text("DAYS").font(.system(size: 8, weight: .bold))
                }
            case .accessoryRectangular:
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).font(.headline).lineLimit(1)
                    Text(days == 0 ? "Today" : "\(days) day\(days == 1 ? "" : "s") to go")
                    Text(date, style: .date).font(.caption2).opacity(0.7)
                }
            default:
                VStack(alignment: .leading, spacing: 4) {
                    Text("COUNTDOWN").font(.system(size: 9, weight: .semibold)).tracking(2)
                        .foregroundColor(WidgetTheme.textSecondary)
                    Text(title).font(.system(size: 14, weight: .heavy))
                        .foregroundColor(WidgetTheme.textPrimary).lineLimit(2)
                    Spacer()
                    Text("\(days)").font(.system(size: 38, weight: .heavy))
                        .foregroundColor(WidgetTheme.accent).minimumScaleFactor(0.5)
                    Text(days == 1 ? "DAY TO GO" : "DAYS TO GO").font(.system(size: 9, weight: .bold)).tracking(2)
                        .foregroundColor(WidgetTheme.textSecondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
            }
        } else {
            switch family {
            case .accessoryInline, .accessoryCircular, .accessoryRectangular:
                Text("No countdowns")
            default:
                Text("Add a countdown in TimePassed → Events")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(WidgetTheme.textPrimary).padding(14)
            }
        }
    }
}

struct CountdownWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "CountdownWidget", provider: MoreProvider()) { entry in
            CountdownView(entry: entry).modifier(FamilyBackground())
        }
        .configurationDisplayName("Next Countdown")
        .description("Days until your next event.")
        .supportedFamilies([.systemSmall, .accessoryCircular, .accessoryRectangular, .accessoryInline])
        .contentMarginsDisabled()
    }
}

// MARK: - Habits

struct HabitsView: View {
    @Environment(\.widgetFamily) var family
    let entry: MoreEntry

    var body: some View {
        let frac = entry.habitsTotal > 0 ? Double(entry.habitsDone) / Double(entry.habitsTotal) : 0
        switch family {
        case .accessoryInline:
            Text("🔥 \(entry.bestStreak) · \(entry.habitsDone)/\(entry.habitsTotal) habits")
        case .accessoryCircular:
            Gauge(value: frac) { Text("🔥") } currentValueLabel: { Text("\(entry.habitsDone)/\(entry.habitsTotal)") }
                .gaugeStyle(.accessoryCircularCapacity)
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 1) {
                Text("Habits").font(.headline)
                Text("\(entry.habitsDone) of \(entry.habitsTotal) done today")
                Text("🔥 \(entry.bestStreak)-day best streak").font(.caption2).opacity(0.7)
            }
        default:
            VStack(alignment: .leading, spacing: 6) {
                Text("HABITS").font(.system(size: 9, weight: .semibold)).tracking(2)
                    .foregroundColor(WidgetTheme.textSecondary)
                Spacer()
                Text("\(entry.habitsDone)/\(entry.habitsTotal)").font(.system(size: 34, weight: .heavy))
                    .foregroundColor(WidgetTheme.textPrimary)
                ProgressView(value: frac).tint(WidgetTheme.accent)
                Text("🔥 \(entry.bestStreak) day streak").font(.system(size: 11, weight: .bold))
                    .foregroundColor(.orange)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
        }
    }
}

struct HabitsWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "HabitsWidget", provider: MoreProvider()) { entry in
            HabitsView(entry: entry).modifier(FamilyBackground())
        }
        .configurationDisplayName("Habits")
        .description("Today's habits and your best streak.")
        .supportedFamilies([.systemSmall, .accessoryCircular, .accessoryRectangular, .accessoryInline])
        .contentMarginsDisabled()
    }
}

// MARK: - Year progress on the lock screen

struct YearLockView: View {
    @Environment(\.widgetFamily) var family
    let entry: MoreEntry

    var body: some View {
        let frac = yearFraction(entry.date)
        let pct = Int(frac * 100)
        let year = Calendar.current.component(.year, from: entry.date)
        let nextYear = Calendar.current.date(from: DateComponents(year: year + 1)) ?? entry.date
        switch family {
        case .accessoryInline:
            Text("\(String(year)) is \(pct)% done")
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 2) {
                Text("\(String(year)) · \(pct)%").font(.headline)
                ProgressView(value: frac)
                Text("\(daysUntil(nextYear, from: entry.date)) days left").font(.caption2).opacity(0.7)
            }
        default:
            Gauge(value: frac) { Text(String(year)) } currentValueLabel: { Text("\(pct)%") }
                .gaugeStyle(.accessoryCircularCapacity)
        }
    }
}

struct YearLockWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "YearLockWidget", provider: MoreProvider()) { entry in
            YearLockView(entry: entry).containerBackground(for: .widget) { Color.clear }
        }
        .configurationDisplayName("Year Progress (Lock Screen)")
        .description("How much of the year has passed.")
        .supportedFamilies([.accessoryCircular, .accessoryRectangular, .accessoryInline])
    }
}

// MARK: - Focus timer Live Activity

struct FocusLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: FocusActivityAttributes.self) { context in
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(context.attributes.title.uppercased()).font(.caption.bold()).tracking(2).opacity(0.7)
                    Text(timerInterval: Date()...max(Date(), context.state.endsAt), countsDown: true)
                        .font(.system(size: 40, weight: .heavy)).monospacedDigit()
                }
                Spacer()
                Image(systemName: "timer").font(.title).foregroundColor(WidgetTheme.accent)
            }
            .padding()
            .foregroundColor(.white)
            .activityBackgroundTint(Color.black.opacity(0.85))
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label(context.attributes.title, systemImage: "timer").font(.caption.bold())
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(timerInterval: Date()...max(Date(), context.state.endsAt), countsDown: true)
                        .monospacedDigit().font(.title3.bold()).frame(width: 80)
                }
            } compactLeading: {
                Image(systemName: "timer").foregroundColor(WidgetTheme.accent)
            } compactTrailing: {
                Text(timerInterval: Date()...max(Date(), context.state.endsAt), countsDown: true)
                    .monospacedDigit().frame(width: 44)
            } minimal: {
                Image(systemName: "timer").foregroundColor(WidgetTheme.accent)
            }
        }
    }
}
