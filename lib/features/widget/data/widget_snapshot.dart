import 'dart:convert';

import '../../../core/theme/lov_palette.dart';
import '../../../core/time/local_day.dart';
import '../../../core/time/prayer_engine.dart';
import '../../calendar/domain/calendar_providers.dart' show UpcomingEvent;
import '../../letters/data/letter_repository.dart' show LetterSummary;
import '../../moments/domain/moment.dart';
import '../../planning/data/grocery_repository.dart' show GroceryItem;
import '../../planning/data/meal_plan_repository.dart';

/// What the OS home-screen widget renders.
///
/// A flat, serialisable value with no Flutter or Supabase types, because it has
/// to cross into a Swift WidgetKit extension and a Kotlin AppWidgetProvider —
/// separate processes that never run Dart. Keeping it pure also makes the
/// interesting part (what the widget is allowed to claim) unit-testable without
/// a device.
///
/// ## Why the counts carry timezones
///
/// The widget is the single worst place for a mis-anchored prayer count. It
/// sits on a lock screen with no context, no "yesterday" toggle and no way to
/// ask a question, so "Aisha 0 of 5" reads as neglect rather than as "her day
/// started forty minutes ago". Both zones travel with the snapshot so the
/// widget can say which day each count belongs to, exactly as the in-app dual
/// clock does (see `lib/core/time/local_day.dart`).
class WidgetSnapshot {
  const WidgetSnapshot({
    required this.ownName,
    required this.spouseName,
    required this.ownCount,
    required this.spouseCount,
    required this.ownTz,
    required this.spouseTz,
    required this.updatedAt,
    this.nextPrayerName,
    this.nextPrayerAtIso,
    this.verseText,
    this.verseReference,
    this.latitude,
    this.longitude,
    this.calcMethod,
    this.madhab,
    this.palette,
    this.verseArabic,
    this.ownMomentToday = false,
    this.spouseMomentsToday = 0,
    this.spouseMomentAtIso,
    this.spouseMomentCaption,
    this.events = const [],
    this.mealsDay,
    this.meals = const [],
    this.groceryLeft = 0,
    this.groceryNext = const [],
    this.lettersSealed = 0,
    this.nextLetterAtIso,
    this.spouseLetterAtIso,
  });

  final String ownName;
  final String spouseName;
  final int ownCount;
  final int spouseCount;

  /// IANA zones for each spouse. Equal zones mean the widget can drop the
  /// day-attribution line entirely, matching the app's adaptive behaviour.
  final String ownTz;
  final String spouseTz;

  final String? nextPrayerName;
  final String? nextPrayerAtIso;
  final String? verseText;
  final String? verseReference;

  /// Coordinates and calculation settings, so the native side can recompute the
  /// next prayer itself rather than showing a stale one.
  ///
  /// This is what lets the widget stay correct without the network: prayer
  /// times are a pure function of place, date and method. Only the check-in
  /// counts and the verse genuinely need a round-trip, and those degrade
  /// gracefully to "as of <time>" while the countdown stays live.
  final double? latitude;
  final double? longitude;
  final String? calcMethod;
  final String? madhab;

  /// The active app theme as ARGB ints (see [widgetPalette]), so each widget
  /// is drawn in the same colours as the app the user picked.
  final Map<String, int>? palette;

  final String? verseArabic;

  // Moments: theirs stays veiled until you've shared, exactly as in the app,
  // so the caption only travels once yours is in.
  final bool ownMomentToday;
  final int spouseMomentsToday;
  final String? spouseMomentAtIso;
  final String? spouseMomentCaption;

  /// Up to four upcoming events: `{title, date (yyyy-MM-dd), kind}`. The date
  /// is the resolved next occurrence; the widget words it ("Tomorrow") itself
  /// so the label never goes stale at midnight.
  final List<Map<String, String>> events;

  /// Meals planned for [mealsDay] only, `{slot, dish}`. The widget hides them
  /// once its own clock has left that day rather than showing yesterday's.
  final String? mealsDay;
  final List<Map<String, String>> meals;

  final int groceryLeft;
  final List<String> groceryNext;

  // Letters: metadata only. Content is end-to-end encrypted and never leaves
  // the app; a widget on a lock screen is the last place it should appear.
  final int lettersSealed;
  final String? nextLetterAtIso;
  final String? spouseLetterAtIso;

  final DateTime updatedAt;

  bool get zonesDiffer => ownTz != spouseTz;

  /// True when the widget has enough to recompute prayer times on its own.
  bool get canRecomputeLocally => latitude != null && longitude != null;

