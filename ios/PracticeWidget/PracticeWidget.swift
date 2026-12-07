import SwiftUI
import WidgetKit

// Today's practice on the home and lock screen: minutes against the daily
// goal, the streak and today's plan. The app writes a small JSON snapshot to
// the shared app group after every change; the widget only reads it.

private let appGroup = "group.com.odaryuk.practiceTracker"

struct PlanLine: Decodable, Hashable {
    let name: String
    let done: Int
    let minutes: Int
}

struct Snapshot: Decodable {
    let day: String
    let todayMinutes: Int
    let goalMinutes: Int
    let streak: Int
    let plan: [PlanLine]

    static let empty = Snapshot(day: "", todayMinutes: 0, goalMinutes: 20, streak: 0, plan: [])

    static func read() -> Snapshot {
        guard let json = UserDefaults(suiteName: appGroup)?.string(forKey: "today"),
              let data = json.data(using: .utf8),
              let value = try? JSONDecoder().decode(Snapshot.self, from: data)
        else { return .empty }
        return value
    }

    /// The snapshot as it reads on [date]: a day that has passed shows nothing
    /// played yet, and a streak that missed a whole day is gone.
    func on(_ date: Date) -> Snapshot {
        let calendar = Calendar.current
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        guard let stored = formatter.date(from: day) else { return self }
        let today = calendar.startOfDay(for: date)
        let gap = calendar.dateComponents([.day], from: stored, to: today).day ?? 0
        if gap <= 0 { return self }
        // Yesterday's streak still counts today until today ends unplayed.
        let metYesterday = todayMinutes >= goalMinutes
        let carried = (gap == 1 && metYesterday) ? streak : 0
        return Snapshot(day: formatter.string(from: today), todayMinutes: 0,
                        goalMinutes: goalMinutes, streak: carried, plan: [])
    }

    var progress: Double {
        goalMinutes <= 0 ? 0 : min(1, Double(todayMinutes) / Double(goalMinutes))
    }
}

struct DayEntry: TimelineEntry {
    let date: Date
    let snapshot: Snapshot
}

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> DayEntry {
        DayEntry(date: .now, snapshot: Snapshot(
            day: "", todayMinutes: 25, goalMinutes: 45, streak: 6,
            plan: [PlanLine(name: "Groove & Timing", done: 15, minutes: 15),
                   PlanLine(name: "Single Stroke Roll", done: 10, minutes: 20),
                   PlanLine(name: "Paradiddles", done: 0, minutes: 10)]))
    }

    func getSnapshot(in context: Context, completion: @escaping (DayEntry) -> Void) {
        completion(context.isPreview
            ? placeholder(in: context)
            : DayEntry(date: .now, snapshot: Snapshot.read().on(.now)))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<DayEntry>) -> Void) {
        let stored = Snapshot.read()
        let now = Date.now
        // A second entry at midnight, so the morning shows a fresh day even
        // before the app is opened.
        let midnight = Calendar.current.date(
            byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: now))!
        let entries = [
            DayEntry(date: now, snapshot: stored.on(now)),
            DayEntry(date: midnight, snapshot: stored.on(midnight)),
        ]
        completion(Timeline(entries: entries, policy: .after(midnight.addingTimeInterval(60))))
    }
}

// MARK: - Look

private enum Palette {
    static let violet = Color(red: 0xB3 / 255, green: 0x88 / 255, blue: 0xFF / 255)
    static let violetDeep = Color(red: 0x7C / 255, green: 0x3A / 255, blue: 0xED / 255)
    static let lime = Color(red: 0xC9 / 255, green: 0xF2 / 255, blue: 0x5C / 255)
    static let coral = Color(red: 0xFF / 255, green: 0x6A / 255, blue: 0x3D / 255)
    static let dim = Color(red: 0xDC / 255, green: 0xE2 / 255, blue: 0xFF / 255).opacity(0.7)
    static let background = LinearGradient(
        colors: [Color(red: 0x12 / 255, green: 0x1B / 255, blue: 0x44 / 255),
                 Color(red: 0x0A / 255, green: 0x10 / 255, blue: 0x30 / 255),
                 Color(red: 0x05 / 255, green: 0x07 / 255, blue: 0x0F / 255)],
        startPoint: .top, endPoint: .bottom)
}

private func grotesk(_ size: CGFloat, bold: Bool = false) -> Font {
    .custom(bold ? "SpaceGrotesk-Bold" : "SpaceGrotesk-Medium", size: size)
}

struct Ring: View {
    let progress: Double
    var width: CGFloat = 9

