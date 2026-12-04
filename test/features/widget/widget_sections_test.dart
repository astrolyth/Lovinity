// The per-feature sections of the home-screen widget payload.
//
// Each is a claim made on a lock screen with no context, so the rules worth
// pinning are the privacy ones (a veiled moment's caption, letter content)
// and the ones that decide which day something belongs to.

import 'package:flutter_test/flutter_test.dart';
import 'package:lovinity/features/letters/data/letter_repository.dart';
import 'package:lovinity/features/moments/domain/moment.dart';
import 'package:lovinity/features/planning/data/grocery_repository.dart';
import 'package:lovinity/features/planning/data/meal_plan_repository.dart';
import 'package:lovinity/features/widget/data/widget_snapshot.dart';
import 'package:lovinity/features/widget/domain/widget_providers.dart';

Moment _moment(String sender, DateTime at, {String? caption}) => Moment(
  id: '$sender$at',
  coupleId: 'c',
  senderId: sender,
  mediaPath: 'p',
  mediaMime: 'image/jpeg',
  createdAt: at,
  caption: caption,
);

WidgetSnapshot _build({
  bool ownMomentToday = false,
  List<Moment> theirs = const [],
}) => buildSnapshot(
  ownName: 'A',
  spouseName: 'B',
  ownCount: 0,
  spouseCount: 0,
  ownTz: 'UTC',
  spouseTz: 'UTC',
  now: DateTime.utc(2026, 11, 28, 12),
  ownMomentToday: ownMomentToday,
  spouseMomentsToday: theirs,
);

void main() {
  group('widgetMoments', () {
    test('splits today by sender, using the 4am day cut-off', () {
      final now = DateTime(2026, 11, 28, 10);
      final r = widgetMoments(
        newestFirst: [
          _moment('spouse', DateTime(2026, 11, 28, 9)),
          _moment('me', DateTime(2026, 11, 28, 8)),
          // 3am belongs to the night before, as on the Moments tab.
          _moment('spouse', DateTime(2026, 11, 28, 3)),
        ],
        selfId: 'me',
        now: now,
      );
      expect(r.ownToday, isTrue);
      expect(r.theirsToday, hasLength(1));
    });
  });

  group('moment caption', () {
    final theirs = [
      _moment('spouse', DateTime.utc(2026, 11, 28, 9), caption: 'hi'),
    ];

    test('stays veiled until you have shared yours', () {
      expect(_build(theirs: theirs).spouseMomentCaption, isNull);
      expect(_build(theirs: theirs).spouseMomentsToday, 1);
    });

    test('travels once yours is in', () {
      expect(
        _build(ownMomentToday: true, theirs: theirs).spouseMomentCaption,
        'hi',
      );
    });

    test('timestamps are whole seconds for the native parsers', () {
      final at = DateTime.utc(2026, 11, 28, 9, 0, 1, 123, 456);
      expect(
        _build(theirs: [_moment('spouse', at)]).spouseMomentAtIso,
        '2026-11-28T09:00:01.000Z',
      );
    });
  });

  test('widgetMeals reads today\'s slots in meal order', () {
    final plan = MealPlan(
      id: 'p',
      weekStarting: DateTime(2026, 11, 23),
      slots: const {
        'sat_dinner': 'Biryani',
        'sat_breakfast': 'Eggs',
        'sat_lunch': ' ',
      },
    );
    expect(widgetMeals(plan, DateTime(2026, 11, 28)), [
      {'slot': 'Breakfast', 'dish': 'Eggs'},
      {'slot': 'Dinner', 'dish': 'Biryani'},
    ]);
    expect(widgetMeals(null, DateTime(2026, 11, 28)), isEmpty);
  });

  test('widgetGroceries lists only what is left to buy', () {
    GroceryItem item(String name, bool checked) => GroceryItem(
      id: name,
      listId: 'l',
      name: name,
      checked: checked,
      position: 0,
      createdBy: 'me',
    );
    expect(widgetGroceries([item('milk', false), item('rice', true)]), [
      'milk',
    ]);
  });

  test('widgetLetters: soonest of mine, latest opened of theirs', () {
    LetterSummary l(String author, DateTime unlock) => LetterSummary(
      id: '$author$unlock',
      authorId: author,
      unlockAt: unlock,
      createdAt: DateTime(2026),
    );
    final r = widgetLetters(
      sealedByMe: [l('me', DateTime(2027, 2)), l('me', DateTime(2026, 12, 10))],
      opened: [
        l('me', DateTime(2026, 11, 27)),
        l('spouse', DateTime(2026, 11, 20)),
      ],
      selfId: 'me',
    );
    expect(r.nextMine, DateTime(2026, 12, 10));
    expect(r.latestTheirs, DateTime(2026, 11, 20));
  });

  test('new sections round-trip and count as content changes', () {
    final a = _build();
    final b = buildSnapshot(
      ownName: 'A',
      spouseName: 'B',
      ownCount: 0,
      spouseCount: 0,
      ownTz: 'UTC',
      spouseTz: 'UTC',
      now: DateTime.utc(2026, 11, 28, 13),
      events: const [
        {'title': 'Dinner', 'date': '2026-11-29', 'kind': 'event'},
      ],
      groceries: const ['milk'],
      palette: const {'bg': 0xFF0A0A0A},
    );
    expect(a.sameContentAs(_build()), isTrue);
    expect(a.sameContentAs(b), isFalse);
    final parsed = WidgetSnapshot.tryParse(b.toJson())!;
    expect(parsed.events.single['title'], 'Dinner');
    expect(parsed.groceryNext, ['milk']);
    expect(parsed.palette, {'bg': 0xFF0A0A0A});
    expect(parsed.sameContentAs(b), isTrue);
  });

  test('widgetTapRoute only accepts lovinity://widget/<route>', () {
    expect(
      widgetTapRoute(Uri.parse('lovinity://widget/home/letters?homeWidget')),
      '/home/letters',
    );
    expect(widgetTapRoute(Uri.parse('lovinity://share')), isNull);
    expect(
        widgetTapRoute(Uri.parse('lovinity://widget/home/settings')), isNull);
    expect(widgetTapRoute(null), isNull);
  });
}