  Map<String, Object?> toMap() => {
        'ownName': ownName,
        'spouseName': spouseName,
        'ownCount': ownCount,
        'spouseCount': spouseCount,
        'ownTz': ownTz,
        'spouseTz': spouseTz,
        'nextPrayerName': nextPrayerName,
        'nextPrayerAtIso': nextPrayerAtIso,
        'verseText': verseText,
        'verseReference': verseReference,
        'latitude': latitude,
        'longitude': longitude,
        'calcMethod': calcMethod,
        'madhab': madhab,
        'palette': palette,
        'verseArabic': verseArabic,
        'ownMomentToday': ownMomentToday,
        'spouseMomentsToday': spouseMomentsToday,
        'spouseMomentAtIso': spouseMomentAtIso,
        'spouseMomentCaption': spouseMomentCaption,
        'events': events,
        'mealsDay': mealsDay,
        'meals': meals,
        'groceryLeft': groceryLeft,
        'groceryNext': groceryNext,
        'lettersSealed': lettersSealed,
        'nextLetterAtIso': nextLetterAtIso,
        'spouseLetterAtIso': spouseLetterAtIso,
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };

  String toJson() => jsonEncode(toMap());

  /// Parses a snapshot back. Returns null rather than throwing on anything
  /// malformed — a corrupt payload should leave the widget showing its previous
  /// state, not crash the extension.
  static WidgetSnapshot? tryParse(String? source) {
    if (source == null || source.isEmpty) return null;
    try {
      final m = Map<String, dynamic>.from(jsonDecode(source) as Map);
      return WidgetSnapshot(
        ownName: (m['ownName'] ?? 'You') as String,
        spouseName: (m['spouseName'] ?? 'Your spouse') as String,
        ownCount: (m['ownCount'] as num?)?.toInt() ?? 0,
        spouseCount: (m['spouseCount'] as num?)?.toInt() ?? 0,
        ownTz: (m['ownTz'] ?? 'UTC') as String,
        spouseTz: (m['spouseTz'] ?? 'UTC') as String,
        nextPrayerName: m['nextPrayerName'] as String?,
        nextPrayerAtIso: m['nextPrayerAtIso'] as String?,
        verseText: m['verseText'] as String?,
        verseReference: m['verseReference'] as String?,
        latitude: (m['latitude'] as num?)?.toDouble(),
        longitude: (m['longitude'] as num?)?.toDouble(),
        calcMethod: m['calcMethod'] as String?,
        madhab: m['madhab'] as String?,
        palette: (m['palette'] as Map?)?.map(
          (k, v) => MapEntry(k as String, (v as num).toInt()),
        ),
        verseArabic: m['verseArabic'] as String?,
        ownMomentToday: m['ownMomentToday'] as bool? ?? false,
        spouseMomentsToday: (m['spouseMomentsToday'] as num?)?.toInt() ?? 0,
        spouseMomentAtIso: m['spouseMomentAtIso'] as String?,
        spouseMomentCaption: m['spouseMomentCaption'] as String?,
        events: _maps(m['events']),
        mealsDay: m['mealsDay'] as String?,
        meals: _maps(m['meals']),
        groceryLeft: (m['groceryLeft'] as num?)?.toInt() ?? 0,
        groceryNext: [...?(m['groceryNext'] as List?)?.cast<String>()],
        lettersSealed: (m['lettersSealed'] as num?)?.toInt() ?? 0,
        nextLetterAtIso: m['nextLetterAtIso'] as String?,
        spouseLetterAtIso: m['spouseLetterAtIso'] as String?,
        updatedAt: DateTime.parse(m['updatedAt'] as String),
      );
    } catch (_) {
      return null;
    }
  }

  /// Value equality so the writer can skip a platform round-trip (and the
  /// widget-reload it triggers) when nothing the widget displays has changed.
  /// [updatedAt] is excluded deliberately — including it would make every
  /// snapshot unequal and defeat the check entirely.
  bool sameContentAs(WidgetSnapshot? other) =>
      other != null && other._contentJson == _contentJson;

  String get _contentJson => jsonEncode(toMap()..remove('updatedAt'));
}

/// Whole-second UTC ISO: Postgres timestamps carry microseconds, which the
/// native millisecond parsers would misread.
String? _iso(DateTime? d) =>
    d?.toUtc().copyWith(millisecond: 0, microsecond: 0).toIso8601String();

List<Map<String, String>> _maps(Object? raw) => [
  for (final e in (raw as List?) ?? const [])
    Map<String, String>.from(e as Map),
];

