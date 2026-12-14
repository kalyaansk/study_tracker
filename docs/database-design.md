# Database & Local Persistence Design — Study Tracker

> **V1 Engine:** Browser Local Persistence via `shared_preferences` (`window.localStorage` on Flutter Web; `SharedPreferences` on Android).  
> **Schema Strategy:** Flat JSON documents with string UUID v4 keys and UTC ISO-8601 timestamps mirroring Cloud Firestore collections 1:1 so cloud sync can be plugged in later without data migration friction.

---

## 1. Storage Keys & Future Firestore Mapping

| Local Storage Key | Future Firestore Path | Description |
| :--- | :--- | :--- |
| `st_v1_groups` | `users/{uid}/groups/{groupId}` | JSON array of `StudyGroup` documents |
| `st_v1_subjects` | `users/{uid}/subjects/{subjectId}` | JSON array of `StudySubject` documents |
| `st_v1_sessions` | `users/{uid}/sessions/{sessionId}` | JSON array of `StudySession` documents |
| `st_v1_active_timer` | `users/{uid}/runtime/active_timer` | Single JSON object for persisted running/paused timer |
| `st_v1_preferences` | `users/{uid}/settings/preferences` | Single JSON object for user preferences & streak rules |
| `st_v1_meta` | *(local only)* | `{ schemaVersion: 1, seededDemoData: bool, lastSavedAtUtc: string }` |

---

## 2. Document Schemas

### `StudyGroup`
```json
{
  "id": "grp_college",
  "name": "College",
  "colorHex": "#38BDF8",
  "iconKey": "school",
  "weeklyTargetMinutes": 720,
  "sortOrder": 0,
  "isArchived": false,
  "createdAtUtc": "2026-12-01T08:00:00.000Z",
  "updatedAtUtc": "2026-12-12T10:00:00.000Z"
}
```

### `StudySubject`
```json
{
  "id": "sub_dsa",
  "groupId": "grp_college",
  "name": "DSA",
  "colorHexOverride": null,
  "shadeIndex": 0,
  "iconKey": "code",
  "weeklyTargetMinutes": 420,
  "sortOrder": 0,
  "isArchived": false,
  "createdAtUtc": "2026-12-01T08:00:00.000Z",
  "updatedAtUtc": "2026-12-12T10:00:00.000Z"
}
```
*Rule:* Every `StudySubject` belongs to exactly **one** `groupId` (no double-counting). Group rolled-up totals always equal the exact sum of member subjects' sessions.

### `StudySession`
```json
{
  "id": "ses_uuid_v4",
  "subjectId": "sub_dsa",
  "groupId": "grp_college",
  "startTimeUtc": "2026-12-12T06:30:00.000Z",
  "endTimeUtc": "2026-12-12T08:00:00.000Z",
  "durationSeconds": 5400,
  "mode": "pomodoro",
  "tags": ["#GATE", "Deep Focus"],
  "note": "Solved 4 graph traversal problems (BFS & Dijkstra)",
  "isManual": false,
  "splitParentId": null,
  "createdAtUtc": "2026-12-12T08:00:00.000Z",
  "updatedAtUtc": "2026-12-12T08:00:00.000Z"
}
```
*Rules:*
- `durationSeconds >= 60` enforced on save (`< 60s` live sessions are discarded with toast).
- Midnight-crossing sessions are split at local `00:00` into two records sharing `splitParentId`.

### `ActiveTimerState`
```json
{
  "isRunning": true,
  "isPaused": false,
  "mode": "pomodoro",
  "subjectId": "sub_dsa",
  "startedAtUtc": "2026-12-12T11:30:00.000Z",
  "pausedAtUtc": null,
  "accumulatedPausedSeconds": 0,
  "targetDurationSeconds": 3000,
  "pomodoroPhase": "focus",
  "pomodoroCycleIndex": 2,
  "draftNote": "",
  "draftTags": ["#GATE"]
}
```
*Rule:* Persisted immediately on start, pause, resume, subject switch, mode switch, and note/tag edits so accidental browser refreshes restore exact elapsed time with zero drift.

### `UserPreferences`
```json
{
  "themeMode": "luminousGlass",
  "dailyGoalMinutes": 300,
  "dailyStreakMinMinutes": 240,
  "weeklyAllowedRestDays": 1,
  "pomodoroFocusMinutes": 50,
  "pomodoroShortBreakMinutes": 10,
  "pomodoroLongBreakMinutes": 20,
  "pomodoroCyclesBeforeLongBreak": 4,
  "autoStartBreaks": true,
  "soundEnabled": true,
  "customTags": ["#GATE", "#Placements", "Deep Focus", "Revision", "Practice"]
}
```

---

## 3. Starter Demo Seed, Clear & JSON Backup Envelope

### First-Launch Seed Lifecycle
- On first launch (`st_v1_meta` absent), the app seeds realistic demo data matching the approved Stitch screens:
  - 4 active groups (`College`, `Placements`, `GATE`, `Projects`) + 1 archived sample group (`Sem 4 Archive`) so the `Active (4) | Archived (1)` switcher is immediately demonstrable.
  - Subjects (`DSA`, `Linear Algebra`, `LeetCode`, `Aptitude`, `Computer Organization (COA)`, `AI Agent Prototype`).
  - Realistic study sessions across recent months (populating Today's progress ring, Calendar week blocks, Analytics KPIs, 52-week Heatmap, and Session History).
- **1-Click "Clear / Start Fresh" (Settings Card 5):** Confirms with the user, clears all seeded/stored sessions, groups, and subjects, sets `seededDemoData: false` in `st_v1_meta`, and transitions cleanly to empty states (never re-seeding automatically on reload).

### JSON Backup Export / Import Envelope
```json
{
  "app": "study_tracker",
  "schemaVersion": 1,
  "exportedAtUtc": "2026-12-12T12:30:00.000Z",
  "groups": [],
  "subjects": [],
  "sessions": [],
  "preferences": {}
}
```
- **Export:** Triggers a browser file download (`study-tracker-backup-YYYY-MM-DD.json`).
- **Import:** Validates JSON structure and `schemaVersion`, previews record counts, and atomically restores all collections into local storage.
