import Foundation
import SwiftUI

/// The payload the Flutter app writes into the shared App Group container.
///
/// Mirrors `lib/features/widget/data/widget_snapshot.dart`. The two are joined
/// only by this JSON shape, so a field renamed on one side and not the other
/// fails silently. Everything decodes leniently (see `init(from:)`): a missing
/// key falls back to a default rather than blanking every widget.
struct LovinitySnapshot: Decodable {
    var ownName = "You"
    var spouseName = "Your spouse"
    var ownCount = 0
    var spouseCount = 0
    var ownTz = "UTC"
    var spouseTz = "UTC"
    var nextPrayerName: String?
    var nextPrayerAtIso: String?
    var verseText: String?
    var verseReference: String?
    var verseArabic: String?
    var palette: [String: Int64] = [:]
    var ownMomentToday = false
    var spouseMomentsToday = 0
    var spouseMomentAtIso: String?
    var spouseMomentCaption: String?
    var events: [[String: String]] = []
    var mealsDay: String?
    var meals: [[String: String]] = []
    var groceryLeft = 0
    var groceryNext: [String] = []
    var lettersSealed = 0
    var nextLetterAtIso: String?
    var spouseLetterAtIso: String?

    private enum K: String, CodingKey {
        case ownName, spouseName, ownCount, spouseCount, ownTz, spouseTz
        case nextPrayerName, nextPrayerAtIso, verseText, verseReference, verseArabic
        case palette, ownMomentToday, spouseMomentsToday, spouseMomentAtIso, spouseMomentCaption
        case events, mealsDay, meals, groceryLeft, groceryNext
        case lettersSealed, nextLetterAtIso, spouseLetterAtIso
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: K.self)
        func v<T: Decodable>(_ k: K, _ d: T) -> T { ((try? c.decodeIfPresent(T.self, forKey: k)) ?? nil) ?? d }
        func o(_ k: K) -> String? { (try? c.decodeIfPresent(String.self, forKey: k)) ?? nil }
        ownName = v(.ownName, ownName)
        spouseName = v(.spouseName, spouseName)
        ownCount = v(.ownCount, 0)
        spouseCount = v(.spouseCount, 0)
        ownTz = v(.ownTz, ownTz)
        spouseTz = v(.spouseTz, spouseTz)
        nextPrayerName = o(.nextPrayerName)
        nextPrayerAtIso = o(.nextPrayerAtIso)
        verseText = o(.verseText)
        verseReference = o(.verseReference)
        verseArabic = o(.verseArabic)
        palette = v(.palette, [:])
        ownMomentToday = v(.ownMomentToday, false)
        spouseMomentsToday = v(.spouseMomentsToday, 0)
        spouseMomentAtIso = o(.spouseMomentAtIso)
        spouseMomentCaption = o(.spouseMomentCaption)
        events = v(.events, [])
        mealsDay = o(.mealsDay)
        meals = v(.meals, [])
        groceryLeft = v(.groceryLeft, 0)
        groceryNext = v(.groceryNext, [])
        lettersSealed = v(.lettersSealed, 0)
        nextLetterAtIso = o(.nextLetterAtIso)
        spouseLetterAtIso = o(.spouseLetterAtIso)
    }

    // MARK: Prayer

    /// "your Thu 7 Aug · Aisha's Fri 8 Aug", or empty when they agree.
    ///
    /// Recomputed on every render: the day rolls over between publishes, and
    /// an unqualified "Aisha 0/5" at 1am her time reads as neglect.
    func dayAttribution(at date: Date) -> String {
        guard ownTz != spouseTz else { return "" }
        let mine = Self.day(tz: ownTz, at: date)
        let theirs = Self.day(tz: spouseTz, at: date)
        return mine == theirs ? "" : "your \(mine) · \(spouseName)'s \(theirs)"
    }

    /// ("Asr", "in 1h 12m"), or ("Asr", "now") once it has arrived.
    func prayer(at date: Date) -> (name: String, eta: String) {
        guard let name = nextPrayerName, !name.isEmpty else { return ("Lovinity", "") }
        guard let at = Self.parseIso(nextPrayerAtIso) else { return (name, "") }
        let remaining = Int(at.timeIntervalSince(date))
        if remaining <= 0 { return (name, "now") }
        let h = remaining / 3600, m = (remaining % 3600) / 60
        return (name, h == 0 ? "in \(m)m" : "in \(h)h \(m)m")
    }

    // MARK: Plans

    /// Events still ahead of [date]; the payload may be older than today.
    func upcomingEvents(at date: Date) -> [[String: String]] {
        let today = Self.dayKey(date)
        return events.filter { ($0["date"] ?? "") >= today }
    }

    /// Today's meals, or none once this device has left the day they were for.
    func todaysMeals(at date: Date) -> String {
        guard mealsDay == Self.dayKey(date) else { return "" }
        return meals.map { "\($0["slot"] ?? "") \($0["dish"] ?? "")" }.joined(separator: "  ·  ")
    }

    // MARK: Formatting

    static func relativeDay(_ key: String, from date: Date) -> String {
        guard let d = keyFormatter.date(from: key), let t = keyFormatter.date(from: dayKey(date))
        else { return key }
        let n = Calendar.current.dateComponents([.day], from: t, to: d).day ?? 0
        switch n {
        case 0: return "Today"
        case 1: return "Tomorrow"
        case 2...6: return "In \(n) days"
        default:
            let out = DateFormatter()
            out.dateFormat = "EEE d MMM"
            return out.string(from: d)
        }
    }

    static func ago(_ iso: String?, from date: Date) -> String {
        guard let at = parseIso(iso) else { return "" }
        let mins = max(0, Int(date.timeIntervalSince(at)) / 60)
        switch mins {
        case ..<1: return "just now"
        case ..<60: return "\(mins)m ago"
        case ..<1440: return "\(mins / 60)h ago"
        default: return "\(mins / 1440)d ago"
        }
    }

    static func until(_ at: Date, from date: Date) -> String {
        let secs = at.timeIntervalSince(date)
        let days = Int(secs / 86_400)
        if days == 1 { return "tomorrow" }
        if days > 1 { return "in \(days) days" }
        return "in \(max(1, Int(secs / 3600)))h"
    }

    private static let keyFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    static func dayKey(_ date: Date) -> String { keyFormatter.string(from: date) }

    private static func day(tz: String, at date: Date) -> String {
        let fmt = DateFormatter()
        fmt.dateFormat = "EEE d MMM"
        fmt.timeZone = TimeZone(identifier: tz) ?? TimeZone(identifier: "UTC")
        return fmt.string(from: date)
    }

    /// Parses the Dart-side ISO-8601 UTC form, with and without milliseconds.
    static func parseIso(_ iso: String?) -> Date? {
        guard let iso, !iso.isEmpty else { return nil }
        let withFractional = ISO8601DateFormatter()
        withFractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = withFractional.date(from: iso) { return d }
        let plain = ISO8601DateFormatter()
        plain.formatOptions = [.withInternetDateTime]
        return plain.date(from: iso)
    }

    /// Reads the snapshot from the shared App Group container.
    ///
    /// Nil when absent or unreadable, so widgets show an "open the app" state
    /// instead of zeros that would look like a real count of nothing prayed.
    static func load(appGroupId: String, key: String) -> LovinitySnapshot? {
        guard
            let defaults = UserDefaults(suiteName: appGroupId),
            let raw = defaults.string(forKey: key),
            let data = raw.data(using: .utf8)
        else { return nil }
        return try? JSONDecoder().decode(LovinitySnapshot.self, from: data)
    }
}

