import SwiftUI
import WidgetKit

/// Must match `kWidgetAppGroupId` / `kWidgetDataKey` in
/// `lib/features/widget/domain/widget_providers.dart`, and the App Group must
/// be enabled on BOTH the Runner target and this extension. If either side
/// differs the widgets read nothing and render their empty state forever, with
/// no error anywhere, so these are the first thing to check if one looks dead.
private let appGroupId = "group.com.lovinity.lovinity"
private let snapshotKey = "lovinity_snapshot"

struct LovinityEntry: TimelineEntry {
    let date: Date
    let snapshot: LovinitySnapshot?
}

/// One provider for every widget: they all read the same snapshot.
struct LovinityProvider: TimelineProvider {
    func placeholder(in context: Context) -> LovinityEntry {
        LovinityEntry(date: Date(), snapshot: nil)
    }

    func getSnapshot(in context: Context, completion: @escaping (LovinityEntry) -> Void) {
        completion(LovinityEntry(date: Date(), snapshot: LovinitySnapshot.load(appGroupId: appGroupId, key: snapshotKey)))
    }

    /// Fifteen-minute entries over four hours: WidgetKit cannot re-render on
    /// its own, so the prayer countdown, "2h ago" and "Tomorrow" stay honest
    /// only through entries supplied in advance. Each entry carries the SAME
    /// snapshot; counts are never extrapolated, which would mean the widget
    /// inventing prayer check-ins.
    func getTimeline(in context: Context, completion: @escaping (Timeline<LovinityEntry>) -> Void) {
        let snapshot = LovinitySnapshot.load(appGroupId: appGroupId, key: snapshotKey)
        let now = Date()
        let entries = stride(from: 0, to: 240, by: 15).map {
            LovinityEntry(date: Calendar.current.date(byAdding: .minute, value: $0, to: now) ?? now, snapshot: snapshot)
        }
        completion(Timeline(entries: entries, policy: .atEnd))
    }
}

/// Opens [route] in the app; Dart reads it back in `widgetTapRoute`.
private func link(_ route: String) -> URL {
    URL(string: "lovinity://widget\(route)?homeWidget")!
}

// MARK: Shared chrome

/// Card, eyebrow and empty state shared by every widget, in the app theme.
struct LovCard<Content: View>: View {
    let entry: LovinityEntry
    let eyebrow: String
    let route: String
    @ViewBuilder let content: (LovinitySnapshot, LovPalette) -> Content

    var body: some View {
        let p = LovPalette(entry.snapshot?.palette)
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 5) {
                LovMark().fill(p.accent, style: FillStyle(eoFill: true)).frame(width: 14, height: 14)
                Text(eyebrow.uppercased())
                    .font(LovFont.label(10))
                    .tracking(0.9)
                    .foregroundColor(p.accent)
            }
            if let s = entry.snapshot {
                content(s, p)
            } else {
                // Nothing written yet. Say so, rather than zeros that would
                // read as "you have prayed nothing today".
                Text("Open Lovinity to bring this to life.")
                    .font(LovFont.body(13))
                    .foregroundColor(p.muted)
            }
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .widgetURL(link(route))
        .lovBackground(p.bg)
    }
}

