# Architecture — Study Tracker (Local-First V1, Firestore-Ready)

> **Target Platform (V1):** Flutter Web Desktop PWA (macOS Chrome, CanvasKit renderer, primary viewport `1440×900`, responsive down to `1024×768`).  
> **Phase 2 Readiness:** Pure Dart domain logic & repository boundaries keep Android Mobile adaptive layouts and Firebase Cloud Firestore integration drop-in replaceable.

---

## 1. High-Level Layered Structure

```text
lib/
├── main.dart                         # App bootstrap, SharedPreferences init, ProviderScope
├── app/
│   ├── router.dart                   # GoRouter ShellRoute (/focus, /calendar, /analytics, /history, /subjects, /settings)
│   ├── theme/
│   │   ├── glass_tokens.dart         # Approved Stitch color, blur, specular rim & radius tokens
│   │   ├── app_theme.dart            # Inter typography, tabular-nums helpers, Material ThemeData
│   │   ├── fluid_mesh_background.dart# 5-stop silk mesh CustomPainter (Luminous + Deep Dark)
│   │   ├── glass_container.dart      # RepaintBoundary + ClipRRect + BackdropFilter + asymmetric specular rim
│   │   ├── glass_pill_button.dart    # Water-droplet refractive pill & circular icon buttons
│   │   ├── glass_segmented_control.dart
│   │   └── group_dot.dart            # GroupDot & TagChip primitives
│   └── shell/
│       ├── app_shell.dart            # Persistent backdrop + floating sidebar + routed stage + keyboard shortcuts
│       └── app_shell_sidebar.dart    # Brand mark, 5 nav pills, collapsible GROUPS tree, Settings button
├── core/
│   ├── models/                       # Immutable domain models (StudyGroup, StudySubject, StudySession, ActiveTimerState, UserPreferences)
│   ├── repositories/                 # Abstract contracts (Firestore-ready)
│   ├── storage/                      # LocalJsonStore (browser localStorage) + Local*Repository implementations + JSON backup/restore
│   ├── services/                     # Pure Dart engines: TimerEngine, AnalyticsAggregator, StreakCalculator, MidnightSessionSplitter, OverlapValidator, WebTabTitleService, WebAudioChimeService
│   └── seed/                         # First-run realistic Stitch demo data + 1-click reset/clear
└── features/
    ├── focus/                        # Screen 1: Focus Timer
    ├── calendar/                     # Screen 2: Time-Block Calendar
    ├── analytics/                    # Screen 3: Analytics Dashboard
    ├── history/                      # Screen 4: Session History & shared Log/Edit Manual Session Modal
    ├── subjects/                     # Screen 5: Groups & Subjects Manager
    └── settings/                     # Screen 6: Settings & Local Storage Backup/Reset
```

---

## 2. State Management & Dependency Injection (`flutter_riverpod`)
- **Single Source of Truth:** All domain collections (`groups`, `subjects`, `sessions`, `activeTimer`, `preferences`) are managed by Riverpod `Notifier`s backed by abstract repository interfaces.
- **Zero Codegen Overhead:** Uses standard `Provider`, `NotifierProvider`, and derived `Provider` selectors for fast hot-reload cycles.
- **Future Firestore Migration Path:**
  - Today (V1): `groupRepositoryProvider` resolves to `LocalStudyGroupRepository(localJsonStore)`.
  - Future (Cloud Sync): Override the 5 repository providers in `ProviderScope` with `Firestore*Repository` implementations; zero UI or service files need changes.

---

## 3. Navigation & Persistent Shell (`go_router`)
- Uses `ShellRoute` so `FluidMeshBackground` and `AppShellSidebar` mount **once** at the app root.
- Switching between `/focus`, `/calendar`, `/analytics`, `/history`, `/subjects`, and `/settings` swaps only the right-hand content stage—preventing backdrop flicker or sidebar state loss (expanded/collapsed groups stay preserved).
- Responsive breakpoint: Below `1024px` width, the `240px` floating sidebar smoothly compacts into a `76px` floating icon rail with tooltips.

---

## 4. Performance & CanvasKit Guardrails
- **Strict CanvasKit:** Run/build with default CanvasKit renderer (never `--wasm`/`skwasm`).
- **Repaint Isolation:**
  - `FluidMeshBackground` is isolated inside a static `RepaintBoundary`.
  - Every `GlassContainer` wraps `BackdropFilter` inside its own `RepaintBoundary` + `ClipRRect`.
  - The 60 FPS Focus Timer ring and ticking clock readout sit in dedicated narrow-rebuild consumer widgets so ticks never trigger full-screen backdrop repaints.

---

## 5. Pure Dart Domain Services (Unit-Testable)
- **`TimerEngine`:** Computes elapsed/remaining time strictly from persisted UTC timestamps (`startedAtUtc`, `pausedAtUtc`, `accumulatedPausedSeconds`)—immune to browser tab throttling, sleep, or refreshes.
- **`MidnightSessionSplitter`:** Splits any session crossing local `00:00` into linked daily slices (`splitParentId`) for accurate Calendar blocks, daily KPIs, and Heatmap cells.
- **`OverlapValidator`:** Detects time-range collisions against existing sessions during manual logging/editing.
- **`StreakCalculator`:** Walks local calendar dates backward from today, checking `dailyStreakMinMinutes` and automatically applying unused weekly rest days (resetting every Monday).
- **`AnalyticsAggregator`:** Computes KPI totals, comparison deltas, 52-week heatmap intensities, stacked daily bar series (Group or Subject mode), donut breakdown, and weekly goal rollups from a unified `AnalyticsFilterState`.
- **`WebTabTitleService` & `WebAudioChimeService`:** Browser-only utilities guarded cleanly via `package:web` (and conditional stubs for future Android builds) for live tab title (`42:18 • DSA`) and subtle Web Audio completion chimes.