/// The palette tokens the native widgets draw with.
Map<String, int> widgetPalette(LovPalette p) => {
  'bg': p.bg.toARGB32(),
  'surface': p.surface2.toARGB32(),
  'line': p.line.toARGB32(),
  'text': p.text.toARGB32(),
  'muted': p.muted.toARGB32(),
  'accent': p.accent.toARGB32(),
  'partner': p.partner.toARGB32(),
  'onAccent': p.onAccent.toARGB32(),
};

/// Today's moments, split by who sent them. [now] decides "today" with the
/// same 4am cut-off the Moments tab uses ([vlogDay]).
({bool ownToday, List<Moment> theirsToday}) widgetMoments({
  required List<Moment> newestFirst,
  required String selfId,
  required DateTime now,
}) {
  final today = vlogDay(now);
  final todays = [
    for (final m in newestFirst)
      if (vlogDay(m.createdAt) == today) m,
  ];
  return (
    ownToday: todays.any((m) => m.senderId == selfId),
    theirsToday: [
      for (final m in todays)
        if (m.senderId != selfId) m,
    ],
  );
}

List<Map<String, String>> widgetEvents(List<UpcomingEvent> upcoming) => [
  for (final u in upcoming.take(4))
    {'title': u.event.title, 'date': dayKey(u.date), 'kind': u.event.kind.name},
];

/// Today's planned meals from [plan], in breakfast → dinner order.
List<Map<String, String>> widgetMeals(MealPlan? plan, DateTime today) {
  if (plan == null) return const [];
  final day = weekdayKeys[today.weekday - 1];
  return [
    for (final slot in MealSlot.values)
      if (plan.slots['${day}_${slot.dbName}']?.trim() case final dish?
          when dish.isNotEmpty)
        {'slot': slot.label, 'dish': dish},
  ];
}

List<String> widgetGroceries(List<GroceryItem> items) => [
  for (final i in items)
    if (!i.checked) i.name,
];

/// Soonest unlock among your own sealed letters, and the latest one your
/// spouse wrote that has opened.
({DateTime? nextMine, DateTime? latestTheirs}) widgetLetters({
  required List<LetterSummary> sealedByMe,
  required List<LetterSummary> opened,
  required String selfId,
}) {
  DateTime? next;
  for (final l in sealedByMe) {
    if (next == null || l.unlockAt.isBefore(next)) next = l.unlockAt;
  }
  final theirs = opened.where((l) => l.authorId != selfId).firstOrNull;
  return (nextMine: next, latestTheirs: theirs?.unlockAt);
}

/// Builds the snapshot from already-resolved inputs.
///
/// Takes plain values rather than reading providers so it can be tested
/// directly; the provider layer supplies them.
WidgetSnapshot buildSnapshot({
  required String ownName,
  required String spouseName,
  required int ownCount,
  required int spouseCount,
  required String ownTz,
  required String spouseTz,
  required DateTime now,
  ScheduledPrayer? nextPrayer,
  String? verseText,
  String? verseReference,
  double? latitude,
  double? longitude,
  String? calcMethod,
  String? madhab,
  Map<String, int>? palette,
  String? verseArabic,
  bool ownMomentToday = false,
  List<Moment> spouseMomentsToday = const [],
  List<Map<String, String>> events = const [],
  String? mealsDay,
  List<Map<String, String>> meals = const [],
  List<String> groceries = const [],
  int lettersSealed = 0,
  DateTime? nextLetterAt,
  DateTime? spouseLetterAt,
}) {
  final latestTheirs = spouseMomentsToday.firstOrNull;
  return WidgetSnapshot(
    ownName: ownName,
    spouseName: spouseName,
    ownCount: ownCount,
    spouseCount: spouseCount,
    ownTz: ownTz,
    spouseTz: spouseTz,
    nextPrayerName: nextPrayer?.prayer.displayName,
    nextPrayerAtIso: nextPrayer?.at.toUtc().toIso8601String(),
    verseText: verseText,
    verseReference: verseReference,
    latitude: latitude,
    longitude: longitude,
    calcMethod: calcMethod,
    madhab: madhab,
    palette: palette,
    verseArabic: verseArabic,
    ownMomentToday: ownMomentToday,
    spouseMomentsToday: spouseMomentsToday.length,
    spouseMomentAtIso: _iso(latestTheirs?.createdAt),
    spouseMomentCaption: ownMomentToday ? latestTheirs?.caption : null,
    events: events,
    mealsDay: meals.isEmpty ? null : mealsDay,
    meals: meals,
    groceryLeft: groceries.length,
    groceryNext: groceries.take(4).toList(),
    lettersSealed: lettersSealed,
    nextLetterAtIso: _iso(nextLetterAt),
    spouseLetterAtIso: _iso(spouseLetterAt),
    updatedAt: now,
  );
}
