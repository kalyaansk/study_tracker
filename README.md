# Study Tracker

A distraction-free **Luminous Liquid Glass** study timer, time-block calendar, and analytics workspace built with **Flutter Web (CanvasKit)** as an installable desktop PWA.

**Live Web App:** [study-tracker-app-007.web.app](https://study-tracker-app-007.web.app)

---

## Key V1 Features

### Focus Workspace & Ultra-Low-GPU Timer Engine
- **Three Timer Modes:** **Pomodoro** (configurable focus, short break, long break, and auto-start breaks), **Stopwatch** (uninterrupted flow mode), and **Countdown** (quick `25m / 45m / 60m / 90m` target blocks).
- **1-Second UTC Timestamp Architecture:** Elapsed and remaining durations are derived from persisted UTC timestamps on a strict **1-second `Timer.periodic`** (1 FPS max) rather than tick counters or continuous 60 FPS animations—guaranteeing zero drift across tab refreshes/throttling while keeping macOS Chrome GPU/CPU usage calm.
- **Seamless Mid-Session Subject Switching:** Switch subjects from the medallion picker (`S`) or left sidebar at any time; active focus sessions (`≥ 60s`) are automatically saved and split cleanly across midnight if needed.
- **Keyboard Shortcuts & Tab Title:** Press `Space` to start/pause, `S` to switch subjects, and see the live countdown directly in the browser/Dock window title (`42:18 • DSA`) with synthesized Web Audio completion chimes.

### Auto-Pause on OS Screen Lock & Laptop Sleep
- Optional **Auto-pause on screen lock & laptop sleep** toggle in Settings that keeps background studying running when switching apps/windows (never pauses on `visibilitychange`).
- Combines Chrome's `IdleDetector` API (triggering strictly on `screenState == 'locked'`, never on `userState == 'idle'`), Page Lifecycle `freeze` events, and a **`> 95s` heartbeat sleep-gap rollback** that rolls paused elapsed time back to the last awake heartbeat so sleep duration is never logged as study time.

### Luminous Liquid Glass UI & Desktop PWA
- **True Frosted Glass Aesthetic:** Deep ocean-teal translucent surfaces with calibrated CanvasKit Gaussian blurs, asymmetric top-left specular rims, and isolated `RepaintBoundary` layers over a 5-stop coral-pink, ocean-teal, and aqua-mist silk mesh (plus a **Deep Dark Glass** theme option).
- **Installable macOS PWA:** Custom squircle Liquid Glass app icon, standalone Dock window support, and responsive floating sidebar that compacts to an icon rail on narrower viewports (`< 1024px`).

### Calendar, Analytics, History & Organization
- **Two-Level Hierarchy (`Group → Subject`):** Organize subjects under color-coded Groups with inherited color shades, weekly hour targets, rolled-up totals (zero double-counting), and single/bulk archiving.
- **Time-Block Calendar (`Day | Week | Month`):** Hourly timeline grid with Google Calendar-style toggleable Group layers, luminous current-time indicator, anchored high-blur Session Detail Popover, and click-any-slot manual logging.
- **Interactive Analytics Dashboard:** Universal Filter Bar (`Compare Groups | Compare Subjects`, Scope, `Today | This Week | This Month | Custom`), 4 KPI cards with Monday-reset weekly rest-day streaks, 52-week Consistency Heatmap, Stacked Daily/Weekly Bar Chart, Thin-Ring Donut + Goal Progress Bars, and **click-to-drill-down** filtering.
- **Searchable Session History:** Date-grouped chronological log with search, Group/Subject/Tag/Date filters (including an ocean-teal specific-date picker), and a shared manual Log/Edit Session modal with live duration calculation, midnight-crossing auto-split, and overlap conflict validation.
- **Local-First Persistence & JSON Backup:** All data persists locally in browser storage with 1-click **Export JSON**, **Import JSON**, **Restore Demo Data**, and **Clear / Start Fresh** controls.

---

## Tech Stack & Architecture

- **Framework:** Flutter Web (`3.41+`, Dart `3.11+`) with **CanvasKit** renderer (required for consistent `BackdropFilter` Gaussian blurs; do not build with `--wasm` / `skwasm`).
- **State & Dependency Injection:** `flutter_riverpod` (`StateNotifier` + derived selectors).
- **Routing:** `go_router` with a persistent `ShellRoute` so the root mesh backdrop and sidebar never rebuild or flicker during tab transitions.
- **Charts & UI:** `fl_chart`, `google_fonts` (`Inter` with mandatory `FontFeature.tabularFigures()`), `material_symbols_icons`, and custom `CustomPainter`s (fluid mesh, progress rings, 52-week heatmap, specular rims).
- **Persistence & Hosting:** `shared_preferences` behind abstract Firestore-ready repository interfaces (`lib/core/repositories/`), deployed on **Firebase Hosting**.

```text
lib/
├── main.dart                     # Bootstrap, SharedPreferences seed & fallback error UI
├── app/
│   ├── router.dart               # GoRouter ShellRoute with 160ms content fade
│   ├── shell/                    # Persistent AppShell & collapsible floating sidebar
│   └── theme/                    # Liquid Glass tokens, FluidMeshBackground & glass widgets
├── core/
│   ├── models/                   # Immutable Firestore-compatible JSON models
│   ├── repositories/             # Abstract contracts (swap Local -> Firestore in V2)
│   ├── storage/                  # LocalJsonStore & Local*Repository implementations
│   ├── services/                 # Pure Dart engines (Timer, Streak, Overlap, MidnightSplit, Analytics, Web Interop)
│   └── seed/                     # First-launch starter dataset
└── features/
    ├── focus/                    # Screen 1: Focus Timer & Subject Switcher
    ├── calendar/                 # Screen 2: Day / Week / Month Time-Block Calendar
    ├── analytics/                # Screen 3: Analytics Dashboard & Drill-Down
    ├── history/                  # Screen 4: Session History & Log/Edit Session Modal
    ├── subjects/                 # Screen 5: Groups, Subjects & Weekly Goals Manager
    └── settings/                 # Screen 6: Theme, Goals, Pomodoro, Auto-Pause & Backup
```

For deeper technical details, see [docs/architecture.md](docs/architecture.md) and [docs/database-design.md](docs/database-design.md).

---

## Quick Start

### Prerequisites
- Flutter SDK (`3.41+`, stable channel) with Chrome web support enabled.

### Run Locally
```bash
# Install dependencies
flutter pub get

# Run in Chrome (CanvasKit renderer)
flutter run -d chrome
```

### Test & Static Analysis
```bash
dart analyze
flutter test
```

### Production Web Build
> Use `--no-tree-shake-icons` so `MaterialSymbolsOutlined` variable-font glyphs remain intact in release builds, and omit `--wasm` to keep CanvasKit `BackdropFilter` rendering consistent.

```bash
flutter build web --no-tree-shake-icons
```

---

## V2 Roadmap
- **Cloud Sync:** Firebase Authentication + Cloud Firestore implementing the existing repository contracts in `lib/core/repositories/`.
- **Adaptive Android App:** Mobile bottom-navigation layout layered onto the same pure Dart timer, streak, and analytics engines, plus persistent lock-screen timer notifications.
- **Extended Insights:** Peak-hour distribution charts, nested sub-topics, and CSV/Markdown session export.

---

## License

This project is licensed under the **MIT License** — see the [LICENSE](LICENSE) file for details.
