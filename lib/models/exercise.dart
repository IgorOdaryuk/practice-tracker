import 'instrument.dart';

/// A single daily-practice exercise. Immutable, no UI concerns.
class Exercise {
  const Exercise({
    required this.id,
    required this.name,
    required this.instrument,
    required this.blurb,
  });

  /// Stable key stored on sessions (never renamed).
  final String id;
  final String name;
  final Instrument instrument;

  /// One-line "what it trains".
  final String blurb;
}

/// Static catalogue of exercises recommended to play daily.
///
/// Curated from established teaching sources (Berklee Online, GuitarPlayer,
/// TrueFire, No Treble, Smart Bass Guitar) — not invented.
const List<Exercise> kExercises = [
  // --- Guitar ---
  Exercise(
    id: 'guitar_chromatic',
    name: 'Chromatic Warm-up',
    instrument: Instrument.guitar,
    blurb: '1-2-3-4 across the strings for dexterity & finger independence',
  ),
  Exercise(
    id: 'guitar_picking',
    name: 'Alternate Picking',
    instrument: Instrument.guitar,
    blurb: 'Down-up-down-up, clean and even pick strokes',
  ),
  Exercise(
    id: 'guitar_chords',
    name: 'Chord Transitions',
    instrument: Instrument.guitar,
    blurb: 'Switch between open & barre chords cleanly',
  ),
  Exercise(
    id: 'guitar_scales',
    name: 'Pentatonic & Scales',
    instrument: Instrument.guitar,
    blurb: 'Minor pentatonic and major scale patterns',
  ),
  Exercise(
    id: 'guitar_arps',
    name: 'Arpeggios',
    instrument: Instrument.guitar,
    blurb: 'Chord tones across the fretboard',
  ),

  // --- Bass ---
  Exercise(
    id: 'bass_fingers',
    name: 'Warm-up',
    instrument: Instrument.bass,
    blurb: '1-2-3-4 permutations to loosen up the fretting hand',
  ),
  Exercise(
    id: 'bass_pluck',
    name: 'Plucking Technique',
    instrument: Instrument.bass,
    blurb: 'Alternating fingers & string crossing',
  ),
  Exercise(
    id: 'bass_scales',
    name: 'Scales',
    instrument: Instrument.bass,
    blurb: 'Major & minor, the building blocks',
  ),
  Exercise(
    id: 'bass_arps',
    name: 'Arpeggios',
    instrument: Instrument.bass,
    blurb: 'Chord tones for hand strength & ear',
  ),
  Exercise(
    id: 'bass_groove',
    name: 'Groove & Timing',
    instrument: Instrument.bass,
    blurb: 'Lock to the metronome for feel & pocket',
  ),

  // --- Drums ---
  Exercise(
    id: 'drums_singles',
    name: 'Single Stroke Roll',
    instrument: Instrument.drums,
    blurb: 'R-L-R-L evenly, the first rudiment, hands & feet',
  ),
  Exercise(
    id: 'drums_doubles',
    name: 'Double Stroke Roll',
    instrument: Instrument.drums,
    blurb: 'RR-LL, controlled rebound at every tempo',
  ),
  Exercise(
    id: 'drums_paradiddle',
    name: 'Paradiddles',
    instrument: Instrument.drums,
    blurb: 'RLRR-LRLL for sticking control & accent placement',
  ),
  Exercise(
    id: 'drums_groove',
    name: 'Groove & Timing',
    instrument: Instrument.drums,
    blurb: 'Play with the metronome and keep steady time',
  ),
  Exercise(
    id: 'drums_independence',
    name: 'Limb Independence',
    instrument: Instrument.drums,
    blurb: 'Hands keep the pattern while feet do their own',
  ),

  // --- Piano ---
  Exercise(
    id: 'piano_scales',
    name: 'Scales',
    instrument: Instrument.piano,
    blurb: 'Major and minor, hands separate then together',
  ),
  Exercise(
    id: 'piano_arps',
    name: 'Arpeggios',
    instrument: Instrument.piano,
    blurb: 'Broken chords for a smooth, even thumb crossing',
  ),
  Exercise(
    id: 'piano_fingers',
    name: 'Finger Technique',
    instrument: Instrument.piano,
    blurb: 'Five-finger patterns for strength and independence',
  ),
  Exercise(
    id: 'piano_pieces',
    name: 'Pieces',
    instrument: Instrument.piano,
    blurb: 'Your repertoire, slow sections first',
  ),
  Exercise(
    id: 'piano_reading',
    name: 'Sight-reading',
    instrument: Instrument.piano,
    blurb: 'Something new each day, keep going through mistakes',
  ),

  // --- Vocals ---
  Exercise(
    id: 'vocals_warmup',
    name: 'Vocal warm-up',
    instrument: Instrument.vocals,
    blurb: 'Lip trills and hums to wake up gently',
  ),
  Exercise(
    id: 'vocals_breathing',
    name: 'Breathing',
    instrument: Instrument.vocals,
    blurb: 'Low, steady breath and long even exhales',
  ),
  Exercise(
    id: 'vocals_scales',
    name: 'Scales',
    instrument: Instrument.vocals,
    blurb: 'Up and down the range, in tune and relaxed',
  ),
  Exercise(
    id: 'vocals_songs',
    name: 'Songs',
    instrument: Instrument.vocals,
    blurb: 'Your repertoire, phrase by phrase',
  ),

  // --- Other instrument ---
  Exercise(
    id: 'other_warmup',
    name: 'Warm-up',
    instrument: Instrument.other,
    blurb: 'Long tones or open strings to settle in',
  ),
  Exercise(
    id: 'other_scales',
    name: 'Scales',
    instrument: Instrument.other,
    blurb: 'Major and minor, the building blocks',
  ),
  Exercise(
    id: 'other_technique',
    name: 'Technique',
    instrument: Instrument.other,
    blurb: 'The hard part of your instrument, slowly and cleanly',
  ),
  Exercise(
    id: 'other_pieces',
    name: 'Pieces',
    instrument: Instrument.other,
    blurb: 'Your repertoire, slow sections first',
  ),
  Exercise(
    id: 'other_reading',
    name: 'Sight-reading',
    instrument: Instrument.other,
    blurb: 'Something new each day, keep going through mistakes',
  ),
];

