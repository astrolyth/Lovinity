# Lovinity brand

**Together in every prayer.** Gold light in a calm night. Modern, warm, quiet.

## Logo

An L that grows out of an infinity loop, with a spark where two lives meet. It is
the design in `assets/branding/logo_full.jpg`, redrawn as flat geometry.

| Version | Use | Files (`website/brand/`) | In the app |
|---|---|---|---|
| Mark | App icon, menus, small spots | `lovinity-mark.svg` | `LovMark()` |
| Small mark | 28 px and below, favicon | `lovinity-mark-small.svg` | – |
| Emblem, with the couple in dua, crescent and heart | 120 px and up: About, hero, share image | `lovinity-emblem.svg` | `LovMark.emblem()` |
| Wordmark, LOVINITY in Space Grotesk Medium, tracked .2em | Beside or under the mark | `lovinity-wordmark.svg` | `LovWordmark()` |
| One colour | Notifications, widgets, print | `lovinity-mark-mono.svg` | `ic_lovinity`, Swift `LovMark` |

- Use `-light` files on light backgrounds. The logo never follows the theme colours.
- Keep clear space of one loop's height around it.
- Don't stretch, outline or recolour it, or put it on a busy photo.

The two rings with the diamond are an illustration, not the logo. They stay on
Welcome, Pair and the website hero.

## Colour

| Name | Hex | Use |
|---|---|---|
| Night | `#0A0A0A` | Background |
| Gold | `#F2C14E` | Main accent, his side |
| Rose | `#E9A6A0` | Partner accent, her side |
| Light | `#FFF4DC` | The spark |
| Bronze | `#B07D22` | The logo on light themes |

The gold-to-rose gradient belongs to the logo. Buttons and text stay flat.
Midnight is the brand theme; the other six are the user's choice.

## Type

Space Grotesk for headings and the name, Inter for text, Amiri for Arabic.

## Motifs

- **Loop:** full-page loading (`LovLoader`), his and her lights following it.
- **Crescent:** prayer and night. **Heart outline:** love notes.

## Regenerating

`python3 website/brand/v3/build.py` (needs shapely, numpy, fonttools) rewrites the
SVGs and the Android vector. Export the PNGs in `assets/branding/` from them, then run
`dart run flutter_launcher_icons` and `dart run flutter_native_splash:create`.
flutter_launcher_icons also changes
`ASSETCATALOG_COMPILER_GENERATE_SWIFT_ASSET_SYMBOL_EXTENSIONS` in the Xcode project to
`AppIcon`; set it back to `YES`.
