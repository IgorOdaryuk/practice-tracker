// Bass practice roadmap: the deterministic engine that turns a chosen goal +
// years of experience into an ordered list of practice stages.
//
// See `docs/bass_roadmap.md` for the content spec this mirrors. Content here is
// the current draft (easy to tune — it's just data); the *mechanism*
// (goal → cluster → prerequisite chain → level-gated stages) is what's fixed.

/// How deep into the prerequisites a roadmap starts. Derived from exact years
/// (we store the precise number for the user's "diagnosis"; gating buckets it).
enum ExperienceLevel { beginner, intermediate, advanced }

/// 1 year → beginner · 2–4 → intermediate · 5+ → advanced.
ExperienceLevel experienceFromYears(int years) {
  if (years <= 1) return ExperienceLevel.beginner;
  if (years <= 4) return ExperienceLevel.intermediate;
  return ExperienceLevel.advanced;
}

/// One step of a roadmap: a focus plus 1–3 concrete things to practice.
class RoadmapStage {
  const RoadmapStage({
    required this.id,
    required this.title,
    required this.items,
    this.advancedOnly = false,
    this.videoUrl,
  });

  final String id;
  final String title;
  final List<String> items;

  /// Only surfaces for advanced players (e.g. double-thumb slap, key theory).
  final bool advancedOnly;

  /// Optional lesson video demonstrating this stage (an *unlisted* YouTube link,
  /// so it opens by URL without being public). Shows a "Watch lesson" button.
  final String? videoUrl;
}

/// A skill domain — an ordered progression of stages.
class SkillCluster {
  const SkillCluster({
    required this.id,
    required this.name,
    required this.stages,
  });

  final String id;
  final String name;
  final List<RoadmapStage> stages;
}

/// A user-facing goal chip: points at a target cluster and the prerequisite
/// clusters the roadmap walks through first.
class BassGoal {
  const BassGoal({
    required this.id,
    required this.label,
    required this.targetClusterId,
    this.prereqClusterIds = const [],
  });

  final String id;
  final String label;
  final String targetClusterId;
  final List<String> prereqClusterIds;
}

// --- Cluster catalogue (draft content) -------------------------------------

const SkillCluster _fundamentals = SkillCluster(
  id: 'F',
  name: 'Fundamentals',
  stages: [
    RoadmapStage(
      id: 'F1',
      title: 'Fretting-hand basics',
      items: [
        'One-finger-per-fret',
        '1-2-3-4 chromatic',
        'Fret cleanly by the fret wire',
      ],
    ),
    RoadmapStage(
      id: 'F2',
      title: 'Plucking hand',
      items: ['Alternate index/middle', 'Even tone', 'Rest strokes'],
    ),
    RoadmapStage(
      id: 'F3',
      title: 'Hand sync',
      items: ['Slow 1-2-3-4 with a metronome', 'Both hands locked'],
    ),
    RoadmapStage(
      id: 'F4',
      title: 'String crossing & muting',
      items: [
        'Clean crossing',
        'Mute unused strings (floating thumb / left-hand mute)',
      ],
    ),
    RoadmapStage(
      id: 'F5',
      title: 'Speed & cleanliness',
      items: ['Nudge the metronome up on chromatics/scales'],
    ),
  ],
);

const SkillCluster _timing = SkillCluster(
  id: 'T',
  name: 'Timing / Groove',
  stages: [
    RoadmapStage(
      id: 'T1',
      title: 'Quarter-note pulse',
      items: ['Roots on 1-2-3-4 with the click, dead steady'],
    ),
    RoadmapStage(
      id: 'T2',
      title: 'Subdivisions',
      items: ['8ths → 16ths → triplets against the click'],
    ),
    RoadmapStage(
      id: 'T3',
      title: 'Pocket & placement',
      items: ['Ahead / behind the beat', 'Click on 2 & 4'],
    ),
    RoadmapStage(
      id: 'T4',
      title: 'Space & dynamics',
      items: ['Rests', 'Ghost notes', 'Note-length control'],
    ),
    RoadmapStage(
      id: 'T5',
      title: 'Play-along',
      items: ['Lock to drum loops / real tracks'],
    ),
  ],
);