/// Marks an exercise the user wrote themselves.
const String kCustomExercisePrefix = 'custom_';

bool isCustomExercise(String id) => id.startsWith(kCustomExercisePrefix);

/// The stored shape of a user's exercise, shared by preferences and backups so
/// the two can never drift apart.
Map<String, Object?> writeCustomExercise(Exercise exercise) => {
  'id': exercise.id,
  'name': exercise.name,
  'instrument': exercise.instrument.name,
};

/// Reads one back, or null if it is not a usable exercise.
///
/// Everything is checked rather than cast: this parses a backup file too, and a
/// backup is an ordinary file someone can mail to themselves and get back
/// mangled.
Exercise? readCustomExercise(Object? entry) {
  if (entry is! Map) return null;
  final id = entry['id'];
  final name = entry['name'];
  final instrument = entry['instrument'];
  if (id is! String || !isCustomExercise(id)) return null;
  if (name is! String || name.trim().isEmpty) return null;
  if (instrument is! String) return null;
  final matched = Instrument.values.where((i) => i.name == instrument);
  if (matched.isEmpty) return null;
  return Exercise(
    id: id,
    name: name.trim(),
    instrument: matched.first,
    blurb: '',
  );
}

/// A fresh id for a new exercise.
///
/// Built from the moment it was created, so two exercises added on the same
/// device cannot collide, and an id from another phone cannot collide with one
/// here — which matters when a backup is merged in.
String newCustomExerciseId(DateTime at) =>
    '$kCustomExercisePrefix${at.microsecondsSinceEpoch}';

/// The user's own exercises, merged into the catalogue at runtime.
///
/// What matters is that someone sits down and works on something specific —
/// not that the something appears on a list shipped with the app. Real practice
/// is described in personal terms: right-hand work, rudiments, chord
/// inversions, the one passage that will not sit. Until a player can add their
/// own, the catalogue is somebody else's.
///
/// Held at module level rather than threaded through the widget tree, because
/// [exerciseById] is called from places with no context — the timer restoring a
/// draft, the backup importer — and giving those a catalogue to carry would be a
/// far larger change than the feature deserves. It is written once at startup
/// and whenever the user edits the list, and read everywhere else.
List<Exercise> _custom = const [];

/// Replaces the user's exercises. Called on load and after every edit.
void setCustomExercises(List<Exercise> exercises) {
  _custom = List.unmodifiable(exercises);
}

/// Built-ins plus the user's own, in that order.
List<Exercise> get allExercises => [...kExercises, ..._custom];

/// Just the user's own.
List<Exercise> get customExercises => _custom;

/// Exercises visible for the chosen [filter], in catalogue order: the
/// built-ins of that instrument, then every one of the user's own.
///
/// The user's own count whatever instrument they are tagged with: a tester on
/// bass added one for guitar in Settings and could not find it in the plan,
/// the timer or the report. Their instrument is only a label.
List<Exercise> exercisesFor(InstrumentFilter filter) => [
  for (final e in kExercises)
    if (filter.includes(e.instrument)) e,
  ..._custom,
];

/// Whether [exercise] belongs with the chosen [filter]: a built-in of that
/// instrument, or any of the user's own (current or removed).
bool countsFor(InstrumentFilter filter, Exercise exercise) =>
    isCustomExercise(exercise.id) || filter.includes(exercise.instrument);

/// Exercises the user removed, kept only so their name can still be shown on
/// the sessions logged against them. Never offered in a picker.
List<Exercise> _retired = const [];

void setRetiredExercises(List<Exercise> exercises) {
  _retired = List.unmodifiable(exercises);
}

List<Exercise> get retiredExercises => _retired;

/// The name to show for [id]: the live exercise, else the one it had before it
/// was removed, never the raw stored id (a tester saw `custom_1796…` on screen).
String exerciseName(String id) {
  final live = exerciseById(id);
  if (live != null) return live.name;
  for (final e in _retired) {
    if (e.id == id) return e.name;
  }
  return isCustomExercise(id) ? 'Removed exercise' : id;
}

/// Looks up an exercise by its stored [id], or `null` if unknown.
///
/// Null is a real answer, not a failure: a session can outlive the exercise it
/// names — deleted by the user, or restored from a backup made on a phone that
/// had it. Callers show the stored id instead, so the time is never lost.
Exercise? exerciseById(String id) {
  for (final exercise in allExercises) {
    if (exercise.id == id) return exercise;
  }
  return null;
}