/// The one-colour logo on a 24-point grid (website/brand/v3/build.py).
struct LovMark: Shape {
    private static let rings: [[(CGFloat, CGFloat)]] = [
        [(20.16, 9.55), (19.08, 9.33), (18.38, 9.06), (17.78, 8.68), (17.28, 8.21), (16.87, 7.65), (16.66, 7.21), (16.41, 6.48), (16.27, 5.65), (16.12, 6.48), (15.88, 7.21), (15.54, 7.85), (15.10, 8.38), (14.56, 8.82), (13.93, 9.16), (13.20, 9.40), (12.37, 9.55), (13.20, 9.70), (13.93, 9.94), (14.56, 10.28), (15.10, 10.72), (15.54, 11.26), (15.88, 11.89), (16.12, 12.62), (16.27, 13.45), (16.41, 12.62), (16.66, 11.89), (16.87, 11.46), (17.28, 10.89), (17.78, 10.42), (18.61, 9.94), (19.34, 9.70)],
        [(6.31, 2.07), (6.31, 12.24), (6.26, 12.60), (6.01, 13.12), (5.59, 13.49), (5.25, 13.63), (4.53, 13.77), (3.94, 13.96), (3.37, 14.23), (2.84, 14.58), (2.10, 15.28), (1.52, 16.14), (1.27, 16.72), (1.09, 17.34), (1.00, 18.07), (1.02, 18.70), (1.12, 19.33), (1.31, 19.94), (1.58, 20.51), (1.92, 21.05), (2.34, 21.53), (2.82, 21.95), (3.35, 22.30), (3.92, 22.58), (4.53, 22.77), (5.05, 22.87), (5.69, 22.90), (6.32, 22.85), (7.18, 22.64), (7.99, 22.26), (12.00, 19.46), (15.90, 22.19), (16.49, 22.50), (17.18, 22.75), (18.21, 22.90), (19.23, 22.82), (20.20, 22.53), (20.74, 22.25), (21.16, 21.97), (21.57, 21.62), (21.98, 21.17), (22.29, 20.73), (22.58, 20.20), (22.78, 19.70), (22.92, 19.11), (23.00, 18.07), (22.93, 17.46), (22.81, 16.94), (22.59, 16.37), (22.34, 15.90), (22.00, 15.40), (21.64, 15.00), (21.18, 14.59), (20.74, 14.29), (19.84, 13.88), (18.85, 13.67), (17.93, 13.66), (16.96, 13.86), (16.37, 14.09), (15.82, 14.41), (12.00, 17.08), (9.89, 15.60), (9.54, 15.28), (9.24, 14.92), (8.99, 14.52), (8.81, 14.09), (8.68, 13.63), (8.63, 13.17), (8.62, 1.10)],
        [(16.87, 16.02), (17.33, 15.78), (17.83, 15.62), (18.42, 15.57), (18.93, 15.63), (19.43, 15.79), (19.88, 16.03), (20.28, 16.37), (20.61, 16.77), (20.86, 17.22), (21.01, 17.72), (21.07, 18.24), (21.01, 18.82), (20.86, 19.32), (20.61, 19.78), (20.28, 20.18), (19.88, 20.51), (19.29, 20.81), (18.71, 20.95), (18.05, 20.95), (17.47, 20.82), (16.87, 20.52), (13.72, 18.30), (13.73, 18.23)],
        [(7.13, 20.52), (6.67, 20.77), (6.17, 20.92), (5.58, 20.97), (5.07, 20.91), (4.57, 20.76), (4.12, 20.51), (3.72, 20.18), (3.39, 19.78), (3.14, 19.32), (2.99, 18.82), (2.93, 18.31), (2.99, 17.72), (3.14, 17.22), (3.39, 16.77), (3.72, 16.37), (4.12, 16.03), (4.71, 15.73), (5.29, 15.59), (5.95, 15.59), (6.53, 15.72), (7.13, 16.02), (10.28, 18.25), (10.27, 18.31)],
    ]

    func path(in rect: CGRect) -> Path {
        let k = min(rect.width, rect.height) / 24
        var path = Path()
        for ring in Self.rings {
            path.addLines(ring.map { CGPoint(x: rect.minX + $0.0 * k, y: rect.minY + $0.1 * k) })
            path.closeSubpath()
        }
        return path
    }
}

/// An inner surface tile, like the app's cards.
struct LovTile<Content: View>: View {
    let p: LovPalette
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 2, content: content)
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(p.surface))
    }
}

extension View {
    @ViewBuilder
    func lovBackground(_ color: Color) -> some View {
        if #available(iOSApplicationExtension 17.0, *) {
            containerBackground(color, for: .widget)
        } else {
            padding(16).background(color)
        }
    }
}

// MARK: Prayer

struct PrayerView: View {
    let entry: LovinityEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        LovCard(entry: entry, eyebrow: "Next prayer", route: "/home/prayer") { s, p in
            let next = s.prayer(at: entry.date)
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(next.name).font(LovFont.display(family == .systemSmall ? 24 : 28)).foregroundColor(p.text)
                Text(next.eta).font(LovFont.body(13)).foregroundColor(p.muted)
            }
            .lineLimit(1)
            if family == .systemSmall {
                VStack(spacing: 6) { tiles(s, p) }
            } else {
                HStack(spacing: 8) { tiles(s, p) }
            }
            let attribution = s.dayAttribution(at: entry.date)
            if !attribution.isEmpty {
                Text(attribution).font(LovFont.body(10)).foregroundColor(p.muted).lineLimit(1)
            }
        }
    }

    @ViewBuilder
    private func tiles(_ s: LovinitySnapshot, _ p: LovPalette) -> some View {
        LovTile(p: p) { counts(s.ownName, s.ownCount, p.accent, p) }
        LovTile(p: p) { counts(s.spouseName, s.spouseCount, p.partner, p) }
    }

    private func counts(_ name: String, _ count: Int, _ color: Color, _ p: LovPalette) -> some View {
        HStack(spacing: 6) {
            Text(name).font(LovFont.label(11)).foregroundColor(p.muted).lineLimit(1)
            Spacer(minLength: 4)
            HStack(spacing: 3) {
                ForEach(0..<5, id: \.self) { i in
                    Circle().fill(i < count ? color : p.line).frame(width: 6, height: 6)
                }
            }
            Text("\(min(count, 5))/5").font(LovFont.label(11)).foregroundColor(color)
        }
    }
}

