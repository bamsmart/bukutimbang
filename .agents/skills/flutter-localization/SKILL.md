---
name: flutter-localization
description: Official Flutter localization workflow (`flutter_localizations`, `intl`, `l10n.yaml`, `app_id.arb`, `flutter gen-l10n`) adapted from `jaga_komplek` for BukuTimbang (Flutter 3.50+ / Dart 3.14+).
---

# Flutter Localization Skill — BukuTimbang (`id` primary)

Use this skill whenever adding, auditing, or updating UI copy in `bukutimbang`.

## 1. Official Setup (`pubspec.yaml` & `l10n.yaml`)

- Template file is `lib/l10n/app_id.arb` (`template-arb-file: app_id.arb`).
- **CRITICAL (Flutter 3.32+ / 3.50+):**
  - **NEVER** set `synthetic-package: true` or import `package:flutter_gen/gen_l10n/...`.
  - Always import directly from `package:bukutimbang/l10n/app_localizations.dart`.
  - Regenerate after every edit to `lib/l10n/app_id.arb`:
    ```bash
    flutter gen-l10n
    ```

## 2. Authoring Rules for `app_id.arb`

- Every user-visible string MUST live in `lib/l10n/app_id.arb` — never hardcode Indonesian text inside widgets (including `ErrorWidget.builder` or snackbars).
- Keep copy short, clear, and using everyday words familiar to rubber/palm-oil farmers and collectors (`pengepul`, `anggota`, `penggarap`, `pemilik lahan`, `nota`, `bruto`, `tara`, `potongan`, `netto`).
- Use `{placeholder}` parameters and `@key` metadata instead of string concatenation or interpolation outside ARB.
- Inside widgets under `MaterialApp`, read via `AppLocalizations.of(context)!`.
- Outside `BuildContext` (e.g., `ErrorWidget.builder` in `main.dart`), read via `lookupAppLocalizations(const Locale('id'))`.
- Never allow raw `"null"`, enum names, or unformatted numbers to appear in UI copy.
