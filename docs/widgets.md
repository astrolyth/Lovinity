# Home-screen widgets (iOS + Android)

Five widgets, one per feature, all drawn in the active app theme and all
reading one JSON snapshot the app publishes (`lib/features/widget/`):

| Widget | iOS kind / sizes | Android provider | Tap opens |
|---|---|---|---|
| Prayer | `LovinityWidget` · S, M | `LovinityWidgetProvider` | `/home/prayer` |
| Verse of the day | `LovinityVerseWidget` · M, L | `LovinityVerseWidget` | `/home/verse` |
| Moments | `LovinityMomentsWidget` · S, M | `LovinityMomentsWidget` | camera until you've shared, then `/moments` |
| Plans (calendar, meals, groceries) | `LovinityPlansWidget` · M, L | `LovinityPlansWidget` | `/home/calendar` (list tile → `/home/groceries`) |
| Letters | `LovinityLettersWidget` · S | `LovinityLettersWidget` | `/home/letters` |

Names must match `kWidgetKinds` in `widget_providers.dart`; that is how the app
asks each OS to redraw them. Taps open `lovinity://widget/<route>?homeWidget`,
routed in `lib/app.dart`.

## iOS target

The extension target is added by a script, the same way as the share
extension (already run; idempotent):

```bash
ruby ios/scripts/add_widget_extension.rb
```

It adds the `LovinityWidget` target with both Swift files, the app's fonts
(Space Grotesk, Inter, Amiri, referenced from `assets/fonts`, listed under
`UIAppFonts`), the entitlements, and embeds it in Runner.

**Still manual, for device builds:** register the App Group
`group.com.lovinity.lovinity` for both bundle ids
(`com.lovinity.lovinity` and `com.lovinity.lovinity.LovinityWidget`) in the
Apple Developer portal, or let Xcode's automatic signing do it. Without the
group on both, everything builds and the widgets silently read nothing.

## Verifying the data path

The widget only ever reads what the app wrote. If it shows *"Open Lovinity"*
after the app has been used:

- Confirm the App Group string matches in all three places:
  `Runner.entitlements`, `LovinityWidget.entitlements`, and
  `kWidgetAppGroupId` in `widget_providers.dart`.
- Confirm the extension's Product Name is exactly `LovinityWidget`;
  `HomeWidget.updateWidget(iOSName:)` targets it by that name, and a mismatch
  means the reload request goes nowhere.

## Design notes worth keeping

- **Prayer times are recomputable offline.** Coordinates and calculation method
  travel in the snapshot, so a future revision can recompute the next prayer
  natively instead of relying on the last published value. Only the check-in
  counts and the verse genuinely need the app to have run.
- **The widget never extrapolates counts.** The timeline supplies future entries
  so the countdown stays accurate, but each entry carries the *same* snapshot.
  Guessing at prayer counts would mean the widget inventing them, which is the
  one thing this surface must not do.
- **Both timezones travel with the counts.** A widget has no day toggle and no
  room to explain itself, so an unqualified "Aisha 0/5" at 1am her time reads as
  neglect. The attribution line is rendered only when the two spouses are
  actually on different calendar days.