// MARK: Verse

struct VerseView: View {
    let entry: LovinityEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        let large = family == .systemLarge
        LovCard(entry: entry, eyebrow: "Verse of the day", route: "/home/verse") { s, p in
            if let text = s.verseText, !text.isEmpty {
                if let arabic = s.verseArabic, !arabic.isEmpty {
                    Text(arabic)
                        .font(LovFont.arabic(large ? 26 : 19))
                        .foregroundColor(p.text)
                        .multilineTextAlignment(.trailing)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                        .lineLimit(large ? 5 : 2)
                }
                Text(text)
                    .font(LovFont.body(large ? 15 : 12))
                    .foregroundColor(p.text.opacity(0.85))
                    .lineLimit(large ? 8 : 3)
                Text(s.verseReference ?? "").font(LovFont.label(11)).foregroundColor(p.accent)
            } else {
                Text("Today's verse arrives when you next open Lovinity.")
                    .font(LovFont.body(13)).foregroundColor(p.muted)
            }
        }
    }
}

// MARK: Moments

struct MomentsView: View {
    let entry: LovinityEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        // Straight into the camera until you've shared today, as the nudge does.
        let route = entry.snapshot?.ownMomentToday == true ? "/moments" : "/moments/camera"
        LovCard(entry: entry, eyebrow: "Moments · today", route: route) { s, p in
            if family == .systemSmall {
                VStack(spacing: 6) { tiles(s, p) }
            } else {
                HStack(spacing: 8) { tiles(s, p) }
            }
        }
    }

    @ViewBuilder
    private func tiles(_ s: LovinitySnapshot, _ p: LovPalette) -> some View {
        LovTile(p: p) {
            Text("You").font(LovFont.label(11)).foregroundColor(p.muted)
            Text(s.ownMomentToday ? "Shared ✓" : "Your turn")
                .font(LovFont.display(16)).foregroundColor(s.ownMomentToday ? p.text : p.accent)
            Text(s.ownMomentToday ? "Tap to see today" : "Tap to capture")
                .font(LovFont.body(10)).foregroundColor(p.muted)
        }
        LovTile(p: p) {
            Text(s.spouseName).font(LovFont.label(11)).foregroundColor(p.muted).lineLimit(1)
            Text(theirStatus(s))
                .font(LovFont.display(16))
                .foregroundColor(s.spouseMomentsToday > 0 ? p.partner : p.muted)
            Text(theirHint(s)).font(LovFont.body(10)).foregroundColor(p.muted).lineLimit(2)
        }
    }

    private func theirStatus(_ s: LovinitySnapshot) -> String {
        let n = s.spouseMomentsToday
        if n == 0 { return "Nothing yet" }
        // Veiled, exactly as in the app: share yours to see theirs.
        if !s.ownMomentToday { return n == 1 ? "1 veiled" : "\(n) veiled" }
        return n == 1 ? "1 moment" : "\(n) moments"
    }

    private func theirHint(_ s: LovinitySnapshot) -> String {
        let ago = LovinitySnapshot.ago(s.spouseMomentAtIso, from: entry.date)
        if s.spouseMomentsToday == 0 { return "today" }
        if !s.ownMomentToday { return "Share yours to see · \(ago)" }
        if let caption = s.spouseMomentCaption, !caption.isEmpty { return "“\(caption)”" }
        return ago
    }
}

// MARK: Plans