/// The app theme's tokens (`widgetPalette` in Dart); Midnight when absent.
struct LovPalette {
    let bg, surface, line, text, muted, accent, partner: Color

    init(_ raw: [String: Int64]?) {
        func c(_ k: String, _ d: Int64) -> Color {
            let v = UInt32(truncatingIfNeeded: raw?[k] ?? d)
            return Color(
                .sRGB,
                red: Double((v >> 16) & 0xFF) / 255,
                green: Double((v >> 8) & 0xFF) / 255,
                blue: Double(v & 0xFF) / 255,
                opacity: Double((v >> 24) & 0xFF) / 255
            )
        }
        bg = c("bg", 0xFF0A0A0A)
        surface = c("surface", 0xFF1C1A16)
        line = c("line", 0xFF2A2722)
        text = c("text", 0xFFF5F1E8)
        muted = c("muted", 0xFFA79E8E)
        accent = c("accent", 0xFFF2C14E)
        partner = c("partner", 0xFFE9A6A0)
    }
}

/// The app's type: Space Grotesk display, Inter body, Amiri for Arabic. All
/// are bundled into this extension (UIAppFonts in Info.plist).
enum LovFont {
    static func display(_ size: CGFloat) -> Font { .custom("SpaceGroteskLight-Medium", size: size) }
    static func body(_ size: CGFloat) -> Font { .custom("Inter-Regular", size: size) }
    static func label(_ size: CGFloat) -> Font { .custom("Inter-Medium", size: size) }
    static func arabic(_ size: CGFloat) -> Font { .custom("Amiri-Regular", size: size) }
}
