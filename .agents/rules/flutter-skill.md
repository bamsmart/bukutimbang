---
trigger: always_on
---

# Always Refer to `flutter-apps` & BukuTimbang Lightweight UI Skills

This project (`bukutimbang`) is an offline-first Flutter application (Android first, ID `com.yubana.bukutimbang`).

1. **Always activate and follow the `flutter-apps` skill** (`~/.android-studio/skills/flutter-apps/SKILL.md` or `~/.gemini/config/skills/flutter-apps/SKILL.md`) along with its relevant playbooks:
   - `references/beautiful-ui-craft.md` — anti-AI-slop visual craft, tabular numerals, brand-tinted depth, haptic micro-interactions
   - `references/responsive-layout.md` — `LayoutBuilder`, `MediaQuery.sizeOf`, wide/narrow & text-scaling resilience
   - `references/fix-layout-issues.md` — resolving `RenderFlex` overflow & unbounded constraint errors
   - `references/declarative-routing.md` — `go_router` declarative navigation & deep links
   - `references/localization.md` — `flutter_localizations`, `intl`, `l10n.yaml`, & `.arb`
   - `references/architecture-best-practices.md` — clean layered boundaries (`domain`, `data`, `ui`)
2. **Always activate the local project skills:**
   - `.agents/skills/flutter-lightweight-ui/SKILL.md` — low-RAM performance, bundled `Geist` font, `AppSurfaceCard`, `AppPressable`, `VisibleRouteBuilder`, edge-to-edge system bars, and v2 field ergonomics
   - `.agents/skills/flutter-localization/SKILL.md` — Indonesian farmer-friendly copy in `lib/l10n/app_id.arb` without hardcoded UI strings
   - `.agents/skills/uiux-mudah-dipakai/SKILL.md` — what to show, in what order, and in which words, so first-time users finish without help; use for every new or changed screen, form, and flow
3. **Use Flutter CLI commands** (`flutter pub`, `flutter gen-l10n`, `flutter analyze`, `flutter test`, `flutter run`, `flutter build`) rather than raw `dart` commands, except when explicitly modifying native/Gradle files under `android/`.
4. **Never apply native Android Jetpack Compose / XML patterns** to Flutter code under `lib/` or `test/`.
5. **Follow project source-of-truth rules** in `AGENTS.md`, `docs/skema-data.md`, and `docs/desain/README.md` (v2).