const SkillCluster _theory = SkillCluster(
  id: 'Th',
  name: 'Fretboard / Theory',
  stages: [
    RoadmapStage(
      id: 'Th1',
      title: 'Notes on the fretboard',
      items: ['Natural notes on E/A/D/G', 'Octave shapes'],
    ),
    RoadmapStage(
      id: 'Th2',
      title: 'Intervals',
      items: ['Octave & 5th shapes', 'Then 3rds'],
    ),
    RoadmapStage(
      id: 'Th3',
      title: 'Major scale',
      items: ['Construction & fingerings (one position → across the neck)'],
    ),
    RoadmapStage(
      id: 'Th4',
      title: 'Minor scale + number system',
      items: ['Roots by scale degree'],
    ),
    RoadmapStage(
      id: 'Th5',
      title: 'Chord tones / arpeggios',
      items: ['Root-3-5(-7)', 'Triads'],
    ),
    RoadmapStage(
      id: 'Th6',
      title: 'Keys',
      items: ['Circle of 5ths', 'Diatonic chords'],
      advancedOnly: true,
    ),
  ],
);

const SkillCluster _repertoire = SkillCluster(
  id: 'R',
  name: 'Repertoire / Ear',
  stages: [
    RoadmapStage(
      id: 'R1',
      title: 'Learn a simple song',
      items: ['From tab/notation', 'Play along'],
    ),
    RoadmapStage(
      id: 'R2',
      title: 'Root-finding by ear',
      items: ['Identify the root of a chord'],
    ),
    RoadmapStage(
      id: 'R3',
      title: 'Transcribe a short line',
      items: ['A short bassline, by ear'],
    ),
    RoadmapStage(
      id: 'R4',
      title: 'Build a set',
      items: ['3–5 songs you can play start-to-finish'],
    ),
  ],
);

const SkillCluster _improv = SkillCluster(
  id: 'I',
  name: 'Improvisation',
  stages: [
    RoadmapStage(
      id: 'I1',
      title: 'Walking bass basics',
      items: ['Roots + approach notes over I–IV–V'],
    ),
    RoadmapStage(
      id: 'I2',
      title: 'Chord-tone targeting',
      items: ['Land chord tones on the beat'],
    ),
    RoadmapStage(
      id: 'I3',
      title: 'Passing & chromatic tones',
      items: ['Connect chord tones smoothly'],
    ),
    RoadmapStage(
      id: 'I4',
      title: 'Fills & turnarounds',
      items: ['Tasteful fills into the 1'],
    ),
    RoadmapStage(
      id: 'I5',
      title: 'Write your own lines',
      items: ['Compose over a progression'],
      advancedOnly: true,
    ),
  ],
);

const SkillCluster _slap = SkillCluster(
  id: 'S',
  name: 'Slap / Advanced',
  stages: [
    RoadmapStage(
      id: 'S1',
      title: 'Thumb slap',
      items: ['Consistent thumb on open strings'],
    ),
    RoadmapStage(
      id: 'S2',
      title: 'Popping',
      items: ['Index/middle pop', 'Thumb-pop alternation'],
    ),
    RoadmapStage(
      id: 'S3',
      title: 'Ghost notes & muted grooves',
      items: ['Percussive muted slap'],
    ),
    RoadmapStage(
      id: 'S4',
      title: 'Slap patterns at tempo',
      items: ['Grooves with the click'],
    ),
    RoadmapStage(
      id: 'S5',
      title: 'Double thumb & advanced',
      items: ['Double-thumb technique'],
      advancedOnly: true,
    ),
  ],
);

