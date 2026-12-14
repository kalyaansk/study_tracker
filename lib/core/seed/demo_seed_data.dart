import '../models/study_group.dart';
import '../models/study_session.dart';
import '../models/study_subject.dart';

class DemoSeedBundle {
  const DemoSeedBundle({
    required this.groups,
    required this.subjects,
    required this.sessions,
  });

  final List<StudyGroup> groups;
  final List<StudySubject> subjects;
  final List<StudySession> sessions;
}

/// Generates realistic starter demo data closely matching the approved Stitch screens
/// (College, Placements, GATE, Projects + 1 archived semester group + multi-week history).
DemoSeedBundle buildStitchDemoSeed({DateTime? nowLocal}) {
  final now = nowLocal ?? DateTime.now();
  final createdUtc = now.subtract(const Duration(days: 120)).toUtc();

  final groups = [
    StudyGroup(
      id: 'grp_college',
      name: 'College',
      colorHex: '#38BDF8',
      iconKey: 'school',
      weeklyTargetMinutes: 720, // 12h/wk
      sortOrder: 0,
      createdAtUtc: createdUtc,
      updatedAtUtc: createdUtc,
    ),
    StudyGroup(
      id: 'grp_placements',
      name: 'Placements',
      colorHex: '#34D399',
      iconKey: 'work',
      weeklyTargetMinutes: 600, // 10h/wk
      sortOrder: 1,
      createdAtUtc: createdUtc,
      updatedAtUtc: createdUtc,
    ),
    StudyGroup(
      id: 'grp_gate',
      name: 'GATE',
      colorHex: '#FBBF24',
      iconKey: 'bolt',
      weeklyTargetMinutes: 360, // 6h/wk
      sortOrder: 2,
      createdAtUtc: createdUtc,
      updatedAtUtc: createdUtc,
    ),
    StudyGroup(
      id: 'grp_projects',
      name: 'Projects',
      colorHex: '#C084FC',
      iconKey: 'rocket_launch',
      weeklyTargetMinutes: 240, // 4h/wk
      sortOrder: 3,
      createdAtUtc: createdUtc,
      updatedAtUtc: createdUtc,
    ),
    StudyGroup(
      id: 'grp_sem4_archive',
      name: 'Semester 4',
      colorHex: '#6CCBD4',
      iconKey: 'folder',
      weeklyTargetMinutes: 480,
      sortOrder: 4,
      isArchived: true,
      createdAtUtc: createdUtc,
      updatedAtUtc: createdUtc,
    ),
  ];

  final subjects = [
    StudySubject(
      id: 'sub_dsa',
      groupId: 'grp_college',
      name: 'DSA',
      shadeIndex: 0,
      iconKey: 'code',
      weeklyTargetMinutes: 420, // 7h/wk
      sortOrder: 0,
      createdAtUtc: createdUtc,
      updatedAtUtc: createdUtc,
    ),
    StudySubject(
      id: 'sub_linear_algebra',
      groupId: 'grp_college',
      name: 'Linear Algebra',
      shadeIndex: 1,
      iconKey: 'functions',
      weeklyTargetMinutes: 300, // 5h/wk
      sortOrder: 1,
      createdAtUtc: createdUtc,
      updatedAtUtc: createdUtc,
    ),
    StudySubject(
      id: 'sub_leetcode',
      groupId: 'grp_placements',
      name: 'LeetCode',
      shadeIndex: 0,
      iconKey: 'terminal',
      weeklyTargetMinutes: 360, // 6h/wk
      sortOrder: 0,
      createdAtUtc: createdUtc,
      updatedAtUtc: createdUtc,
    ),
    StudySubject(
      id: 'sub_aptitude',
      groupId: 'grp_placements',
      name: 'Aptitude',
      shadeIndex: 1,
      iconKey: 'psychology',
      weeklyTargetMinutes: 240, // 4h/wk
      sortOrder: 1,
      createdAtUtc: createdUtc,
      updatedAtUtc: createdUtc,
    ),
    StudySubject(
      id: 'sub_coa',
      groupId: 'grp_gate',
      name: 'Computer Organization (COA)',
      shadeIndex: 0,
      iconKey: 'memory',
      weeklyTargetMinutes: 360, // 6h/wk
      sortOrder: 0,
      createdAtUtc: createdUtc,
      updatedAtUtc: createdUtc,
    ),
    StudySubject(
      id: 'sub_ai_agent',
      groupId: 'grp_projects',
      name: 'AI Agent Prototype',
      shadeIndex: 0,
      iconKey: 'smart_toy',
      weeklyTargetMinutes: 240, // 4h/wk
      sortOrder: 0,
      createdAtUtc: createdUtc,
      updatedAtUtc: createdUtc,
    ),
    StudySubject(
      id: 'sub_os_archive',
      groupId: 'grp_sem4_archive',
      name: 'Operating Systems',
      shadeIndex: 0,
      iconKey: 'database',
      weeklyTargetMinutes: 300,
      sortOrder: 0,
      isArchived: true,
      createdAtUtc: createdUtc,
      updatedAtUtc: createdUtc,
    ),
  ];

  final sessions = <StudySession>[];
  var seq = 0;

  void addSession({
    required int daysAgo,
    required int startHour,
    required int startMinute,
    required int durationMinutes,
    required String subjectId,
    required String groupId,
    required String note,
    List<String> tags = const [],
    TimerMode mode = TimerMode.pomodoro,
    bool isManual = false,
  }) {
    final day = DateTime(now.year, now.month, now.day)
        .subtract(Duration(days: daysAgo));
    final startLocal =
        DateTime(day.year, day.month, day.day, startHour, startMinute);
    final endLocal = startLocal.add(Duration(minutes: durationMinutes));
    seq++;
    sessions.add(
      StudySession(
        id: 'seed_ses_$seq',
        subjectId: subjectId,
        groupId: groupId,
        startTimeUtc: startLocal.toUtc(),
        endTimeUtc: endLocal.toUtc(),
        durationSeconds: durationMinutes * 60,
        mode: mode,
        tags: tags,
        note: note,
        isManual: isManual,
        createdAtUtc: endLocal.toUtc(),
        updatedAtUtc: endLocal.toUtc(),
      ),
    );
  }

  // Today (total 3h 40m = 220m, matching Stitch 3h 40m / 5h goal)
  addSession(
    daysAgo: 0,
    startHour: 7,
    startMinute: 0,
    durationMinutes: 80, // 1h 20m
    subjectId: 'sub_dsa',
    groupId: 'grp_college',
    note: 'Solved 4 graph traversal problems (BFS & Dijkstra)',
    tags: const ['#GATE', 'Deep Focus'],
  );
  addSession(
    daysAgo: 0,
    startHour: 9,
    startMinute: 0,
    durationMinutes: 65, // 1h 05m
    subjectId: 'sub_leetcode',
    groupId: 'grp_placements',
    note: 'Sliding window & two-pointer medium set',
    tags: const ['#Placements', 'Practice'],
  );
  addSession(
    daysAgo: 0,
    startHour: 11,
    startMinute: 15,
    durationMinutes: 50, // 50m
    subjectId: 'sub_ai_agent',
    groupId: 'grp_projects',
    note: 'Implemented tool-calling router and evaluation loop',
    tags: const ['Deep Focus'],
    mode: TimerMode.stopwatch,
  );
  addSession(
    daysAgo: 0,
    startHour: 14,
    startMinute: 0,
    durationMinutes: 25, // 25m
    subjectId: 'sub_aptitude',
    groupId: 'grp_placements',
    note: 'Timed quantitative aptitude drill (Permutations)',
    tags: const ['#Placements', 'Practice'],
    mode: TimerMode.countdown,
  );

  // Yesterday (daysAgo: 1) — 4h 30m
  addSession(
    daysAgo: 1,
    startHour: 7,
    startMinute: 30,
    durationMinutes: 95,
    subjectId: 'sub_linear_algebra',
    groupId: 'grp_college',
    note: 'Eigenvalues, eigenvectors, and diagonalization proofs',
    tags: const ['#GATE', 'Revision'],
  );
  addSession(
    daysAgo: 1,
    startHour: 10,
    startMinute: 0,
    durationMinutes: 90,
    subjectId: 'sub_coa',
    groupId: 'grp_gate',
    note: 'Cache mapping & pipelining hazard numericals',
    tags: const ['#GATE', 'Deep Focus'],
  );
  addSession(
    daysAgo: 1,
    startHour: 16,
    startMinute: 0,
    durationMinutes: 85,
    subjectId: 'sub_leetcode',
    groupId: 'grp_placements',
    note: 'Dynamic programming on trees & memoization',
    tags: const ['#Placements', 'Practice'],
  );

  // Past 2–13 days (maintains a crisp 14-day streak + rich week calendar/analytics)
  final weekTemplates = [
    // daysAgo: 2
    [
      (7, 0, 90, 'sub_dsa', 'grp_college', 'Dynamic programming knapsack variants', ['#GATE']),
      (14, 0, 75, 'sub_coa', 'grp_gate', 'Instruction set architecture & addressing modes', ['#GATE', 'Revision']),
      (17, 30, 80, 'sub_ai_agent', 'grp_projects', 'Structured JSON prompt output validation', ['Deep Focus']),
    ],
    // daysAgo: 3
    [
      (8, 0, 100, 'sub_dsa', 'grp_college', 'Segment trees & Fenwick tree range queries', ['#GATE', 'Deep Focus']),
      (11, 0, 75, 'sub_leetcode', 'grp_placements', 'Mock interview timed contest (3/4 solved)', ['#Placements']),
      (16, 30, 65, 'sub_aptitude', 'grp_placements', 'Probability & combinatorics problem set', ['#Placements', 'Practice']),
    ],
    // daysAgo: 4
    [
      (6, 45, 90, 'sub_linear_algebra', 'grp_college', 'Orthogonal projections & Gram-Schmidt process', ['Revision']),
      (10, 15, 75, 'sub_coa', 'grp_gate', 'Virtual memory & page table translation', ['#GATE']),
      (18, 0, 80, 'sub_dsa', 'grp_college', 'Shortest path algorithms (Bellman-Ford & Floyd-Warshall)', ['#GATE', 'Deep Focus']),
    ],
    // daysAgo: 5
    [
      (8, 30, 85, 'sub_leetcode', 'grp_placements', 'Binary search on answer space patterns', ['#Placements', 'Practice']),
      (14, 30, 75, 'sub_linear_algebra', 'grp_college', 'SVD decomposition & matrix rank applications', ['Deep Focus']),
      (19, 0, 85, 'sub_ai_agent', 'grp_projects', 'Local storage persistence and state recovery', ['Deep Focus']),
    ],
    // daysAgo: 6
    [
      (9, 0, 90, 'sub_dsa', 'grp_college', 'Trie & string matching (KMP, Rabin-Karp)', ['#GATE']),
      (15, 0, 75, 'sub_aptitude', 'grp_placements', 'Data interpretation & logical reasoning sets', ['#Placements']),
      (18, 0, 75, 'sub_coa', 'grp_gate', 'ALU design & Booth multiplication review', ['#GATE', 'Revision']),
    ],
  ];

  for (var d = 2; d <= 13; d++) {
    final entries = weekTemplates[(d - 2) % weekTemplates.length];
    for (final entry in entries) {
      addSession(
        daysAgo: d,
        startHour: entry.$1,
        startMinute: entry.$2,
        durationMinutes: entry.$3,
        subjectId: entry.$4,
        groupId: entry.$5,
        note: entry.$6,
        tags: entry.$7,
      );
    }
  }

  // Historical heatmap activity (days 15–110) with realistic cadence & occasional rest days
  final historicalSubjects = [
    ('sub_dsa', 'grp_college', 'DSA practice block', ['#GATE']),
    ('sub_linear_algebra', 'grp_college', 'Linear Algebra exercises', ['Revision']),
    ('sub_leetcode', 'grp_placements', 'LeetCode daily challenge', ['#Placements']),
    ('sub_coa', 'grp_gate', 'GATE COA revision', ['#GATE']),
    ('sub_ai_agent', 'grp_projects', 'AI Agent sprint', ['Deep Focus']),
    ('sub_aptitude', 'grp_placements', 'Aptitude speed drill', ['#Placements']),
  ];

  for (var d = 15; d <= 105; d++) {
    // Leave realistic rest days (~1-2 per week)
    if (d % 7 == 0 || (d % 11 == 0 && d > 25)) continue;
    final pick1 = historicalSubjects[d % historicalSubjects.length];
    final dur1 = 60 + ((d * 17) % 75);
    addSession(
      daysAgo: d,
      startHour: 9,
      startMinute: 0,
      durationMinutes: dur1,
      subjectId: pick1.$1,
      groupId: pick1.$2,
      note: pick1.$3,
      tags: pick1.$4,
      isManual: d % 5 == 0,
    );

    if (d % 2 == 0) {
      final pick2 = historicalSubjects[(d + 2) % historicalSubjects.length];
      final dur2 = 45 + ((d * 13) % 65);
      addSession(
        daysAgo: d,
        startHour: 16,
        startMinute: 30,
        durationMinutes: dur2,
        subjectId: pick2.$1,
        groupId: pick2.$2,
        note: pick2.$3,
        tags: pick2.$4,
      );
    }
  }

  sessions.sort((a, b) => b.startTimeUtc.compareTo(a.startTimeUtc));

  return DemoSeedBundle(
    groups: groups,
    subjects: subjects,
    sessions: sessions,
  );
}
