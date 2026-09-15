/// A physical instrument the app has exercises for.
enum Instrument {
  guitar,
  bass,
  drums;

  String get label => switch (this) {
        Instrument.guitar => 'Guitar',
        Instrument.bass => 'Bass',
        Instrument.drums => 'Drums',
      };
}

/// What the user chose to track — one instrument, chosen in onboarding.
enum InstrumentFilter {
  guitar,
  bass,
  drums;

  String get label => switch (this) {
        InstrumentFilter.guitar => 'Guitar',
        InstrumentFilter.bass => 'Bass',
        InstrumentFilter.drums => 'Drums',
      };

  bool includes(Instrument instrument) => switch (this) {
        InstrumentFilter.guitar => instrument == Instrument.guitar,
        InstrumentFilter.bass => instrument == Instrument.bass,
        InstrumentFilter.drums => instrument == Instrument.drums,
      };

  /// Falls back to bass on anything unknown — including 'all', which older
  /// builds stored when "Everything" was still on offer.
  static InstrumentFilter fromName(String name) =>
      InstrumentFilter.values.firstWhere(
        (f) => f.name == name,
        orElse: () => InstrumentFilter.bass,
      );
}
