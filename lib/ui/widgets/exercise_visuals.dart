import 'package:flutter/material.dart';

import '../../models/instrument.dart';

/// Icon for an exercise by its stable id (UI-layer concern).
IconData iconForExercise(String exerciseId) => switch (exerciseId) {
  'guitar_chromatic' => Icons.straighten,
  'guitar_picking' => Icons.graphic_eq,
  'guitar_chords' => Icons.grid_view,
  'guitar_scales' => Icons.stairs,
  'guitar_arps' => Icons.auto_awesome,
  'bass_fingers' => Icons.back_hand,
  'bass_pluck' => Icons.touch_app,
  'bass_scales' => Icons.stairs,
  'bass_arps' => Icons.auto_awesome,
  'bass_groove' => Icons.av_timer,
  'drums_singles' => Icons.swap_horiz,
  'drums_doubles' => Icons.repeat,
  'drums_paradiddle' => Icons.shuffle,
  'drums_groove' => Icons.av_timer,
  'drums_independence' => Icons.call_split,
  'piano_scales' => Icons.stairs,
  'piano_arps' => Icons.auto_awesome,
  'piano_fingers' => Icons.back_hand,
  'piano_pieces' => Icons.queue_music,
  'piano_reading' => Icons.menu_book,
  'vocals_warmup' => Icons.graphic_eq,
  'vocals_breathing' => Icons.air,
  'vocals_scales' => Icons.stairs,
  'vocals_songs' => Icons.queue_music,
  'other_warmup' => Icons.av_timer,
  'other_scales' => Icons.stairs,
  'other_technique' => Icons.touch_app,
  'other_pieces' => Icons.queue_music,
  'other_reading' => Icons.menu_book,
  _ => Icons.music_note,
};

IconData iconForInstrument(Instrument instrument) => switch (instrument) {
  Instrument.guitar => Icons.music_note,
  Instrument.bass => Icons.audiotrack,
  Instrument.drums => Icons.album,
  Instrument.piano => Icons.piano,
  Instrument.vocals => Icons.mic,
  Instrument.other => Icons.library_music,
};

IconData iconForFilter(InstrumentFilter filter) =>
    iconForInstrument(filter.instrument);