struct PlansView: View {
    let entry: LovinityEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        LovCard(entry: entry, eyebrow: "Plans", route: "/home/calendar") { s, p in
            let events = Array(s.upcomingEvents(at: entry.date).prefix(family == .systemLarge ? 4 : 2))
            if events.isEmpty {
                Text("Nothing on the calendar yet").font(LovFont.body(13)).foregroundColor(p.muted)
            }
            ForEach(events.indices, id: \.self) { i in
                HStack(spacing: 8) {
                    Text(LovinitySnapshot.relativeDay(events[i]["date"] ?? "", from: entry.date))
                        .font(LovFont.label(11)).foregroundColor(p.accent)
                        .frame(width: 70, alignment: .leading)
                    Text(events[i]["title"] ?? "").font(LovFont.body(13)).foregroundColor(p.text).lineLimit(1)
                }
            }
            let meals = s.todaysMeals(at: entry.date)
            if !meals.isEmpty {
                Text(meals).font(LovFont.body(11)).foregroundColor(p.muted).lineLimit(1)
            }
            Link(destination: link("/home/groceries")) {
                LovTile(p: p) {
                    Text(s.groceryLeft == 0 ? "Shopping list is clear" : "Shopping · \(s.groceryLeft) left")
                        .font(LovFont.label(12)).foregroundColor(p.text)
                    Text(s.groceryNext.isEmpty ? "Tap to add something" : s.groceryNext.joined(separator: ", "))
                        .font(LovFont.body(11)).foregroundColor(p.muted).lineLimit(1)
                }
            }
        }
    }
}

// MARK: Letters

/// Metadata only: letter content is end-to-end encrypted and stays in the app.
struct LettersView: View {
    let entry: LovinityEntry

    var body: some View {
        LovCard(entry: entry, eyebrow: "Letters", route: "/home/letters") { s, p in
            let line = headline(s)
            Text(line.title).font(LovFont.body(13)).foregroundColor(p.text).lineLimit(2)
            Text(line.big).font(LovFont.display(24)).foregroundColor(p.partner).lineLimit(1).minimumScaleFactor(0.7)
            Text(s.lettersSealed == 0 ? "No letters sealed" : "\(s.lettersSealed) sealed by you")
                .font(LovFont.body(10)).foregroundColor(p.muted)
        }
    }

    private func headline(_ s: LovinitySnapshot) -> (title: String, big: String) {
        let now = entry.date
        if let theirs = LovinitySnapshot.parseIso(s.spouseLetterAtIso),
           (0...(7 * 86_400.0)).contains(now.timeIntervalSince(theirs)) {
            return ("A letter from \(s.spouseName) opened", LovinitySnapshot.ago(s.spouseLetterAtIso, from: now))
        }
        if let mine = LovinitySnapshot.parseIso(s.nextLetterAtIso), mine > now {
            return ("Your next letter opens", LovinitySnapshot.until(mine, from: now))
        }
        return ("Write to \(s.spouseName)", "for later")
    }
}

// MARK: Widgets
//
// Each `kind` must match a key of `kWidgetKinds` in widget_providers.dart,
// which is how the app asks iOS to reload it. The prayer widget keeps the
// original "LovinityWidget" kind so one already on a home screen survives.

struct PrayerWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "LovinityWidget", provider: LovinityProvider()) { PrayerView(entry: $0) }
            .configurationDisplayName("Prayer")
            .description("Next prayer and both your check-ins.")
            .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct VerseWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "LovinityVerseWidget", provider: LovinityProvider()) { VerseView(entry: $0) }
            .configurationDisplayName("Verse of the day")
            .description("Today's verse, in Arabic and English.")
            .supportedFamilies([.systemMedium, .systemLarge])
    }
}

struct MomentsWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "LovinityMomentsWidget", provider: LovinityProvider()) { MomentsView(entry: $0) }
            .configurationDisplayName("Moments")
            .description("Today's moments from both of you.")
            .supportedFamilies([.systemSmall, .systemMedium])
    }
}

struct PlansWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "LovinityPlansWidget", provider: LovinityProvider()) { PlansView(entry: $0) }
            .configurationDisplayName("Plans")
            .description("Upcoming events, today's meals and the shopping list.")
            .supportedFamilies([.systemMedium, .systemLarge])
    }
}

struct LettersWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "LovinityLettersWidget", provider: LovinityProvider()) { LettersView(entry: $0) }
            .configurationDisplayName("Letters")
            .description("When your sealed letters open.")
            .supportedFamilies([.systemSmall])
    }
}

@main
struct LovinityWidgets: WidgetBundle {
    var body: some Widget {
        PrayerWidget()
        VerseWidget()
        MomentsWidget()
        PlansWidget()
        LettersWidget()
    }
}