    var body: some View {
        ZStack {
            Circle().stroke(Color.white.opacity(0.12), lineWidth: width)
            if progress > 0 {
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(
                        AngularGradient(colors: [Palette.violetDeep, Palette.violet, Palette.violetDeep],
                                        center: .center),
                        style: StrokeStyle(lineWidth: width, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
        }
    }
}

struct StreakBadge: View {
    let streak: Int

    var body: some View {
        HStack(spacing: 3) {
            Image(systemName: "flame.fill")
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(streak > 0 ? Palette.coral : Color.white.opacity(0.35))
            Text(streak == 0 ? "Start a streak" : streak == 1 ? "1 day" : "\(streak) days")
                .font(grotesk(12, bold: true))
                .foregroundStyle(.white)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(streak) day streak")
    }
}

struct MinutesRing: View {
    let snapshot: Snapshot
    var size: CGFloat

    var body: some View {
        ZStack {
            Ring(progress: snapshot.progress, width: size * 0.09)
            VStack(spacing: 0) {
                Text("\(snapshot.todayMinutes)")
                    .font(grotesk(size * 0.3, bold: true))
                    .foregroundStyle(.white)
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                Text("of \(snapshot.goalMinutes) min")
                    .font(grotesk(size * 0.11))
                    .foregroundStyle(Palette.dim)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .padding(size * 0.14)
        }
        .frame(width: size, height: size)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(snapshot.todayMinutes) of \(snapshot.goalMinutes) minutes today")
    }
}

struct SmallView: View {
    let snapshot: Snapshot

    var body: some View {
        VStack(spacing: 8) {
            MinutesRing(snapshot: snapshot, size: 96)
            StreakBadge(streak: snapshot.streak)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct PlanRow: View {
    let line: PlanLine

    var body: some View {
        let finished = line.done >= line.minutes
        HStack(spacing: 6) {
            Image(systemName: finished ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(finished ? Palette.violet : Color.white.opacity(0.3))
            Text(line.name)
                .font(grotesk(13))
                .foregroundStyle(finished ? Color.white.opacity(0.5) : .white)
                .strikethrough(finished)
                .lineLimit(1)
            Spacer(minLength: 4)
            Text("\(line.done)/\(line.minutes)")
                .font(grotesk(12))
                .foregroundStyle(finished ? Palette.violet : Palette.dim)
                .monospacedDigit()
        }
    }
}

struct MediumView: View {
    let snapshot: Snapshot

    var body: some View {
        HStack(spacing: 16) {
            VStack(spacing: 8) {
                MinutesRing(snapshot: snapshot, size: 92)
                StreakBadge(streak: snapshot.streak)
            }
            VStack(alignment: .leading, spacing: 7) {
                Text("Today's plan")
                    .font(grotesk(14, bold: true))
                    .foregroundStyle(.white)
                if snapshot.plan.isEmpty {
                    Text(snapshot.todayMinutes >= snapshot.goalMinutes
                         ? "Goal done for today"
                         : "No plan yet\nTap to plan or just start")
                        .font(grotesk(12))
                        .foregroundStyle(Palette.dim)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    ForEach(Array(snapshot.plan.prefix(4).enumerated()), id: \.offset) { _, line in
                        PlanRow(line: line)
                    }
                    if snapshot.plan.count > 4 {
                        Text("+\(snapshot.plan.count - 4) more")
                            .font(grotesk(11))
                            .foregroundStyle(Palette.dim)
                    }
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

struct CircularView: View {
    let snapshot: Snapshot

    var body: some View {
        Gauge(value: snapshot.progress) {
            Text("min")
        } currentValueLabel: {
            Text("\(snapshot.todayMinutes)")
        }
        .gaugeStyle(.accessoryCircularCapacity)
        .accessibilityLabel("\(snapshot.todayMinutes) of \(snapshot.goalMinutes) minutes today")
    }
}

struct RectangularView: View {
    let snapshot: Snapshot

    var body: some View {
        let next = snapshot.plan.first { $0.done < $0.minutes }
        VStack(alignment: .leading, spacing: 1) {
            Text("\(snapshot.todayMinutes) of \(snapshot.goalMinutes) min")
                .font(.headline)
            if let next {
                Text("Next: \(next.name)").lineLimit(1)
            } else {
                Text(snapshot.streak == 1 ? "1 day streak" : "\(snapshot.streak) day streak")
            }
            ProgressView(value: snapshot.progress)
        }
    }
}

struct PracticeWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: DayEntry

    var body: some View {
        switch family {
        case .accessoryCircular: CircularView(snapshot: entry.snapshot)
        case .accessoryRectangular: RectangularView(snapshot: entry.snapshot)
        case .systemMedium: MediumView(snapshot: entry.snapshot)
        default: SmallView(snapshot: entry.snapshot)
        }
    }
}

struct TodayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "today", provider: Provider()) { entry in
            PracticeWidgetView(entry: entry)
                .containerBackground(for: .widget) { Palette.background }
        }
        .configurationDisplayName("Today")
        .description("Your minutes, streak and today's plan")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular])
    }
}

@main
struct PracticeWidgets: WidgetBundle {
    var body: some Widget { TodayWidget() }
}
