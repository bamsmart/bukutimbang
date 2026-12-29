---
name: flutter-lightweight-ui
description: Lightweight performance standards for 2–3 GB RAM Android devices and intuitive anti-AI-slop UI/UX patterns adopted from `jaga_komplek`, `beautiful-ui-craft.md`, and BukuTimbang `docs/desain/README.md` (v2).
---

# Flutter Lightweight & Intuitive UI/UX Skill — BukuTimbang

Use this skill for every screen, widget, modal sheet, theme, and performance edit in `bukutimbang`.

## 1. Super Lightweight Performance Rules (2–3 GB RAM Android)

- **Bound decoded image cache** in `main.dart` right after `WidgetsFlutterBinding.ensureInitialized()`:
  - Android: `maximumSize = 80`, `maximumSizeBytes = 32 << 20` (32 MB)
  - Web: `maximumSize = 50`, `maximumSizeBytes = 20 << 20` (20 MB)
- **Offline bundled font (`Geist`, SIL OFL 1.1):**
  - Bundled in `assets/fonts/Geist-{400,500,600,700}.ttf` — zero network font fetches so rendering works identically offline and under bright sun.
- **Avoid per-card `AnimationController` overhead:**
  - Use `AppSurfaceCard` (`DecoratedBox` + real `Material`) instead of `AnimatedContainer` or plain colored `Container`.
  - Real `Material` ensures `ListTile`, `RadioListTile`, `CheckboxListTile`, `SwitchListTile`, and `InkWell` ripples remain visible and prevents Flutter 3.50+ assertions (`ListTile background color or ink splashes may be invisible`).
- **Skip hidden-route rebuilds:**
  - Wrap `Listenable`-driven screens in `VisibleRouteBuilder` so covered routes in the `Navigator` stack do not rebuild unnecessarily.
- **List & layout hygiene:**
  - Use `ListView.builder` / `ListView.separated` for dynamic lists.
  - Initialize `Future`s once (in `initState` or providers), never inside `build()`.
  - Prefer `const` constructors and targeted rebuild scopes.
- **Release safety:**
  - Guard `ErrorWidget.builder` in `kReleaseMode` with a friendly localized message (`lookupAppLocalizations(const Locale('id')).friendlyErrorMessage`).

## 2. Intuitive Anti-AI-Slop UI/UX Standards (`docs/desain/README.md` v2)

- **One screen, one question, one primary CTA:**
  - Primary button height `>= 58 dp` (`AppTheme.primaryButtonMinHeight`), full width at bottom.
  - Secondary buttons `>= 48 dp` (`AppTheme.secondaryButtonMinHeight`).
- **Outdoor high-contrast readability & tabular numerals:**
  - Always keep `FontFeature.tabularFigures()` on rupiah, kg/gram weights, percentages, and dates so digits never jitter.
  - Weight numbers use `AppTheme.weightNumberStyle` (72px bold, tight tracking `-1.2`).
  - Canvas `#F1F5F2`, card `#FFFFFF`, primary ink `#0C1F17`, brand green `#0A6843`, dark hero `#07472F`, accent `#C8F169`.
  - At most **one** dark hero card (`AppDarkHeroCard`) per viewport.
- **Tactile micro-interactions & clean chrome:**
  - Use `AppPressable` (`110ms` press / `200ms` release, `HapticFeedback.selectionClick()`, respects `MediaQuery.maybeDisableAnimationsOf`, finite animations so `pumpAndSettle` completes).
  - Place feature/menu icons inside `AppTintedIcon` (`#E2F3E9` squircle with `#0A6843` icon) instead of bare grey icons.
  - Use `AppTheme.cardShadows` (subtle 2-layer brand-tinted shadows) rather than muddy grey Material elevation shadows.
  - Style status pills with **color + icon + label** (never color alone).
- **Edge-to-edge & text-scaling resilience:**
  - Initialize `AppSystemBars.init()` (`SystemUiMode.edgeToEdge`) in `main.dart`.
  - Always open bottom sheets via `showAppModalBottomSheet` (`useSafeArea: true`, `isScrollControlled: true`, inner `SafeArea(top: false)`, `viewInsetsOf` keyboard padding).
  - Every `Row` beside badges, prices, or buttons must use `Expanded` / `Flexible` / `Wrap` so screens stay intact at `1.3x` and `2.0x` system font scales on 360dp widths.
