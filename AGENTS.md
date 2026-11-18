# AGENTS.md — Readora (dành cho CodeX và mọi coding agent)

Readora: Android app (Flutter + Firebase Spark) — personal reading diary for paper books and audiobooks, with an IoT reading corner (ESP32 + LD2410C + WS2812B over MQTT) and NFC bookmarks. University project, team of 4 (Huy, Lộc, Nhi, Quân). Final acceptance **14/12/2026**.

## 1. Read before writing any code (in this order)

1. `docs/SPEC.md` — goals, locked decisions D1–D21, modules, owners.
2. `docs/spec/02-architecture.md` — folder layout, code templates, routes, packages, Android config, conventions.
3. `docs/spec/09-module-contracts.md` — **exact** class/method/provider signatures shared between modules. Implement them as written.
4. `docs/spec/03-data-model.md` — Firestore fields, enums, local storage, indexes, Security Rules.
5. The requirement IDs you were assigned in `docs/spec/01-features.md` (e.g. `AUDIO-04`) incl. their acceptance criteria (AC).
6. Topic spec if relevant: `04-iot.md`, `05-nfc.md`, `08-audiobook.md`.
7. UI: `docs/mockup/MOCKUP-SPEC.md` (tokens, components) + the Figma frame named `Uxx · …` (file key `n7yvB3b9aKqX64p5fFQVZN`) if you have Figma access. Sample data: `docs/spec/10-sample-data.md`.

If the spec is ambiguous or contradicts itself: **do not guess silently**. Implement the most conservative reading, and list the question under "Open questions" in the PR description.

## 2. Hard rules

- Android only. Firebase **Auth + Cloud Firestore only** — never add Cloud Functions, Cloud Storage, or any paid service.
- Code, identifiers, comments, commit messages: **English**. All user-facing strings: **Vietnamese**, defined in `lib/core/strings/app_strings.dart`.
- Architecture: feature-first (`lib/features/<module>/{domain,data,application,presentation}`), Riverpod **without code generation** (no `build_runner`, `freezed`, `riverpod_generator`). Use `Notifier`/`AsyncNotifier`, `Provider`, `StreamProvider` — not `StateNotifier`/`ChangeNotifier`.
- Widgets never call Firebase/HTTP/MQTT/NFC/audio APIs directly — only through repositories/services from `09-module-contracts.md`.
- Colors, text styles, spacing, radii: only from `lib/app/theme/` tokens (names match MOCKUP-SPEC). No hex literals in widgets.
- Icons: `material_symbols_icons` only. No emoji in UI.
- Firestore paths only via `FirestorePaths`. All user text stored as Unicode NFC; write `*Norm` fields with `normalizeVi()`.
- Changing a Firestore field ⇒ update `docs/spec/03-data-model.md`, `firebase/firestore.rules`, `firebase/firestore.indexes.json`, and the Dart model **in the same PR**.
- Changing a signature from `09-module-contracts.md` ⇒ not allowed without the owner's approval; propose it in the PR.
- Do **not** add packages beyond the list in `02-architecture.md §9` without approval.
- Admin code must never read `users/{uid}/books|entries|sessions|checkins` of other users.
- The app must work fully without IoT hardware (use `FakeMqttService` in dev).
- Audiobooks are **not** connected to IoT: listen sessions never publish MQTT and never auto-pause on presence.
- Only one `active` session (read or listen) per user at any time.
- All network URLs must be `https` (convert LibriVox `http://` URLs). Never enable cleartext traffic.
- Never commit secrets: `app/env/*.json` (except `*.example.json`), `firmware/include/secrets.h`, any API key or MQTT password.

## 3. Commands

```bash
cd app
flutter pub get
flutter run --dart-define-from-file=env/dev.json     # needs env/dev.json (copy from env/dev.example.json)
flutter analyze                                     # must be 0 issues
flutter test                                        # must pass
dart format .
```

Firmware: `cd firmware && pio run -t upload && pio device monitor` (PlatformIO). Rules: Firebase Emulator (`firebase emulators:start --only firestore`).

## 4. Definition of Done for a task

1. Every AC of the assigned requirement IDs passes (describe how you verified each in the PR).
2. Pure logic (`domain/`, `core/utils/`) has unit tests — mandatory list in `02-architecture.md §13`.
3. `flutter analyze` clean, `flutter test` green, `dart format` applied.
4. UI uses existing `core/widgets/` components and tokens; loading / empty / error states implemented.
5. No file outside the assigned module changed, except shared files explicitly listed in the task.

## 5. Git & PR

- Branch: `feat/<module>-<short-desc>`, `fix/...`, `docs/...`, `firmware/...`. Never push to `main`.
- Commit (Conventional Commits + requirement ID): `feat(audio): add LibriVox client with RSS fallback [AUDIO-01, AUDIO-02]`.
- PR ≤ ~400 changed lines. Description: requirement IDs · what changed · how each AC was verified · screenshots (UI) · open questions.

## 6. Module owners (reviewers)

| Module | Owner | Backup reviewer |
|---|---|---|
| AUTH, LOOKUP, QUOTE, NFC, ADMIN, core, firebase rules | Quân | Lộc |
| BOOK, CHK, home, profile | Huy | Nhi |
| IOT, SES, NOTE, firmware, devices | Lộc | Quân |
| SRCH, STAT, AUDIO | Nhi | Huy |