const SkillCluster _reading = SkillCluster(
  id: 'Rd',
  name: 'Reading',
  stages: [
    RoadmapStage(
      id: 'Rd1',
      title: 'Rhythm reading',
      items: ['Quarter/eighth/sixteenth notation', 'Count out loud'],
    ),
    RoadmapStage(
      id: 'Rd2',
      title: 'Pitch reading (first position)',
      items: ['Bass clef in first position'],
    ),
    RoadmapStage(id: 'Rd3', title: 'Up the neck', items: ['Position shifts']),
    RoadmapStage(
      id: 'Rd4',
      title: 'Sight-read charts',
      items: ['Real charts at tempo'],
    ),
  ],
);

const List<SkillCluster> kClusters = [
  _fundamentals,
  _timing,
  _theory,
  _repertoire,
  _improv,
  _slap,
  _reading,
];

/// The cluster with this id, or null if the content does not define one.
///
/// Returns null rather than throwing: the goals reference clusters by string,
/// the catalogue is edited by hand, and a typo should cost a missing section of
/// the roadmap — not the whole screen. `bass_roadmap_test` asserts every id in
/// use resolves, so a typo is caught long before it ships.
SkillCluster? clusterById(String id) {
  for (final cluster in kClusters) {
    if (cluster.id == id) return cluster;
  }
  return null;
}

// --- Goal catalogue (draft content) ----------------------------------------

const List<BassGoal> kBassGoals = [
  BassGoal(
    id: 'songs',
    label: 'Play songs I love',
    targetClusterId: 'R',
    prereqClusterIds: ['F'],
  ),
  BassGoal(
    id: 'groove',
    label: 'Improve timing / groove',
    targetClusterId: 'T',
    prereqClusterIds: ['F'],
  ),
  BassGoal(
    id: 'theory',
    label: 'Understand the fretboard & theory',
    targetClusterId: 'Th',
  ),
  BassGoal(
    id: 'improv',
    label: 'Learn to improvise / write lines',
    targetClusterId: 'I',
    prereqClusterIds: ['F', 'Th'],
  ),
  BassGoal(
    id: 'slap',
    label: 'Slap',
    targetClusterId: 'S',
    prereqClusterIds: ['F', 'T'],
  ),
  BassGoal(
    id: 'technique',
    label: 'Play faster & cleaner',
    targetClusterId: 'F',
  ),
  BassGoal(id: 'reading', label: 'Read music', targetClusterId: 'Rd'),
  BassGoal(
    id: 'beginner',
    label: 'Total beginner — where do I start',
    targetClusterId: 'F',
  ),
];

BassGoal? goalById(String id) {
  for (final goal in kBassGoals) {
    if (goal.id == id) return goal;
  }
  return null;
}

// --- The engine ------------------------------------------------------------

/// Builds the ordered roadmap for a goal at a given experience level.
///
/// - **Beginner** — full prerequisite chain + full target cluster.
/// - **Intermediate** — same chain, but the first two (most basic) stages are
///   assumed known and dropped.
/// - **Advanced** — skip prerequisites entirely; start ~2 stages into the
///   target cluster; advanced-only stages become visible.
List<RoadmapStage> buildRoadmap(BassGoal goal, ExperienceLevel level) {
  bool visible(RoadmapStage s) =>
      !s.advancedOnly || level == ExperienceLevel.advanced;

  if (level == ExperienceLevel.advanced) {
    final target =
        clusterById(goal.targetClusterId)?.stages.where(visible).toList() ??
            const <RoadmapStage>[];
    return target.length > 2 ? target.sublist(2) : target;
  }

  final chain = [...goal.prereqClusterIds, goal.targetClusterId];
  final stages = chain
      .expand((id) => clusterById(id)?.stages ?? const <RoadmapStage>[])
      .where(visible)
      .toList();

  if (level == ExperienceLevel.intermediate) {
    return stages.length > 2 ? stages.sublist(2) : stages;
  }
  return stages; // beginner — the full climb
}
