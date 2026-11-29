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
            Text(eyebrow.uppercased())
                .font(LovFont.label(10))
                .tracking(0.9)
                .foregroundColor(p.accent)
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
