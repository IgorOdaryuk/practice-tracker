/// A physical instrument the app has exercises for.
enum Instrument {
  guitar,
  bass,
  drums,
  piano,
  vocals,
  other;

  String get label => switch (this) {
        Instrument.guitar => 'Guitar',
        Instrument.bass => 'Bass',
        Instrument.drums => 'Drums',
        Instrument.piano => 'Piano',
        Instrument.vocals => 'Vocals',
        Instrument.other => 'Other instrument',
      };
}

/// What the user chose to track — one instrument, chosen in onboarding.
enum InstrumentFilter {
  guitar,
  bass,
  drums,
  piano,
  vocals,
  other;

  String get label => instrument.label;

  /// The one instrument this filter tracks.
  Instrument get instrument => switch (this) {
        InstrumentFilter.guitar => Instrument.guitar,
        InstrumentFilter.bass => Instrument.bass,
        InstrumentFilter.drums => Instrument.drums,
        InstrumentFilter.piano => Instrument.piano,
        InstrumentFilter.vocals => Instrument.vocals,
        InstrumentFilter.other => Instrument.other,
      };

  bool includes(Instrument instrument) => instrument == this.instrument;

  /// Falls back to bass on anything unknown — including 'all', which older
  /// builds stored when "Everything" was still on offer.
  static InstrumentFilter fromName(String name) =>
      InstrumentFilter.values.firstWhere(
        (f) => f.name == name,
        orElse: () => InstrumentFilter.bass,
      );
}
